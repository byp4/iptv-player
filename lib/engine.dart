part of 'main.dart';

// Oynatıcı motoru soyutlaması: Media3 (ExoPlayer).

class ETrack {
  final String id;
  final String? title;
  final String? language;
  const ETrack(this.id, {this.title, this.language});
}

abstract class PEngine {
  Duration get position;
  Duration get duration;
  bool get playing;
  bool get buffering;
  double get rate;
  List<ETrack> get audioTracks;
  List<ETrack> get subtitleTracks;
  ETrack? get audioSel;
  ETrack? get subSel;
  // Son oynatma hatasının kodu (Media3: 3000 ve üstü = biçim/çözücü sorunu).
  int get lastErrorCode;
  String get lastError;
  String? get currentUrl;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<bool> get playingStream;
  Stream<bool> get bufferingStream;
  Stream<bool> get completedStream;
  Stream<String> get errorStream;
  // Cihazın çözemediği ses biçimi bulunursa (yayın sessiz kalır) biçim adıyla haber verir.
  Stream<String> get audioFailStream;
  // Şu an çözülemeyen ses biçimi varsa adı (yoksa boş).
  String get audioProblem;
  Future<void> open(String url, Map<String, String> headers,
      {required bool live});
  Future<void> stop();
  // Dosya/kategori adından HDR ipucu (etiket okunamazsa SurfaceView'a geçişi tetikler).
  set hdrHint(bool v);
  Future<void> seek(Duration d);
  Future<void> playOrPause();
  Future<void> setRate(double r);
  Future<void> setAudioDelay(int ms);
  Future<void> setAudio(ETrack t);
  Future<void> setSubtitle(ETrack t);
  // Ortak anahtarlar: decoder, vo, codec, w, h, srcfps, fps, dropped, ddropped,
  // delayed, avsync, buffer, ach
  Future<Map<String, String>> stats();
  Widget buildVideo(
      {required BoxFit fit,
      double? ratio,
      bool live = false,
      bool underlay = false});
  Future<void> dispose();
}

// Canlı yayın başlangıç tamponu (ms): ayardaki seçime göre.
int liveStartMs() {
  switch (app.s('live_buf', 'balanced')) {
    case 'fast':
      return 1500;
    case 'safe':
      return 7000;
    default:
      return 3500;
  }
}

// Uygulama arka plana alınınca (Home tuşu) oynatmayı durdurur; geri gelince sürdürür.
// Canlı yayında geri dönüşte yayın baştan (canlı kenardan) açılır, eski tampondan devam edilmez.
class _BgGuard with WidgetsBindingObserver {
  final bool Function() isPlaying;
  final Future<void> Function() pause;
  final Future<void> Function() resume;
  bool _held = false;

  _BgGuard({required this.isPlaying, required this.pause, required this.resume}) {
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (isPlaying()) {
        _held = true;
        pause().catchError((_) {});
      }
    } else if (state == AppLifecycleState.resumed && _held) {
      _held = false;
      resume().catchError((_) {});
    }
  }

  void dispose() => WidgetsBinding.instance.removeObserver(this);
}

// 4K çözemeyen cihazda canlı 4K kanalın yerine aynı kanalın FHD/HD sürümü açılır.
class _LowerLive {
  static bool? _can4k;
  static List<Channel>? _src;
  static final Map<String, String> _map = {};

  static final RegExp _is4k =
      RegExp(r'(?<![a-z0-9])(4k|uhd|2160p)(?![a-z0-9])');
  static final RegExp _tags = RegExp(
      r'(?<![a-z0-9])(4k|uhd|2160p|fhd|1080p|hd|720p|hevc|h\.?265|raw)(?![a-z0-9])');

  static String _key(String name) => name
      .toLowerCase()
      .replaceAll(_tags, '')
      .replaceAll(RegExp(r'[\s:|\-_.\[\]()]+'), '');

  // Küçük sayı daha iyi aday: FHD, sonra HD, sonra etiketsiz.
  static int _rank(String n) {
    if (n.contains('fhd') || n.contains('1080')) return 0;
    if (RegExp(r'(?<![a-z0-9])(hd|720p)(?![a-z0-9])').hasMatch(n)) return 1;
    return 2;
  }

  static void _build(List<Channel> all) {
    _src = all;
    _map.clear();
    final best = <String, Channel>{};
    for (final c in all) {
      final n = c.name.toLowerCase();
      if (_is4k.hasMatch(n)) continue;
      final k = _key(n);
      final old = best[k];
      if (old == null || _rank(n) < _rank(old.name.toLowerCase())) best[k] = c;
    }
    for (final c in all) {
      final n = c.name.toLowerCase();
      if (!_is4k.hasMatch(n)) continue;
      final low = best[_key(n)];
      if (low != null) _map[c.url] = low.url;
    }
  }

