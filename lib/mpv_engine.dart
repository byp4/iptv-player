part of 'main.dart';

// Yedek motor (libmpv, LGPL) ve ExoPlayer -> MPV geçişi.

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
  StreamSubscription<Duration>? _proof; // MPV gerçekten oynatınca kayıt yazılır
  // Bu oturumda açılıp en az 3 sn oynayan filmler: bunlarda motor değiştirilmez.
  static final Set<String> _opened = <String>{};
  Duration _ran = Duration.zero; // akan oynatma süresi
  Duration? _lastPos;
  String _lastMode = 'auto';

  bool get _isOpened => !_live && _opened.contains(_url);

  // 4K uyarısında "Uygulamada dene" denen içerikler: MPV, yazılım çözümüyle açılır.
  static final Set<String> forceSoftware = <String>{};

  // Film açıldıktan sonra hiçbir şey otomatik değiştirilmez.
  bool get opened => _isOpened;

  Timer? _watch; // kayıtla açılan MPV gerçekten oynatıyor mu
  StreamSubscription<Duration>? _watchPos;
  Duration? _lastSeek;
  static const int _openLimit = 12; // ExoPlayer'ın ilk açılış süresi (sn)
  Timer? _deadline;
  String? _trialFailed;
  String _problem = ''; // ExoPlayer'ın bildirdiği ses/görüntü sorunu
  bool get _waiting => _deadline?.isActive ?? false; // süre henüz dolmadı
  bool _trial = false; // bu filmde MPV deneniyor: yeniden açılışta MPV'de kalınır

  void _stopDeadline() {
    _deadline?.cancel();
    _deadline = null;
  }

  // Film 12 sn içinde hiç oynamadıysa, hata beklenmeden MPV denenir.
  // MPV de 15 sn'de oynatamazsa ExoPlayer'a dönülür ve beklenir.
  void _armDeadline(String url) {
    if (_deadline != null) return; // aynı film yeniden açıldı: süre sıfırlanmaz
    var waited = 0;
    _deadline = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_disposed || _url != url || _onMpv) {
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

  // Ayarlardaki seçim: 'auto' | 'exo' | 'mpv' (yalnızca film/dizi).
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

  bool get _onMpv => _e is MpvEngine;

  // MPV'ye geçilen filmler hatırlanır: sonraki açılışta doğrudan MPV ile başlar.
  // Değer: yazılım görüntü çözümü (hwdec kapalı) gerekiyor mu. Yalnızca film/dizi (canlı yayın değil).
  static Map<String, bool>? _memo;
  bool _mpvSw = false; // şu anki MPV motorunun yazılım modu
  int _liveRetry = 0; // canlıda Media3'ü yeniden deneme sayısı

  static Future<Map<String, bool>> _loadMemo() async {
    final cur = _memo;
    if (cur != null) return cur;
    final m = <String, bool>{};
    try {
      final p = await SharedPreferences.getInstance();
      for (final e in p.getStringList('mpv_memo_v3') ?? const <String>[]) {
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
      await p.setStringList('mpv_memo_v3',
          [for (final e in m.entries) '${e.value ? 1 : 0}|${e.key}']);
    } catch (_) {}
  }

  static Future<void> _forget(String url) async {
    final m = await _loadMemo();
    if (m.remove(url) == null) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('mpv_memo_v3',
          [for (final e in m.entries) '${e.value ? 1 : 0}|${e.key}']);
    } catch (_) {}
  }

  void _stopWatch() {
    _watch?.cancel();
    _watch = null;
    _watchPos?.cancel();
    _watchPos = null;
  }

  // Kayıtlı film MPV'de 15 sn içinde 3 sn bile oynamazsa kayıt silinir,
  // ExoPlayer'a dönülür.
  void _watchMpv(String url) {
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
      if (_disposed || _url != url || !_onMpv || _isOpened) return;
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
          _fallback(m); // canlıda MPV yok: Media3 yeniden açılır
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
          // MPV'ye geçilecekse ekrana uyarı yazılmaz.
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
    // Canlı yayında MPV'ye geçilmez: Media3 yayını en fazla iki kez yeniden açar.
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
      if (_disposed || url != _url || _onMpv) return;
      _trial = true;
      final at = _live ? Duration.zero : _e.position;
      final sw = problem.startsWith('video:mp4v');
      final mpv = MpvEngine(softwareVideo: _swVideo(sw));
      await _replace(mpv);
      _mpvSw = _swVideo(sw);
      // Film hiç yüklenmediyse konum 0'dır: istenen (kaldığın) yer kullanılır.
      final seek =
          _pendingSeek ?? (at > Duration.zero ? at : _lastSeek ?? Duration.zero);
      _pendingSeek = null;
      await mpv.open(_url!, _headers, live: _live);
      if (!_live && seek > Duration.zero) await mpv.seek(seek);
      if (!_live) _rememberWhenPlaying(mpv, _url!, sw, seek);
    }).catchError((Object e) {
      if (!_disposed) _err.add('MPV: $e');
    }).whenComplete(() => _switching = false);
  }

  // MPV hedeften en az 5 sn ilerlemeden "bu film MPV ile açılsın" denmez.
  void _rememberWhenPlaying(MpvEngine mpv, String url, bool sw, Duration from) {
    _proof?.cancel();
    _proof = mpv.positionStream.listen((p) {
      final d = mpv.duration;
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
      _proof?.cancel(); // aynı film yeniden açılırsa MPV kaydı yine yazılabilsin
    }
    _url = url;
    _headers = headers;
    _live = live;
    _pendingSeek = null;
    _liveRetry = 0;
    return _serial(() async {
      // Otomatik: daha önce MPV'de oynamış film doğrudan MPV ile, diğerleri ExoPlayer ile.
      // Elle seçimde kayda bakılmaksızın seçilen oynatıcı açılır.
      final mode = forceSoftware.contains(url) ? 'libvlc' : _mode;
      // Açılmış filmde, kullanıcı ayarı değiştirmedikçe motor aynı kalır.
      final keep = same && _isOpened && mode == _lastMode;
      _lastMode = mode;
      if (mode == 'libvlc') {
        _stopWatch();
        _stopDeadline();
        if (_e is! VlcEngine) await _replace(VlcEngine());
        await _e.open(url, headers, live: live);
        return;
      }
      if (_e is VlcEngine) await _replace(Media3Engine());
      final memo =
          live || mode == 'exo' ? null : (await _loadMemo())[url];
      final trial = same && _trial && _onMpv && mode == 'auto';
      final force = !live && forceSoftware.contains(url);
      final bool? needed = force
          ? true
          : keep || trial
          ? (_onMpv ? (memo ?? _mpvSw) : null)
          : memo ?? (mode == 'mpv' ? false : null);
      if (needed != null) {
        final mpvSw = force || _swVideo(needed);
        if (!(_onMpv && _mpvSw == mpvSw)) {
          await _replace(MpvEngine(softwareVideo: mpvSw));
          _mpvSw = mpvSw;
        }
      } else if (_onMpv) {
        await _replace(Media3Engine());
      }
      await _e.open(url, headers, live: live);
      if (!force && mode == 'auto' && memo != null) _watchMpv(url);
      if (!live && mode == 'auto' && !_onMpv &&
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
  String get audioProblem => _onMpv ? _e.audioProblem : '';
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

class MpvEngine implements PEngine {
  MpvEngine({bool softwareVideo = false}) {
    _c = mkv.VideoController(_p,
        configuration: mkv.VideoControllerConfiguration(
            hwdec: softwareVideo ? 'no' : 'auto-safe'));
    _subsL.addAll([
      _p.stream.duration.listen((d) {
        final s = _wantSeek;
        if (d > Duration.zero && s != null) {
          _wantSeek = null;
          // Açılışta verilen konumsa ikinci kez sarılmaz (tutmazsa oynatıcı ekranı sarar).
          if (s != _startAt) _seekChecked(s);
        }
      }),
      _p.stream.error.listen((m) {
        _lastError = m;
      }),
    ]);
    // MPV'de duraklatmak donanım çözücüsünü bırakmaz: arka planda tamamen durdurulur.
    // Kullanıcı duraklatmış olsa da çözücü bırakılmalı, bu yüzden koşul 'açık medya var mı'.
    var wasPlaying = false;
    var at = Duration.zero;
    _bg = _BgGuard(
      isPlaying: () => _url != null,
      pause: () {
        wasPlaying = _p.state.playing;
        at = _wantSeek ?? _p.state.position;
        return _p.stop();
      },
      resume: () async {
        final u = _url;
        if (u == null) return;
        await open(u, _hdrs, live: _live);
        if (!_live && at > Duration.zero) await seek(at);
        if (!wasPlaying) await _p.pause();
      },
    );
  }

  final mk.Player _p = mk.Player();
  late final mkv.VideoController _c;
  _BgGuard? _bg;
  final List<StreamSubscription<dynamic>> _subsL = [];
  Map<String, String> _hdrs = const {};
  String? _url;
  bool _live = false;
  Duration? _wantSeek;
  Duration? _startAt; // film bu konumdan açıldı (kaldığın yer)
  String _lastError = '';

  @override
  Future<void> open(String url, Map<String, String> headers,
      {required bool live}) async {
    if (!lic.gateOk) throw StateError('gate'); // ikinci lisans kapısı (bkz. engine.dart)
    _url = url;
    _hdrs = headers;
    _live = live;
    _wantSeek = null;
    _lastError = '';
    // Kilit: arka plandayken MPV başlatılmaz, uygulamaya dönülünce açılır.
    await _Foreground.wait();
    if (_url != url) return; // beklerken durduruldu ya da başka yayın istendi
    final n = _p.platform;
    if (n is mk.NativePlayer) {
      // Sarmada sunucu bağlantıyı reddeder ya da keserse (ör. eski bağlantı
      // henüz kapanmadıysa) "film bitti" demek yerine yeniden bağlan.
      await n.setProperty(
          'stream-lavf-o',
          live
              ? ''
              : 'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,'
                  'reconnect_on_http_error=%7%4xx,5xx,reconnect_delay_max=5');
      if (app.s('alang').isNotEmpty) await n.setProperty('alang', app.s('alang'));
      if (app.s('slang').isNotEmpty) await n.setProperty('slang', app.s('slang'));
      // Altyazı dili seçilmemişse altyazı kapalı başlar.
      await n.setProperty('sid', app.s('slang').isEmpty ? 'no' : 'auto');
    }
    // Sarma isteği dosya yüklenmeden gelirse MPV kaçırıyor: kaldığın yer açılışa verilir.
    final saved = live || HybridEngine.forceSoftware.contains(url)
        ? null
        : app.resumeOf(url);
    _startAt = saved != null && saved > const Duration(seconds: 5) ? saved : null;
    await _p.open(mk.Media(url, start: _startAt, httpHeaders: {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
      ...headers,
    }));
  }

  // Süre henüz bilinmiyorsa konum, süre gelince uygulanır.
  @override
  Future<void> seek(Duration d) async {
    if (_p.state.duration == Duration.zero) {
      _wantSeek = d;
    } else {
      await _seekChecked(d);
    }
  }

  int _seekNo = 0;

  // Sarma sonrası MPV yanlışlıkla "film bitti"ye düşerse dosyayı hedeften
  // bir kez yeniden açar.
  Future<void> _seekChecked(Duration d) async {
    final no = ++_seekNo;
    final url = _url;
    await _p.seek(d);
    if (_live || url == null) return;
    var tries = 0;
    var reached = false; // hedefe bir kez varıldı mı
    var again = 0;
    for (var i = 0; i < 24; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (no != _seekNo || url != _url) return;
      final dur = _p.state.duration;
      if (dur <= Duration.zero) continue; // yeniden açılırken süre henüz yok
      if (d >= dur - const Duration(seconds: 30)) return;
      // Sarma tutmadıysa (film başta oynuyorsa) birkaç kez yeniden denenir.
      if (_p.state.position >= d - const Duration(seconds: 10)) reached = true;
      if (!reached && i % 4 == 3 && !_p.state.buffering && again < 3) {
        again++;
        await _p.seek(d);
      }
      if (_p.state.completed ||
          _p.state.position >= dur - const Duration(seconds: 3)) {
        if (tries >= 3) return;
        tries++;
        // Sunucu eski bağlantıyı kapatsın diye giderek uzayan bekleme.
        await Future<void>.delayed(Duration(milliseconds: 1500 * tries));
        if (no != _seekNo || url != _url) return;
        await _p.open(mk.Media(url,
            start: d,
            httpHeaders: {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
              ..._hdrs,
            }));
        i = 0;
      }
    }
  }

  ETrack _et(String id, String? title, String? lang) =>
      ETrack(id, title: title ?? '', language: lang ?? '');
  bool _real(String id) => id != 'auto' && id != 'no';

  @override
  List<ETrack> get audioTracks => [
        for (final t in _p.state.tracks.audio)
          if (_real(t.id)) _et(t.id, t.title, t.language)
      ];
  @override
  List<ETrack> get subtitleTracks => [
        const ETrack('no'),
        for (final t in _p.state.tracks.subtitle)
          if (_real(t.id)) _et(t.id, t.title, t.language)
      ];
  @override
  ETrack? get audioSel {
    final t = _p.state.track.audio;
    return _real(t.id) ? _et(t.id, t.title, t.language) : null;
  }

  @override
  ETrack? get subSel {
    final t = _p.state.track.subtitle;
    return _real(t.id) ? _et(t.id, t.title, t.language) : const ETrack('no');
  }

  @override
  Future<void> setAudio(ETrack t) async {
    for (final a in _p.state.tracks.audio) {
      if (a.id == t.id) return _p.setAudioTrack(a);
    }
  }

  @override
  Future<void> setSubtitle(ETrack t) async {
    if (t.id == 'no') return _p.setSubtitleTrack(mk.SubtitleTrack.no());
    for (final s in _p.state.tracks.subtitle) {
      if (s.id == t.id) return _p.setSubtitleTrack(s);
    }
  }

  @override
  Duration get position => _p.state.position;
  @override
  Duration get duration => _live ? Duration.zero : _p.state.duration;
  @override
  bool get playing => _p.state.playing;
  @override
  bool get buffering => _p.state.buffering;
  @override
  double get rate => _p.state.rate;
  @override
  int get lastErrorCode => 0;
  @override
  String get lastError => _lastError;
  @override
  String? get currentUrl => _url;
  @override
  String get audioProblem => '';
  @override
  Stream<Duration> get positionStream => _p.stream.position;
  @override
  Stream<Duration> get durationStream =>
      _p.stream.duration.map((d) => _live ? Duration.zero : d);
  @override
  Stream<bool> get playingStream => _p.stream.playing;
  @override
  Stream<bool> get bufferingStream => _p.stream.buffering;
  @override
  Stream<bool> get completedStream => _p.stream.completed;
  @override
  Stream<String> get errorStream => _p.stream.error;
  @override
  Stream<String> get audioFailStream => const Stream<String>.empty();

  @override
  set hdrHint(bool v) {}
  @override
  Future<void> stop() {
    _url = null; // durdurulan yayın arka plandan dönüşte yeniden açılmasın
    return _p.stop();
  }

  @override
  Future<void> playOrPause() => _p.playOrPause();
  @override
  Future<void> setRate(double r) => _p.setRate(r);
  @override
  Future<void> setAudioDelay(int ms) async {
    final n = _p.platform;
    if (n is mk.NativePlayer) {
      await n.setProperty('audio-delay', '${ms / 1000}');
    }
  }

  // ExoPlayer panelindeki 11 satırın aynısı. Okunamayan bilgi "-" görünür.
  Future<String> _panel() async {
    final n = _p.platform;
    if (n is! mk.NativePlayer) return '';
    Future<String> g(String k) async {
      try {
        return await n.getProperty(k);
      } catch (_) {
        return '';
      }
    }

    double d(String v) => double.tryParse(v) ?? 0;
    String num3(double v) =>
        v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    String codec(String c) =>
        const {
          'h264': 'H.264',
          'hevc': 'H.265',
          'av1': 'AV1',
          'vp9': 'VP9',
          'mpeg2video': 'MPEG-2',
          'mpeg4': 'MPEG-4',
          'aac': 'AAC',
          'ac3': 'Dolby Digital',
          'eac3': 'Dolby Digital Plus',
          'truehd': 'Dolby TrueHD',
          'dts': 'DTS',
          'mp3': 'MP3',
          'mp2': 'MP2',
          'opus': 'Opus',
          'flac': 'FLAC',
        }[c] ??
        c.toUpperCase();

    // Toplam iz sayısı ve seçili izin sırası.
    var vt = 0, at = 0, st = 0;
    final count = int.tryParse(await g('track-list/count')) ?? 0;
    var vs = 0, as_ = 0;
    for (var i = 0; i < count; i++) {
      final type = await g('track-list/$i/type');
      final sel = await g('track-list/$i/selected') == 'yes';
      if (type == 'video' && await g('track-list/$i/albumart') != 'yes') {
        vt++;
        if (sel) vs = vt;
      } else if (type == 'audio') {
        at++;
        if (sel) as_ = at;
      } else if (type == 'sub') {
        st++;
      }
    }
    String lang(String c) =>
        const {
          'tur': 'Turkish', 'tr': 'Turkish', 'eng': 'English', 'en': 'English',
          'ger': 'German', 'deu': 'German', 'de': 'German', 'fre': 'French',
          'fra': 'French', 'fr': 'French', 'spa': 'Spanish', 'es': 'Spanish',
          'ita': 'Italian', 'it': 'Italian', 'rus': 'Russian', 'ru': 'Russian',
          'ara': 'Arabic', 'ar': 'Arabic',
        }[c] ??
        (c == 'und' ? '' : c);

    final w = await g('video-params/w'), h = await g('video-params/h');
    final vc = await g('video-format');
    var video = '-';
    if (vc.isNotEmpty) {
      final fps = d(await g('container-fps'));
      video = '${codec(vc)}, $w×$h'
          '${fps > 0 ? ', ${num3(fps)} fps' : ''}, $vs of $vt';
    }

    final hw = await g('hwdec-current');
    final vdec = vc.isEmpty
        ? '-'
        : (hw.isEmpty || hw == 'no' ? '$vc (software)' : '$hw (hardware)');

    final drop = d(await g('frame-drop-count')).round() +
        d(await g('decoder-frame-drop-count')).round();
    final total = d(await g('estimated-frame-number')).round();

    final ac = await g('audio-codec-name');
    var audio = '-';
    if (ac.isNotEmpty) {
      final ch = int.tryParse(await g('audio-params/channel-count')) ?? 0;
      final sr = d(await g('audio-params/samplerate'));
      final al = lang(await g('current-tracks/audio/lang'));
      audio = codec(ac);
      if (ch > 0) {
        audio += ', ${ch == 1 ? 'Mono' : ch == 2 ? 'Stereo' : ch == 6 ? '5.1' : ch == 8 ? '7.1' : '$ch ch'}';
      }
      if (sr > 0) audio += ', ${num3(sr / 1000)} kHz';
      if (al.isNotEmpty) audio += ', $al';
      audio += ', $as_ of $at';
    }

    final out = await g('audio-out-params/format');
    final output = out.startsWith('s16')
        ? 'PCM 16-bit'
        : out.startsWith('s32')
            ? 'PCM 32-bit'
            : out.startsWith('float')
                ? 'PCM float'
                : (out.isEmpty ? '-' : out);

    final sid = await g('current-tracks/sub/id');
    final sl = lang(await g('current-tracks/sub/lang'));
    final subs = '${sid.isEmpty ? 'Off' : (sl.isEmpty ? 'On' : sl)}, '
        '$st ${st == 1 ? 'track' : 'tracks'}';

    var display = '-';
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isNotEmpty) {
      final s = views.first.display;
      display = '${s.size.width.round()}×${s.size.height.round()}, '
          '${s.refreshRate.toStringAsFixed(2)} Hz';
    }

    final ff = await g('file-format');
    var box = ff.contains('matroska')
        ? 'Matroska'
        : ff.contains('mpegts')
            ? 'MPEG-TS'
            : ff.contains('mp4')
                ? 'MP4'
                : ff.contains('hls')
                    ? 'HLS'
                    : (ff.isEmpty ? '-' : ff);
    final size = d(await g('file-size')), dur = d(await g('duration'));
    var rate = size > 0 && dur > 0 && box != 'HLS'
        ? size * 8 / dur
        : d(await g('video-bitrate')) + d(await g('audio-bitrate'));
    if (rate > 0) box += ', ${(rate / 1e6).toStringAsFixed(1)} Mbps';

    final speed = d(await g('cache-speed')) * 8 / 1e6;
    final buffer = d(await g('demuxer-cache-duration'));

    return [
      'Video\t$video',
      'Video decoder\t$vdec',
      'Dropped frames\t$drop of $total',
      'Audio\t$audio',
      'Audio decoder\t${ac.isEmpty ? '-' : '$ac (software)'}',
      'Audio output\t$output',
      'Subtitles\t$subs',
      'Display\t$display',
      'Stream\t$box',
      'Data rate\t${speed.toStringAsFixed(1)} Mbps',
      'Buffer\t${buffer.round()} s',
      'Sarma desteği\t${await g('seekable') == 'yes' && await g('partially-seekable') != 'yes' ? 'Var' : 'Yok / kısmi'}',
      'Son hata\t${_lastError.isEmpty ? '-' : _lastError.replaceAll(RegExp(r'https?://\S+'), '[adres]')}',
    ].join('\n');
  }

  @override
  Future<Map<String, String>> stats() async {
    final s = _p.state;
    return {
      'decoder': 'libmpv',
      'vo': 'MPV',
      'codec': '-',
      'w': '${s.width ?? 0}',
      'h': '${s.height ?? 0}',
      'srcfps': '0',
      'fps': '0',
      'dropped': '-',
      'ddropped': '-',
      'delayed': '-',
      'avsync': '-',
      'buffer': '${s.buffer.inMilliseconds / 1000}',
      'ach': '${s.audioParams.channelCount ?? 0}',
      'vfmt': '',
      'acodec': '',
      'asr': '${s.audioParams.sampleRate ?? 0}',
      'aunsup': '',
      'adec': 'libmpv',
      'ffmpeg': 'true',
      'pstate': s.playing ? 'çalıyor' : 'duraklatıldı',
      'ff': 'true',
      'panel': await _panel(),
    };
  }

  @override
  Widget buildVideo(
      {required BoxFit fit,
      double? ratio,
      bool live = false,
      bool underlay = false}) {
    // media_kit'in Video bileşeni aspectRatio null'a dönünce eski oranı koruyordu
    // ("Normal" seçilince bir önceki ölçek kalıyordu). Oran artık ona verilmiyor:
    // kutu boyutunu burada hesaplıyoruz. Ağaç yapısı her modda aynı kalır.
    final video = LayoutBuilder(
      builder: (context, c) {
        var w = c.maxWidth, h = c.maxHeight;
        if (ratio != null) {
          if (w / h > ratio) {
            w = h * ratio;
          } else {
            h = w / ratio;
          }
        }
        return ColoredBox(
          color: Colors.black,
          child: Center(
            child: SizedBox(
              width: w,
              height: h,
              child: mkv.Video(
                key: ObjectKey(this),
                controller: _c,
                fit: ratio != null ? BoxFit.fill : fit,
                controls: mkv.NoVideoControls,
                // Altyazıyı ayarlara uyan ortak katman çizer (aşağıda).
                subtitleViewConfiguration:
                    const mkv.SubtitleViewConfiguration(visible: false),
              ),
            ),
          ),
        );
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        video,
        Positioned.fill(
          child: IgnorePointer(
            child: StreamBuilder<List<String>>(
              key: ObjectKey(this),
              stream: _p.stream.subtitle,
              initialData: _p.state.subtitle,
              builder: (context, s) => SubtitleText([
                for (final l in s.data ?? const <String>[])
                  if (l.trim().isNotEmpty) l.trim()
              ].join('\n')),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Future<void> dispose() async {
    _bg?.dispose();
    for (final s in _subsL) {
      await s.cancel();
    }
    await _p.dispose();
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
      ['libmpv', 'FFmpeg'],
      'This app uses libmpv and FFmpeg, licensed under the GNU LGPL.\n'
      'License: https://www.gnu.org/licenses/lgpl-3.0.html\n\n'
      'mpv: https://github.com/mpv-player/mpv\n'
      'FFmpeg: https://github.com/FFmpeg/FFmpeg (release/6.0)\n'
      'libmpv Android build scripts: '
      'https://github.com/media-kit/libmpv-android-video-build',
    );
  });
}
