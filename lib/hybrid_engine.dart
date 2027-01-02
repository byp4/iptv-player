part of 'main.dart';

// Yedek motor (libVLC) ve ExoPlayer -> libVLC geçişi.

class HybridEngine implements PEngine {
  HybridEngine() {
    _active = ValueNotifier<PEngine>(Media3Engine());
    _wire();
  }

  late final ValueNotifier<PEngine> _active;
  PEngine get _e => _active.value;
  final List<StreamSubscription<dynamic>> _links = [];
  Map<String, String> _headers = const {};
  String? _url;
  bool _live = false;
  bool _switching = false;
  bool _disposed = false;
  int _session = 0;
  Duration? _pendingSeek;
  StreamSubscription<Duration>? _proof; // libVLC gerçekten oynatınca kayıt yazılır
  // Bu oturumda açılıp en az 3 sn oynayan filmler: bunlarda motor değiştirilmez.
  static final Set<String> _opened = <String>{};
  Duration _ran = Duration.zero; // akan oynatma süresi
  Duration? _lastPos;
  String _lastMode = 'auto';

  bool get _isOpened => !_live && _opened.contains(_url);

  // 4K uyarısında "Uygulamada dene" denen içerikler: libVLC ile açılır.
  static final Set<String> forceSoftware = <String>{};

  // Film açıldıktan sonra hiçbir şey otomatik değiştirilmez.
  bool get opened => _isOpened;

  Timer? _watch; // kayıtla açılan libVLC gerçekten oynatıyor mu
  StreamSubscription<Duration>? _watchPos;
  Duration? _lastSeek;
  static const int _openLimit = 12; // ExoPlayer'ın ilk açılış süresi (sn)
  Timer? _deadline;
  String? _trialFailed;
  String _problem = ''; // ExoPlayer'ın bildirdiği ses/görüntü sorunu
  bool get _waiting => _deadline?.isActive ?? false; // süre henüz dolmadı
  bool _trial = false; // bu filmde libVLC deneniyor: yeniden açılışta libVLC'de kalınır

  void _stopDeadline() {
    _deadline?.cancel();
    _deadline = null;
  }