  // Bu 4K kanalın yerine şu an FHD/HD/etiketsiz sürümü mü oynuyor?
  static bool swapped(String url) => _can4k == false && _map.containsKey(url);

  static Future<String> resolve(String url) async {
    try {
      if (_can4k ??= await Media3Player.can4k()) return url;
      final all = app.itemsOf(Kind.live);
      if (!identical(all, _src)) _build(all);
      return _map[url] ?? url;
    } catch (_) {
      return url;
    }
  }
}

// ---------------------------------------------------------------- libVLC
class VlcEngine implements PEngine {
  VlcEngine({this.softwareVideo = false}) {
    // Duraklatmak donanım çözücüsünü bırakmaz: arka planda tamamen durdurulur.
    var wasPlaying = false;
    var at = Duration.zero;
    _bg = _BgGuard(
      isPlaying: () => _url != null,
      pause: () {
        wasPlaying = _playing;
        at = _pos;
        return _halt();
      },
      resume: () async {
        final u = _url;
        if (u == null) return;
        await open(u, _hdrs, live: _live);
        if (!_live && at > Duration.zero) await seek(at);
        if (!wasPlaying) await Media3Player.vlc<void>('pause');
      },
    );
  }

  final bool softwareVideo;
  Map<String, String> _hdrs = const {};

  _BgGuard? _bg;
  Timer? _poll;
  String? _url;
  bool _live = false;
  Duration _pos = Duration.zero, _dur = Duration.zero;
  bool _playing = false, _buffering = false, _ended = false;
  double _rate = 1.0;
  int _delayMs = 0, _w = 0, _h = 0;
  String _error = '';
  final _tex = ValueNotifier<int?>(null); // libVLC görüntü dokusu
  final _aspect = ValueNotifier<double>(16 / 9);
  final _subTex = ValueNotifier<int?>(null); // altyazı dokusu
  final _subOn = ValueNotifier<bool>(false);
  // Takılma denetimi (film/dizi): yayın VLC'de kalır, aynı yerden yeniden açılır.
  static const _stallTicks = 40; // 20 sn (tur 500 ms)
  int _still = 0, _moved = 0, _stalls = 0, _lastRaw = -1;
  Duration _target = Duration.zero; // son istenen konum
  String? _reAudio, _reSub; // yeniden açılışta geri seçilecek izler
  Map<dynamic, dynamic> _inf = const {}; // oynatma bilgisi için ham değerler
  List<ETrack> _audio = const [];
  List<ETrack> _subs = const [ETrack('no')];
  ETrack? _audioSel;
  ETrack? _subSel = const ETrack('no');

  final _posC = StreamController<Duration>.broadcast();
  final _durC = StreamController<Duration>.broadcast();
  final _playC = StreamController<bool>.broadcast();
  final _bufC = StreamController<bool>.broadcast();
  final _doneC = StreamController<bool>.broadcast();
  final _errC = StreamController<String>.broadcast();
  final _failC = StreamController<String>.broadcast();

  Future<void> _tick() async {
    final m = await Media3Player.vlc<Map<dynamic, dynamic>>('state');
    if (m == null || m.isEmpty || _poll == null) return;
    // Ekran kapanmasın. Her turda gönderilir: kapanan ExoPlayer görünümü
    // VLC açıldıktan sonra bu bayrağı silebiliyor.
    Media3Player.keepAwake(true).catchError((_) {});
    final raw = (m['pos'] as num).toInt();
    final d = Duration(milliseconds: (m['dur'] as num).toInt());
    if (d != _dur) _durC.add(_dur = d);
    // İlk görüntü/ses akana kadar "oynuyor" denmez: canlı yayın denetimi
    // açılışı bitmeden yayını yeniden başlatmasın.
    final started = raw > 0 || ((m['w'] as num) > 0);
    final playing = m['playing'] == true && started;
    // Bazı canlı yayınlarda libVLC saat vermez (hep 0): konum elle ilerletilir.
    if (_live && raw == 0) {
      if (playing && m['buffering'] != true) {
        _pos += const Duration(milliseconds: 500);
      }
    } else {
      _pos = Duration(milliseconds: raw);
    }
    if (playing != _playing) _playC.add(_playing = playing);
    final buffering = m['buffering'] == true;
    if (buffering != _buffering) _bufC.add(_buffering = buffering);
    final ended = m['ended'] == true;
    if (ended != _ended) _doneC.add(_ended = ended);
    final error = '${m['error']}';
    _inf = m;
    final vw = (m['vw'] as num?)?.toDouble() ?? 0;
    final vh = (m['vh'] as num?)?.toDouble() ?? 0;
    if (vw > 0 && vh > 0) _aspect.value = vw / vh;
    if (error != _error) {
      _error = error;
      if (error.isNotEmpty) _errC.add(error);
    }
    _w = (m['w'] as num).toInt();
    _h = (m['h'] as num).toInt();
    ETrack? asel, ssel;
    List<ETrack> read(dynamic list, void Function(ETrack) selected) => [
          for (final x in list as List)
            () {
              final t = ETrack('${x['id']}', title: '${x['title']}');
              if (x['sel'] == true) selected(t);
              return t;
            }()
        ];
    _audio = read(m['audio'], (t) => asel = t);
    _subs = [const ETrack('no'), ...read(m['subs'], (t) => ssel = t)];
    _audioSel = asel;
    _subSel = ssel ?? const ETrack('no');
    final subTex = (m['subTex'] as num?)?.toInt();
    if (subTex != null && _tex.value != null) _subTex.value = subTex;
    _subOn.value = _subSel!.id != 'no';
    _restoreTracks();
    _posC.add(_pos);
    _checkStall(raw, ended, (m['state'] as num?)?.toInt() ?? 0, error);
  }

  void _restoreTracks() {
    if (!_playing) return;
    final a = _reAudio, s = _reSub;
    if (a != null && _audio.any((t) => t.id == a)) {
      _reAudio = null;
      setAudio(ETrack(a)).catchError((_) {});
    }
    if (s != null && (s == 'no' || _subs.any((t) => t.id == s))) {
      _reSub = null;
      setSubtitle(ETrack(s)).catchError((_) {});
    }
  }

  void _checkStall(int raw, bool ended, int state, String error) {
    final moved = raw != _lastRaw;
    _lastRaw = raw;
    // 4: duraklatıldı. Hata ayrı yoldan bildirilir.
    if (_live || ended || state == 4 || error.isNotEmpty) {
      _still = 0;
      return;
    }
    if (moved && raw > 0) {
      _still = 0;
      if (++_moved >= 20) _stalls = 0; // yeniden düzgün akıyor
      return;
    }
    _moved = 0;
    if (++_still < _stallTicks) return;
    _still = 0;
    if (_stalls < 2) {
      _stalls++;
      _reopen().catchError((Object e) {
        _errC.add('VLC: $e');
      });
    } else if (_stalls == 2) {
      _stalls++;
      _errC.add('Yayın oynatılamadı');
    }
  }

  Future<void> _reopen() async {
    final u = _url;
    if (u == null) return;
    final at = _pos > Duration.zero ? _pos : _target;
    _reAudio = _audioSel?.id;
    _reSub = _subSel?.id;
    await _halt();
    if (_url != u) return;
    await open(u, _hdrs, live: _live);
    if (_url == u && at > Duration.zero) await seek(at);
  }

  @override
  Future<void> open(String url, Map<String, String> headers,
      {required bool live}) async {
    if (!lic.gateOk) throw StateError('gate'); // ikinci lisans kapısı
    if (url != _url) {
      _stalls = 0;
      _target = Duration.zero;
      _reAudio = _reSub = null;
    }
    _still = _moved = 0;
    _lastRaw = -1;
    _subTex.value = null;
    _subOn.value = false;
    _url = url;
    _hdrs = headers;
    _live = live;
    _pos = _dur = Duration.zero;
    _playing = _ended = false;
    _error = '';
    String? header(String name) {
      for (final e in headers.entries) {
        if (e.key.toLowerCase() == name) return e.value;
      }
      return null;
    }

    _tex.value = null;
    _inf = const {};
    // Arka plandayken oynatıcı başlatılmaz, uygulamaya dönülünce açılır.
    await _Foreground.wait();
    if (_url != url) return; // beklerken durduruldu ya da başka yayın istendi
    final saved = live || HybridEngine.forceSoftware.contains(url)
        ? null
        : app.resumeOf(url);
    _tex.value = await Media3Player.vlc<int>('open', {
      'url': url,
      'agent': header('user-agent') ??
          'Mozilla/5.0 (Linux; Android 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36',
      'referer': header('referer'),
      'live': live,
      'software': softwareVideo,
      'audioLang': app.s('alang'),
      'subLang': app.s('slang'),
      'start': saved != null && saved > const Duration(seconds: 5)
          ? saved.inMilliseconds
          : 0,
    });
    if (_url != url) {
      // Açılırken durduruldu: yerel oynatıcı geride kalmasın.
      if (_url == null) await _halt();
      return;
    }
    if (_delayMs != 0) await setAudioDelay(_delayMs);
    if (_rate != 1.0) await setRate(_rate); // yeni oynatıcı 1x başlar
    _poll?.cancel();
    _poll = Timer.periodic(
        const Duration(milliseconds: 500), (_) => _tick().catchError((_) {}));
  }