  // Film 12 sn içinde hiç oynamadıysa, hata beklenmeden libVLC denenir.
  // libVLC de 15 sn'de oynatamazsa ExoPlayer'a dönülür ve beklenir.
  void _armDeadline(String url) {
    if (_deadline != null) return; // aynı film yeniden açıldı: süre sıfırlanmaz
    var waited = 0;
    _deadline = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_disposed || _url != url || _onVlc) {
        t.cancel();
        return;
      }
      if (_Foreground._hidden) return;
      if (++waited < _openLimit) return;
      t.cancel();
      // Ses/görüntü sorunu bildirildiyse konum ilerlese de başarılı sayılmaz.
      if (!_isOpened || _problem.isNotEmpty) _fallback(_problem);
    });
  }

  // Ayarlardaki seçim: 'auto' | 'exo' | 'libvlc'.
  String get _mode {
    final m = app.s('player_engine', 'auto');
    // libVLC elle seçilirse canlıda da kullanılır.
    return m == 'libvlc' || !_live ? m : 'auto';
  }
  Future<void> _queue = Future<void>.value();

  final _pos = StreamController<Duration>.broadcast();
  final _dur = StreamController<Duration>.broadcast();
  final _play = StreamController<bool>.broadcast();
  final _buf = StreamController<bool>.broadcast();
  final _done = StreamController<bool>.broadcast();
  final _err = StreamController<String>.broadcast();
  final _fail = StreamController<String>.broadcast();

  bool get _onVlc => _e is VlcEngine;

  // libVLC'ye geçilen filmler hatırlanır: sonraki açılışta doğrudan libVLC ile başlar.
  // Değer: yazılım görüntü çözümü (hwdec kapalı) gerekiyor mu. Yalnızca film/dizi (canlı yayın değil).
  static Map<String, bool>? _memo;
  bool _vlcSw = false; // şu anki libVLC motorunun yazılım modu
  int _liveRetry = 0; // canlıda Media3'ü yeniden deneme sayısı

  static Future<Map<String, bool>> _loadMemo() async {
    final cur = _memo;
    if (cur != null) return cur;
    final m = <String, bool>{};
    try {
      final p = await SharedPreferences.getInstance();
      for (final e in p.getStringList('vlc_memo') ??
          p.getStringList('mpv_memo_v3') ?? // eski sürümün kaydı
          const <String>[]) {
        if (e.length < 3 || e[1] != '|') continue;
        m[e.substring(2)] = e[0] == '1';
      }
    } catch (_) {}
    return _memo = m;
  }

  static Future<void> _remember(String url, bool sw) async {
    final m = await _loadMemo();
    m.remove(url); // sona taşı (en yeni)
    m[url] = sw;
    while (m.length > 300) {
      m.remove(m.keys.first);
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('vlc_memo',
          [for (final e in m.entries) '${e.value ? 1 : 0}|${e.key}']);
    } catch (_) {}
  }

  static Future<void> _forget(String url) async {
    final m = await _loadMemo();
    if (m.remove(url) == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('vlc_memo',
          [for (final e in m.entries) '${e.value ? 1 : 0}|${e.key}']);
    } catch (_) {}
  }

  void _stopWatch() {
    _watch?.cancel();
    _watch = null;
    _watchPos?.cancel();
    _watchPos = null;
  }

  // Kayıtlı film libVLC'de 15 sn içinde 3 sn bile oynamazsa kayıt silinir,
  // ExoPlayer'a dönülür.
  void _watchVlc(String url) {
    if (_watch != null) return; // aynı film yeniden açıldı: süre sıfırlanmaz
    Duration? last;
    var played = Duration.zero;
    var waited = 0;
    _watchPos = _pos.stream.listen((p) {
      final prev = last;
      last = p;
      if (prev == null) return;
      final step = p - prev;
      // Sarma sıçramaları sayılmaz, yalnızca akan oynatma sayılır.
      if (step > Duration.zero && step < const Duration(seconds: 2)) {
        played += step;
        if (played >= const Duration(seconds: 3)) _stopWatch();
      }
    });
    _watch = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_Foreground._hidden) return;
      if (++waited < 15) return;
      _stopWatch();
      _backToExo(url);
    });
  }

  void _backToExo(String url) {
    _serial(() async {
      if (_disposed || _url != url || !_onVlc || _isOpened) return;
      await _forget(url);
      _trial = false;
      _trialFailed = url; // bir daha süre tutulmaz, ExoPlayer'da beklenir
      final at = _lastSeek ?? Duration.zero;
      await _replace(Media3Engine());
      await _e.open(url, _headers, live: false);
      if (at > Duration.zero) await _e.seek(at);
    }).catchError((Object e) {
      if (!_disposed) _err.add('$e');
    });
  }

  // Kullanıcı görüntü çözücüsü seçtiyse o, "Otomatik" ise filmin gerektirdiği.
  static bool _swVideo(bool needed) {
    final v = app.s('vdec', 'auto');
    return v == 'sw' || (v != 'hw' && needed);
  }

  // Motor değiştirme/açma işlemleri sırayla yapılır.
  Future<void> _serial(Future<void> Function() job) {
    final f = _queue.then((_) => job());
    _queue = f.catchError((_) {});
    return f;
  }

  void _wire() {
    final e = _e;
    _links.addAll([
      e.positionStream.listen((p) {
        final prev = _lastPos;
        _lastPos = p;
        if (prev != null && e.playing && !e.buffering && _url != null) {
          final step = p - prev; // sarma sıçramaları sayılmaz
          if (step > Duration.zero && step < const Duration(seconds: 2)) {
            _ran += step;
            if (_ran >= const Duration(seconds: 3)) _opened.add(_url!);
          }
        }
        _pos.add(p);
      }),
      e.durationStream.listen(_dur.add),
      e.playingStream.listen(_play.add),
      e.bufferingStream.listen(_buf.add),
      e.completedStream.listen(_done.add),
      e.errorStream.listen((m) {
        // 3000-5999: kapsayıcı / çözücü / ses çıkışı hatası.
        final c = e.lastErrorCode;
        final format = e is Media3Engine && c >= 3000 && c < 6000;
        if (format && _live && _mode != 'exo' && !_isOpened) {
          _fallback(m); // canlıda libVLC'ye geçilmez: Media3 yeniden açılır
        } else if (!(format && !_live && _waiting)) {
          _err.add(m); // filmde süre dolana kadar geçiş yapılmaz, hata gösterilmez
        }
      }),
      e.audioFailStream.listen((p) {
        // Filmde hemen geçiş yok: sorun not edilir, süre dolunca karar verilir.
        if (e is Media3Engine) _problem = p;
        if (p.isNotEmpty && e is Media3Engine && _live && _mode != 'exo' &&
            (p.startsWith('video:') || !_isOpened)) {
          _fallback(p);
        } else if (p.isEmpty || !(e is Media3Engine && !_live && _waiting)) {
          // libVLC'ye geçilecekse ekrana uyarı yazılmaz.
          _fail.add(p);
        }
      }),
    ]);
  }

  Future<void> _replace(PEngine next) async {
    for (final s in _links) {
      await s.cancel();
    }
    _links.clear();
    final old = _e;
    // Önce eskiyi tamamen bırak (çözücü ve ses çıkışı boşalsın).
    await old.dispose();
    await next.setAudioDelay(_delayMs);
    _active.value = next;
    _fail.add(''); // önceki oynatıcının kırmızı uyarısını sil
    _wire();
  }

  void _fallback(String problem) {
    if (_switching || _disposed || _url == null) return;
    // Canlı yayında libVLC'ye geçilmez: Media3 yayını en fazla iki kez yeniden açar.
    if (_live) {
      final session = _session;
      if (_liveRetry >= 2) {
        _err.add(problem.isEmpty ? 'Yayın oynatılamadı' : problem);
        return;
      }
      _liveRetry++;
      _serial(() async {
        if (_disposed || session != _session) return;
        await _e.stop();
        // Ses çıkışının (AudioTrack) serbest kalması için kısa bekleme.
        await Future<void>.delayed(Duration(milliseconds: 800 * _liveRetry));
        if (_disposed || session != _session) return;
        await _e.open(_url!, _headers, live: true);
      }).catchError((Object e) {
        if (!_disposed) _err.add('$e');
      });
      return;
    }
    _switching = true;
    final url = _url;
    _serial(() async {
      // Aynı film yeniden açılsa da geçiş iptal olmaz; yalnızca başka film iptal eder.
      if (_disposed || url != _url || _onVlc) return;
      _trial = true;
      final at = _live ? Duration.zero : _e.position;
      final sw = problem.startsWith('video:mp4v');
      final vlc = VlcEngine(softwareVideo: _swVideo(sw));
      await _replace(vlc);
      _vlcSw = _swVideo(sw);
      // Film hiç yüklenmediyse konum 0'dır: istenen (kaldığın) yer kullanılır.
      final seek =
          _pendingSeek ?? (at > Duration.zero ? at : _lastSeek ?? Duration.zero);
      _pendingSeek = null;
      await vlc.open(_url!, _headers, live: _live);
      if (!_live && seek > Duration.zero) await vlc.seek(seek);
      if (!_live) _rememberWhenPlaying(vlc, _url!, sw, seek);
    }).catchError((Object e) {
      if (!_disposed) _err.add('libVLC: $e');
    }).whenComplete(() => _switching = false);
  }

  // libVLC hedeften en az 5 sn ilerlemeden "bu film libVLC ile açılsın" denmez.
  void _rememberWhenPlaying(VlcEngine vlc, String url, bool sw, Duration from) {
    _proof?.cancel();
    _proof = vlc.positionStream.listen((p) {
      final d = vlc.duration;
      if (d <= Duration.zero ||
          p < from + const Duration(seconds: 5) ||
          p > d - const Duration(seconds: 30)) return;
      _proof?.cancel();
      _remember(url, sw);
    });
  }

  @override
  Future<void> open(String url, Map<String, String> headers,
      {required bool live}) {
    _session++;
    final same = url == _url;
    _lastPos = null;
    if (!same) {
      _ran = Duration.zero;
      _stopWatch();
      _stopDeadline();
      _trial = false;
      _problem = '';
      _lastSeek = null;
      _proof?.cancel(); // aynı film yeniden açılırsa libVLC kaydı yine yazılabilsin
    }
    _url = url;
    _headers = headers;
    _live = live;
    _pendingSeek = null;
    _liveRetry = 0;
    return _serial(() async {
      // Otomatik: daha önce libVLC'de oynamış film doğrudan libVLC ile, diğerleri ExoPlayer ile.
      // Elle seçimde kayda bakılmaksızın seçilen oynatıcı açılır.
      final mode = forceSoftware.contains(url) ? 'libvlc' : _mode;
      // Açılmış filmde, kullanıcı ayarı değiştirmedikçe motor aynı kalır.
      final keep = same && _isOpened && mode == _lastMode;
      _lastMode = mode;
      if (mode == 'libvlc') {
        _stopWatch();
        _stopDeadline();
        // 4K denemesinde donanım çözücü açık kalır; diğerlerinde kullanıcı ayarı geçerli.
        final sw = !forceSoftware.contains(url) && _swVideo(false);
        if (!(_onVlc && _vlcSw == sw)) {
          await _replace(VlcEngine(softwareVideo: sw));
          _vlcSw = sw;
        }
        await _e.open(url, headers, live: live);
        return;
      }
      final memo =
          live || mode == 'exo' ? null : (await _loadMemo())[url];
      final trial = same && _trial && _onVlc && mode == 'auto';
      final bool? needed =
          keep || trial ? (_onVlc ? (memo ?? _vlcSw) : null) : memo;
      if (needed != null) {
        final vlcSw = _swVideo(needed);
        if (!(_onVlc && _vlcSw == vlcSw)) {
          await _replace(VlcEngine(softwareVideo: vlcSw));
          _vlcSw = vlcSw;
        }
      } else if (_onVlc) {
        await _replace(Media3Engine());
      }
      await _e.open(url, headers, live: live);
      if (mode == 'auto' && memo != null) _watchVlc(url);
      if (!live && mode == 'auto' && !_onVlc &&
          !_trial &&
          !_isOpened &&
          _trialFailed != url) {
        _armDeadline(url);
      }
    });
  }

  @override
  Future<void> seek(Duration d) {
    _lastSeek = d;
    if (_switching) {
      _pendingSeek = d;
      return Future<void>.value();
    }
    return _e.seek(d);
  }

  @override
  Duration get position => _e.position;
  @override
  Duration get duration => _e.duration;
  @override
  bool get playing => _e.playing;
  @override
  bool get buffering => _e.buffering;
  @override
  double get rate => _e.rate;
  @override
  List<ETrack> get audioTracks => _e.audioTracks;
  @override
  List<ETrack> get subtitleTracks => _e.subtitleTracks;
  @override
  ETrack? get audioSel => _e.audioSel;
  @override
  ETrack? get subSel => _e.subSel;
  @override
  int get lastErrorCode => _e.lastErrorCode;
  @override
  String get lastError => _e.lastError;
  @override
  String? get currentUrl => _url;
  @override
  String get audioProblem => _onVlc ? _e.audioProblem : '';
  @override
  Stream<Duration> get positionStream => _pos.stream;
  @override
  Stream<Duration> get durationStream => _dur.stream;
  @override
  Stream<bool> get playingStream => _play.stream;
  @override
  Stream<bool> get bufferingStream => _buf.stream;
  @override
  Stream<bool> get completedStream => _done.stream;
  @override
  Stream<String> get errorStream => _err.stream;
  @override
  Stream<String> get audioFailStream => _fail.stream;

  @override
  set hdrHint(bool v) => _e.hdrHint = v;
  @override
  Future<void> stop() {
    _stopWatch();
    _stopDeadline();
    return _e.stop();
  }
  @override
  Future<void> playOrPause() {
    _stopDeadline();
    return _e.playOrPause();
  }

  @override
  Future<void> setRate(double r) => _e.setRate(r);
  int _delayMs = 0;
  @override
  Future<void> setAudioDelay(int ms) {
    _delayMs = ms;
    return _e.setAudioDelay(ms);
  }
  @override
  Future<void> setAudio(ETrack t) => _e.setAudio(t);
  @override
  Future<void> setSubtitle(ETrack t) => _e.setSubtitle(t);
  @override
  Future<Map<String, String>> stats() => _e.stats();

  @override
  Widget buildVideo(
      {required BoxFit fit,
      double? ratio,
      bool live = false,
      bool underlay = false}) {
    return ValueListenableBuilder<PEngine>(
      valueListenable: _active,
      builder: (context, e, _) =>
          e.buildVideo(
          fit: fit, ratio: ratio, live: live, underlay: underlay),
    );
  }

  @override
  Future<void> dispose() {
    _disposed = true;
    _proof?.cancel();
    _stopWatch();
    _stopDeadline();
    return _serial(() async {
      for (final s in _links) {
        await s.cancel();
      }
      await _e.dispose();
      for (final c in [_pos, _dur, _play, _buf, _done, _err, _fail]) {
        await c.close();
      }
    });
  }
}

/// Uygulama ön plandaysa hemen, arka plandaysa geri dönülünce tamamlanır.
class _Foreground with WidgetsBindingObserver {
  final Completer<void> _done = Completer<void>();

  static bool get _hidden {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == AppLifecycleState.paused ||
        s == AppLifecycleState.hidden ||
        s == AppLifecycleState.detached;
  }

  static Future<void> wait() async {
    if (!_hidden) return;
    final o = _Foreground();
    WidgetsBinding.instance.addObserver(o);
    await o._done.future;
    WidgetsBinding.instance.removeObserver(o);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_done.isCompleted) {
      _done.complete();
    }
  }
}

// LGPL bileşen bildirimleri (Flutter'ın lisans sayfasında görünür).
void registerOssLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['Fluent Emoji'],
      r'''Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.''',
    );
    yield const LicenseEntryWithLineBreaks(
      ['libVLC', 'FFmpeg'],
      'This app uses libVLC (VideoLAN) and FFmpeg.\n'
      'License: https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html\n\n'
      'VLC: https://code.videolan.org/videolan/vlc\n'
      'libVLC Android: https://code.videolan.org/videolan/vlc-android\n'
      'FFmpeg: https://github.com/FFmpeg/FFmpeg',
    );
  });
}