  @override
  Future<void> stop() {
    _url = null; // durdurulan yayın arka plandan dönüşte yeniden açılmasın
    return _halt();
  }

  Future<void> _halt() {
    Media3Player.keepAwake(false).catchError((_) {});
    _poll?.cancel();
    _poll = null;
    _playing = false;
    _tex.value = null;
    _subTex.value = null;
    return Media3Player.vlc<void>('stop');
  }

  @override
  Future<void> seek(Duration d) {
    _target = d;
    _still = 0;
    return Media3Player.vlc<void>('seek', {'value': d.inMilliseconds});
  }
  @override
  Future<void> playOrPause() => Media3Player.vlc<void>('playPause');
  @override
  Future<void> setRate(double r) {
    _rate = r;
    return Media3Player.vlc<void>('rate', {'value': r});
  }

  @override
  Future<void> setAudioDelay(int ms) {
    _delayMs = ms;
    return Media3Player.vlc<void>('delay', {'value': ms});
  }

  @override
  Future<void> setAudio(ETrack t) =>
      Media3Player.vlc<void>('audio', {'value': int.tryParse(t.id) ?? -1});
  @override
  Future<void> setSubtitle(ETrack t) =>
      Media3Player.vlc<void>('sub', {'value': int.tryParse(t.id) ?? -1});

  static String _codec(String d) {
    final s = d.toLowerCase();
    if (s.contains('hevc') || s.contains('265')) return 'hevc';
    if (s.contains('264') || s.contains('avc')) return 'h264';
    if (s.contains('vp9')) return 'vp9';
    if (s.contains('av1')) return 'av1';
    if (s.contains('video') && s.contains('mpeg')) return 'mpeg2video';
    if (s.contains('e-ac') || s.contains('eac3')) return 'eac3';
    if (s.contains('ac3') || s.contains('a52')) return 'ac3';
    if (s.contains('aac')) return 'aac';
    if (s.contains('dts')) return 'dts';
    if (s.contains('opus')) return 'opus';
    if (s.contains('mpeg audio')) return 'mp2';
    return '';
  }

  static const _codecNames = {
    'hevc': 'H.265', 'h264': 'H.264', 'vp9': 'VP9', 'av1': 'AV1',
    'mpeg2video': 'MPEG-2', 'eac3': 'E-AC3', 'ac3': 'AC3', 'aac': 'AAC',
    'dts': 'DTS', 'opus': 'Opus', 'mp2': 'MPEG Audio',
  };

  static const _langNames = {
    'tur': 'Turkish', 'tr': 'Turkish', 'eng': 'English', 'en': 'English',
    'ger': 'German', 'deu': 'German', 'fre': 'French', 'fra': 'French',
    'spa': 'Spanish', 'ita': 'Italian', 'rus': 'Russian', 'ara': 'Arabic',
  };

  @override
  Future<Map<String, String>> stats() async {
    if (_inf.isEmpty) return <String, String>{};
    double num_(String k) => (_inf[k] as num?)?.toDouble() ?? 0;
    final vdesc = '${_inf['vcodec'] ?? ''}', adesc = '${_inf['acodec'] ?? ''}';
    final vc = _codec(vdesc), ac = _codec(adesc);
    final vName = _codecNames[vc] ?? vdesc;
    final aName = _codecNames[ac] ??
        (adesc.isNotEmpty ? adesc : '${_inf['aname'] ?? '-'}');
    final fps = num_('fps');
    final ch = num_('ach').toInt(), sr = num_('asr').toInt();
    final lost = num_('lost').toInt(), shown = num_('shown').toInt();
    final lang = '${_inf['alang'] ?? ''}';

    var audio = aName;
    if (ch > 0) {
      audio += ', ${ch == 1 ? 'Mono' : ch == 2 ? 'Stereo' : ch == 6 ? '5.1' : ch == 8 ? '7.1' : '$ch ch'}';
    }
    if (sr > 0) audio += ', ${(sr / 1000).toStringAsFixed(1)} kHz';
    if (lang.isNotEmpty && lang != 'und') {
      audio += ', ${_langNames[lang] ?? lang}';
    }

    var display = '-';
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isNotEmpty) {
      final d = views.first.display;
      display = '${d.size.width.round()}×${d.size.height.round()}, '
          '${d.refreshRate.toStringAsFixed(2)} Hz';
    }

    final path = (Uri.tryParse(_url ?? '')?.path ?? '').toLowerCase();
    var box = path.endsWith('.mkv')
        ? 'Matroska'
        : path.endsWith('.mp4')
            ? 'MP4'
            : path.endsWith('.m3u8')
                ? 'HLS'
                : path.endsWith('.ts')
                    ? 'MPEG-TS'
                    : (_live ? 'Live' : '-');
    final subs = _subs.length - 1;

    final panel = [
      'Video\t${_w <= 0 ? '-' : '${vName.isEmpty ? '' : '$vName, '}$_w×$_h${fps > 0 ? ', ${fps.toStringAsFixed(2)} fps' : ''}'}',
      'Video decoder\tVLC',
      'Dropped frames\t$lost of ${lost + shown}',
      'Audio\t$audio',
      'Audio decoder\tVLC (software)',
      'Audio output\tVLC',
      'Subtitles\t${_subSel == null || _subSel!.id == 'no' ? 'Off' : 'On'}, $subs ${subs == 1 ? 'track' : 'tracks'}',
      'Display\t$display',
      'Stream\t$box',
      'Data rate\t${num_('mbps').toStringAsFixed(1)} Mbps',
      'Buffer\t%${num_('percent').toInt()}',
      'Status\tdurum ${num_('state').toInt()}, ${_inf['out'] == true ? 'görüntü bağlı' : 'görüntü yok'}${_error.isEmpty ? '' : ', $_error'}',
    ].join('\n');

    return {
      'decoder': 'VLC',
      'w': '$_w',
      'h': '$_h',
      'srcfps': '$fps',
      'vfmt': vc,
      'acodec': ac,
      'ach': '$ch',
      'asr': '$sr',
      'panel': panel,
    };
  }

  @override
  Widget buildVideo(
      {required BoxFit fit,
      double? ratio,
      bool live = false,
      bool underlay = false}) {
    return ColoredBox(
      color: Colors.black,
      child: ListenableBuilder(
        listenable: Listenable.merge([_tex, _aspect, _subTex, _subOn]),
        builder: (_, __) {
          final id = _tex.value;
          if (id == null) return const SizedBox.expand();
          return ClipRect(
            child: SizedBox.expand(
              child: FittedBox(
                // Sabit oran seçiliyse kutu o orana uzatılır.
                fit: fit,
                child: SizedBox(
                  width: (ratio ?? _aspect.value) * 1000,
                  height: 1000,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Texture(textureId: id),
                      // Altyazı görüntüyle aynı ölçekte üstüne çizilir.
                      if (_subOn.value && _subTex.value != null)
                        Texture(textureId: _subTex.value!),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Future<void> dispose() async {
    _bg?.dispose();
    await stop();
    for (final c in [_posC, _durC, _playC, _bufC, _doneC, _errC, _failC]) {
      await c.close();
    }
  }

  @override
  set hdrHint(bool v) {}
  @override
  Duration get position => _pos;
  @override
  Duration get duration => _dur;
  @override
  bool get playing => _playing;
  @override
  bool get buffering => _buffering;
  @override
  double get rate => _rate;
  @override
  List<ETrack> get audioTracks => _audio;
  @override
  List<ETrack> get subtitleTracks => _subs;
  @override
  ETrack? get audioSel => _audioSel;
  @override
  ETrack? get subSel => _subSel;
  @override
  int get lastErrorCode => 0;
  @override
  String get lastError => _error;
  @override
  String? get currentUrl => _url;
  @override
  String get audioProblem => '';
  @override
  Stream<Duration> get positionStream => _posC.stream;
  @override
  Stream<Duration> get durationStream => _durC.stream;
  @override
  Stream<bool> get playingStream => _playC.stream;
  @override
  Stream<bool> get bufferingStream => _bufC.stream;
  @override
  Stream<bool> get completedStream => _doneC.stream;
  @override
  Stream<String> get errorStream => _errC.stream;
  @override
  Stream<String> get audioFailStream => _failC.stream;
}

// ---------------------------------------------------------------- Media3

class Media3Engine implements PEngine {
  Media3Engine() {
    _sub = Media3Player.events.listen(_on);
    _bg = _BgGuard(
      isPlaying: () => _playing,
      pause: () => Media3Player.playPause(),
      resume: () async {
        final u = _url;
        if (_live && u != null) {
          await open(u, _hdrs, live: true);
        } else {
          await Media3Player.playPause();
        }
      },
    );
  }

  _BgGuard? _bg;
  Map<String, String> _hdrs = const <String, String>{};
  // Videonun gerçek boyutu (Flutter Texture modunda en-boy oranı için).
  final ValueNotifier<bool> _isHdr = ValueNotifier<bool>(false);
  bool _hdrHint = false;

  @override
  set hdrHint(bool v) {
    if (_hdrHint == v) return;
    _hdrHint = v;
    _hdrTick.value++; // arayüzü yeniden kurdurur
  }

  final ValueNotifier<int> _hdrTick = ValueNotifier<int>(0);
  final ValueNotifier<Size> _vsize = ValueNotifier<Size>(Size.zero);
  // Canlı 4K + 10-bit (ör. TRT 4K 50 fps): zayıf GPU'lu kutularda (Mi Box, Mali-450) Flutter Texture
  // yolu yetişemiyor; yalnızca bu yayınlar kopyasız SurfaceView'a alınır. Diğer yayınlar etkilenmez.
  final ValueNotifier<bool> _heavyLive = ValueNotifier<bool>(false);
  // Flutter Texture modunda altyazı metni (native onCues'tan gelir).
  final ValueNotifier<String> _cue = ValueNotifier<String>('');

  StreamSubscription<Map<dynamic, dynamic>>? _sub;
  bool _live = false;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _buffering = false;
  bool _ended = false;
  double _rate = 1.0;
  int _errCode = 0;
  String _errMsg = '';
  List<ETrack> _audio = const [];
  List<ETrack> _subs = const [ETrack('no')];
  ETrack? _audioSel;
  ETrack? _subSel = const ETrack('no');

  final StreamController<Duration> _posC = StreamController.broadcast();
  final StreamController<Duration> _durC = StreamController.broadcast();
  final StreamController<bool> _playC = StreamController.broadcast();
  final StreamController<bool> _bufC = StreamController.broadcast();
  final StreamController<bool> _doneC = StreamController.broadcast();
  final StreamController<String> _errC = StreamController.broadcast();
  final StreamController<String> _failC = StreamController.broadcast();
  bool _audioFailSent = false;
  String _audioProb = '';

  void _on(Map<dynamic, dynamic> m) {
    switch (m['t']) {
      case 'pos':
        _pos = Duration(milliseconds: (m['p'] as num).toInt());
        final d = Duration(milliseconds: (m['d'] as num).toInt());
        if (d != _dur) {
          _dur = d;
          _durC.add(d);
        }
        _posC.add(_pos);
        break;
      case 'state':
        final pl = m['playing'] == true;
        final bf = m['buffering'] == true;
        final en = m['ended'] == true;
        if (pl != _playing) {
          _playing = pl;
          _playC.add(pl);
        }
        if (bf != _buffering) {
          _buffering = bf;
          _bufC.add(bf);
        }
        if (en != _ended) {
          _ended = en;
          _doneC.add(en);
        }
        break;
      case 'hdr':
        _isHdr.value = m['hdr'] == true;
        break;
      case 'size':
        _isHdr.value = m['hdr'] == true;
        final sw = (m['w'] as num?)?.toDouble() ?? 0;
        final sh = (m['h'] as num?)?.toDouble() ?? 0;
        final par = (m['par'] as num?)?.toDouble() ?? 1.0;
        if (sw > 0 && sh > 0) {
          _vsize.value = Size(sw * (par > 0 ? par : 1.0), sh);
        }
        break;
      case 'cues':
        _cue.value = '${m['text'] ?? ''}';
        break;
      case 'tracks':
        final a = <ETrack>[];
        ETrack? asel;
        for (final x in (m['audio'] as List? ?? const [])) {
          final t = ETrack('${x['id']}',
              title: '${x['title'] ?? ''}', language: '${x['lang'] ?? ''}');
          a.add(t);
          if (x['sel'] == true) asel = t;
        }
        final s = <ETrack>[const ETrack('no')];
        ETrack? ssel;
        for (final x in (m['text'] as List? ?? const [])) {
          final t = ETrack('${x['id']}',
              title: '${x['title'] ?? ''}', language: '${x['lang'] ?? ''}');
          s.add(t);
          if (x['sel'] == true) ssel = t;
        }
        final pr = '${m['audioProblem'] ?? ''}';
        if (pr.isEmpty && _audioProb.isNotEmpty) _failC.add('');
        _audioProb = pr;
        if (pr.isNotEmpty && !_audioFailSent) {
          _audioFailSent = true;
          _failC.add(pr);
        }
        _audio = a;
        _audioSel = asel;
        _subs = s;
        _subSel = ssel ?? const ETrack('no');
        break;
      case 'videoOk': // görüntü geldi: boş değer uyarıyı kaldırır
        _failC.add('');
        break;
      case 'videoProblem':
        // Video izi var ama görüntü gelmiyor: 'video:' önekiyle haber ver.
        _failC.add('video:${m['mime'] ?? ''}|${m['h'] ?? 0}');
        break;
      case 'error':
        _errCode = (m['code'] as num?)?.toInt() ?? 0;
        _errMsg = '${m['msg']}';
        _errC.add('${m['msg']}');
        break;
    }
  }

  @override
  Duration get position => _pos;
  @override
  Duration get duration => _dur;
  @override
  bool get playing => _playing;
  @override
  bool get buffering => _buffering;
  @override
  double get rate => _rate;
  @override
  int get lastErrorCode => _errCode;
  @override
  String get lastError => _errMsg;
  String? _url;
  @override
  String? get currentUrl => _url;
  @override
  List<ETrack> get audioTracks => _audio;
  @override
  List<ETrack> get subtitleTracks => _subs;
  @override
  ETrack? get audioSel => _audioSel;
  @override
  ETrack? get subSel => _subSel;

  @override
  Stream<Duration> get positionStream => _posC.stream;
  @override
  Stream<Duration> get durationStream => _durC.stream;
  @override
  Stream<bool> get playingStream => _playC.stream;
  @override
  Stream<bool> get bufferingStream => _bufC.stream;
  @override
  Stream<bool> get completedStream => _doneC.stream;
  @override
  Stream<String> get errorStream => _errC.stream;
  @override
  Stream<String> get audioFailStream => _failC.stream;
  @override
  String get audioProblem => _audioProb;

  @override
  Future<void> open(String url, Map<String, String> headers,
      {required bool live}) {
    // İkinci, bağımsız lisans kapısı (allowed'dan farklı koddan): yalnızca tek getter'ı yamalamak yetmez.
    if (!lic.gateOk) return Future.error(StateError('gate'));
    _live = live;
    _url = url;
    _hdrs = headers;
    _heavyLive.value = false; // 4K yüzeyi her açılışta yeniden konumlandırılsın
    _isHdr.value = false; // önceki HDR filmin bayrağı yeni açılışa (özellikle canlıya) taşınmasın
    _audioFailSent = false;
    _audioProb = '';
    _pos = Duration.zero;
    _dur = Duration.zero;
    _rate = 1.0;
    _errCode = 0;
    _audio = const [];
    _audioSel = null;
    _subs = const [ETrack('no')];
    _subSel = const ETrack('no');
    final n = int.tryParse(app.s('buffer', 'auto'));
    // Performans modu (varsayılan açık): otomatik tamponu büyütür (4K/1080p akıcılığı).
    final perf = !app.b('perf_off');
    final mb = n != null
        ? n.clamp(16, 96).toInt()
        : (live ? (perf ? 48 : 32) : (perf ? 96 : 64));
    Future<void> start(String target) => Media3Player.open(
      videoDecoder: app.s('vdec', 'auto'),
      audioDecoder: app.s('adec', 'auto'),
      url: target,
      headers: headers,
      live: live,
      bufferMb: mb,
      audioLang: app.s('alang'),
      subLang: app.s('slang'),
      liveStartMs: liveStartMs(),
    );
    return live ? _LowerLive.resolve(url).then(start) : start(url);
  }

  @override
  Future<void> stop() async {
    _playing = false;
    await Media3Player.stop();
  }

  @override
  Future<void> seek(Duration d) => Media3Player.seek(d.inMilliseconds);
  @override
  Future<void> playOrPause() => Media3Player.playPause();

  @override
  Future<void> setAudioDelay(int ms) => Media3Player.setAudioDelay(ms);

  @override
  Future<void> setRate(double r) async {
    _rate = r;
    await Media3Player.setRate(r);
  }

  @override
  Future<void> setAudio(ETrack t) => Media3Player.selectTrack('audio', t.id);
  @override
  Future<void> setSubtitle(ETrack t) => Media3Player.selectTrack('text', t.id);

  @override
  Future<Map<String, String>> stats() async {
    Map<String, String> m;
    try {
      m = await Media3Player.stats();
    } catch (_) {
      return const <String, String>{};
    }
    final heavy = (int.tryParse(m['h'] ?? '') ?? 0) >= 2000 &&
        (m['hdrinfo'] ?? '').contains('bit=10');
    if (_heavyLive.value != heavy) _heavyLive.value = heavy;
    final fps = m['fps'] ?? '0';
    final src = m['srcfps'] ?? fps;
    return <String, String>{
      'decoder': m['decoder'] ?? '-',
      // Gerçek video yüzeyi modu (çözücü her modda MediaCodec -> Surface'e yazar).
      'vo': media3UnderlayActive.value
          ? 'SurfaceView (alt katman)'
          : switch (_kVsurf) {
        'flutter' => 'Flutter Texture',
        'texture' => 'TextureView',
        _ => 'SurfaceView',
      },
      'codec': m['codec'] ?? '-',
      'w': m['w'] ?? '-',
      'h': m['h'] ?? '-',
      'srcfps': src,
      'fps': fps,
      'dropped': m['dropped'] ?? '-',
      'ddropped': m['ddropped'] ?? '-',
      'delayed': m['delayed'] ?? '-',
      'avsync': m['avsync'] ?? '-',
      'buffer': m['buffer'] ?? '-',
      'ach': m['ach'] ?? '0',
      'vfmt': m['vfmt'] ?? '',
      // Rozet yalnızca gerçek tespite dayanır (çözücü/format); addaki "HDR" yazısı sayılmaz.
      'hdr': (m['hdr'] == 'true' || _isHdr.value) ? '1' : '0',
      'hdrinfo': m['hdrinfo'] ?? '',
      'acodec': m['acodec'] ?? '',
      'asr': m['asr'] ?? '0',
      'aunsup': m['aunsup'] ?? '',
      'adec': m['adec'] ?? '',
      'ffmpeg': m['ffmpeg'] ?? '',
      'pstate': m['pstate'] ?? '',
      'ff': m['ff'] ?? '',
      'panel': m['panel'] ?? '',
    };
  }

  @override
  Widget buildVideo(
      {required BoxFit fit,
      double? ratio,
      bool live = false,
      bool underlay = false}) {
    final vs = _kVsurf;
    if (vs != 'texture') {
      // Platform view yok: video Flutter dokusu olarak çizilir (canlı + film/dizi).
      // HDR içerikte (veya ayar SurfaceView ise) tam ekran oynatıcıda alt katman.
      final tv = ListenableBuilder(
        listenable: Listenable.merge([_isHdr, _hdrTick, _heavyLive]),
        builder: (context, _) {
          final hdr = _isHdr.value || _hdrHint;
          final f = ratio != null ? BoxFit.fill : fit;
          // Canlı yayında HDR nedeniyle SurfaceView'a geçilmez (akıcı Flutter Texture kalır);
          // yalnızca film/dizide HDR ise ya da ayar açıkça SurfaceView ise alt katman.
          return underlay && ((hdr && !live) || (live && _heavyLive.value) || vs == 'surface')
              ? CustomPaint(
                  painter: const _VideoHole(),
                  child: Media3Underlay(fit: f, size: _vsize))
              : Media3TextureView(
                  key: const ValueKey('m3flutter'), fit: f, size: _vsize);
        },
      );
      final Widget core = ratio != null
          ? Center(child: AspectRatio(aspectRatio: ratio, child: tv))
          : tv;
      // Altyazı: PlayerView olmadığı için Flutter tarafında çizilir (yalnızca metin altyazıları).
      return Stack(
        fit: StackFit.expand,
        children: [
          core,
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<String>(
                valueListenable: _cue,
                builder: (context, t, _) => SubtitleText(t),
              ),
            ),
          ),
        ],
      );
    }
    final mode =
        fit == BoxFit.fill ? 'fill' : (fit == BoxFit.cover ? 'zoom' : 'fit');
    final tex = vs == 'texture';
    if (ratio != null) {
      return Center(
        child: AspectRatio(
          aspectRatio: ratio,
          child: Media3View(
              key: ValueKey('m3$tex'), resize: 'fill', texture: tex),
        ),
      );
    }
    return Media3View(key: ValueKey('m3$tex'), resize: mode, texture: tex);
  }

  @override
  Future<void> dispose() async {
    _bg?.dispose();
    await _sub?.cancel();
    try {
      await Media3Player.release();
    } catch (_) {}
    await _posC.close();
    await _durC.close();
    await _playC.close();
    await _bufC.close();
    await _doneC.close();
    await _errC.close();
    await _failC.close();
  }
}

/// Video yüzeyi artık seçilmiyor; her cihazda Flutter Texture (HDR filmde alt katman).
const String _kVsurf = 'flutter';

/// Altındaki zemini siler: arkadaki SurfaceView bu dikdörtgenden görünür.
class _VideoHole extends CustomPainter {
  const _VideoHole();
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..blendMode = BlendMode.clear);
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
