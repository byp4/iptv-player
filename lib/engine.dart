part of 'main.dart';

// Oynatıcı motoru soyutlaması: VLC (LibVLC) ve Media3 (ExoPlayer) aynı arayüzle kullanılır.

class ETrack {
  final String id;
  final String? title;
  final String? language;
  const ETrack(this.id, {this.title, this.language});
}

abstract class PEngine {
  bool get isMedia3;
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
  Future<void> seek(Duration d);
  Future<void> playOrPause();
  Future<void> setRate(double r);
  Future<void> setAudio(ETrack t);
  Future<void> setSubtitle(ETrack t);
  // Ortak anahtarlar: decoder, vo, codec, w, h, srcfps, fps, dropped, ddropped,
  // delayed, avsync, buffer, ach
  Future<Map<String, String>> stats();
  Widget buildVideo({required BoxFit fit, double? ratio, bool live = false});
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

// ------------------------------------------------------------------- VLC

// VLC altyazı ve ağ ayarları (yeni oynatıcı örneği açılırken uygulanır).
List<String> _vlcOptions() {
  final pct = {'small': 70, 'medium': 100, 'large': 140, 'xlarge': 180}[
          app.s('sub_size', 'medium')] ??
      100;
  final rgb = {
        'white': 0xFFFFFF,
        'yellow': 0xFFFF00,
        'green': 0xB2FF59,
        'cyan': 0x18FFFF,
      }[app.s('sub_color', 'white')] ??
      0xFFFFFF;
  final style = app.s('sub_style', 'box');
  final outline = app.s('sub_outline', 'on') == 'on';
  return <String>[
    '--http-reconnect',
    '--sub-text-scale=$pct',
    '--freetype-color=$rgb',
    if (style == 'bold') '--freetype-bold',
    if (style == 'box') '--freetype-background-opacity=170',
    if (style == 'box') '--freetype-background-color=0',
    '--freetype-outline-thickness=${outline ? 4 : 0}',
    '--sub-margin=${app.s('sub_pos', 'low') == 'high' ? 90 : 20}',
  ];
}

class VlcEngine implements PEngine {
  final int _id = VlcPlayer.newId();
  final ValueNotifier<int?> _tex = ValueNotifier<int?>(null);
  final ValueNotifier<Size> _vsize = ValueNotifier<Size>(Size.zero);
  late final Future<void> _ready;
  StreamSubscription<Map<dynamic, dynamic>>? _sub;
  _BgGuard? _bg;
  Map<String, String> _hdrs = const <String, String>{};
  bool _live = false;
  bool _disposed = false;

  VlcEngine() {
    _sub = VlcPlayer.events.where((m) => m['id'] == _id).listen(_on);
    _ready = VlcPlayer.create(_id, _vlcOptions()).then((t) {
      if (_disposed) {
        VlcPlayer.release(_id).catchError((_) {});
        return;
      }
      _tex.value = t;
    });
    _bg = _BgGuard(
      isPlaying: () => _playing,
      pause: () => VlcPlayer.playPause(_id),
      resume: () async {
        final u = _url;
        if (_live && u != null) {
          await open(u, _hdrs, live: true);
        } else {
          await VlcPlayer.playPause(_id);
        }
      },
    );
  }

  // Eski adla uyumluluk: tampon boyutu VLC'de önbellek süresiyle ayarlanır.
  factory VlcEngine.create([int bufBytes = 0]) => VlcEngine();

  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _buffering = false;
  bool _ended = false;
  double _rate = 1.0;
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

  void _on(Map<dynamic, dynamic> m) {
    if (_disposed) return;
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
      case 'size':
        final sw = (m['w'] as num?)?.toDouble() ?? 0;
        final sh = (m['h'] as num?)?.toDouble() ?? 0;
        if (sw > 0 && sh > 0) _vsize.value = Size(sw, sh);
        break;
      case 'tracks':
        final a = <ETrack>[];
        ETrack? asel;
        for (final x in (m['audio'] as List? ?? const [])) {
          final t = ETrack('${x['id']}',
              title: '${x['title'] ?? ''}', language: null);
          a.add(t);
          if (x['sel'] == true) asel = t;
        }
        final s = <ETrack>[const ETrack('no')];
        ETrack? ssel;
        for (final x in (m['text'] as List? ?? const [])) {
          final t = ETrack('${x['id']}',
              title: '${x['title'] ?? ''}', language: null);
          s.add(t);
          if (x['sel'] == true) ssel = t;
        }
        _audio = a;
        _audioSel = asel;
        _subs = s;
        _subSel = ssel ?? const ETrack('no');
        break;
      case 'error':
        _errMsg = '${m['msg']}';
        _errC.add(_errMsg);
        break;
    }
  }

  @override
  bool get isMedia3 => false;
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
  int get lastErrorCode => 0;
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
  Stream<String> get audioFailStream => const Stream<String>.empty();
  @override
  String get audioProblem => '';

  @override
  Future<void> open(String url, Map<String, String> headers,
      {required bool live}) async {
    _live = live;
    _url = url;
    _hdrs = headers;
    _pos = Duration.zero;
    _dur = Duration.zero;
    _rate = 1.0;
    _errMsg = '';
    _audio = const [];
    _audioSel = null;
    _subs = const [ETrack('no')];
    _subSel = const ETrack('no');
    try {
      await _ready;
    } catch (e) {
      _errMsg = 'VLC başlatılamadı: $e';
      _errC.add(_errMsg);
      return;
    }
    if (_disposed) return;
    final hwSet = _hwFor(url);
    final hw = hwSet == 'no'
        ? 'no'
        : (hwSet == 'auto' ? 'auto' : 'force');
    // Önbellek (ms): canlıda ayardaki başlangıç tamponu, film/dizide performans moduna göre.
    final perf = !app.b('perf_off');
    final cache = live ? liveStartMs() + 500 : (perf ? 8000 : 4000);
    await VlcPlayer.open(
      _id,
      url: url,
      headers: headers,
      live: live,
      cacheMs: cache,
      hw: hw,
      audioLang: app.s('alang'),
      subLang: app.s('slang'),
    );
  }

  @override
  Future<void> stop() async {
    _playing = false;
    await _ready;
    if (_disposed) return;
    await VlcPlayer.stop(_id);
  }

  @override
  Future<void> seek(Duration d) async {
    await _ready;
    if (_disposed) return;
    await VlcPlayer.seek(_id, d.inMilliseconds);
  }

  @override
  Future<void> playOrPause() async {
    await _ready;
    if (_disposed) return;
    await VlcPlayer.playPause(_id);
  }

  @override
  Future<void> setRate(double r) async {
    _rate = r;
    await _ready;
    if (_disposed) return;
    await VlcPlayer.setRate(_id, r);
  }

  @override
  Future<void> setAudio(ETrack t) async {
    await _ready;
    if (_disposed) return;
    await VlcPlayer.selectTrack(_id, 'audio', t.id);
  }

  @override
  Future<void> setSubtitle(ETrack t) async {
    await _ready;
    if (_disposed) return;
    await VlcPlayer.selectTrack(_id, 'text', t.id);
  }

  @override
  Future<Map<String, String>> stats() async {
    Map<String, String> m;
    try {
      await _ready;
      if (_disposed) return const <String, String>{};
      m = await VlcPlayer.stats(_id);
    } catch (_) {
      return const <String, String>{};
    }
    final fps = m['fps'] ?? '0';
    return <String, String>{
      'decoder': m['decoder'] ?? '-',
      'vo': 'Flutter Texture (VLC)',
      'codec': m['codec'] ?? '-',
      'w': m['w'] ?? '-',
      'h': m['h'] ?? '-',
      'srcfps': m['srcfps'] ?? fps,
      'fps': fps,
      'dropped': m['dropped'] ?? '-',
      'ddropped': '-',
      'delayed': '-',
      'avsync': '0',
      'buffer': '-',
      'ach': m['ach'] ?? '0',
      'vfmt': '',
      'acodec': m['acodec'] ?? '',
      'asr': m['asr'] ?? '0',
      'tpos': '${_pos.inSeconds}',
      'pstate': m['pstate'] ?? '',
      'aunsup': '',
    };
  }

  @override
  Widget buildVideo({required BoxFit fit, double? ratio, bool live = false}) {
    final tv = VlcTextureView(
      key: const ValueKey('vlcflutter'),
      texture: _tex,
      fit: ratio != null ? BoxFit.fill : fit,
      size: _vsize,
    );
    return ratio != null
        ? Center(child: AspectRatio(aspectRatio: ratio, child: tv))
        : tv;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _bg?.dispose();
    await _sub?.cancel();
    try {
      await _ready;
    } catch (_) {}
    try {
      await VlcPlayer.release(_id);
    } catch (_) {}
    await _posC.close();
    await _durC.close();
    await _playC.close();
    await _bufC.close();
    await _doneC.close();
    await _errC.close();
  }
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
  final ValueNotifier<Size> _vsize = ValueNotifier<Size>(Size.zero);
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
      case 'size':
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
  bool get isMedia3 => true;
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
    _live = live;
    _url = url;
    _hdrs = headers;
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
    final mb = n != null ? n.clamp(16, 96).toInt() : (live ? 32 : 64);
    return Media3Player.open(
      url: url,
      headers: headers,
      live: live,
      bufferMb: mb,
      audioLang: app.s('alang'),
      subLang: app.s('slang'),
      liveStartMs: liveStartMs(),
    );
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
    final fps = m['fps'] ?? '0';
    final src = m['srcfps'] ?? fps;
    return <String, String>{
      'decoder': m['decoder'] ?? '-',
      // Gerçek video yüzeyi modu (çözücü her modda MediaCodec -> Surface'e yazar).
      'vo': switch (app.s('vsurf', 'flutter')) {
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
      'ddropped': '-',
      'delayed': '-',
      'avsync': '-',
      'buffer': m['buffer'] ?? '-',
      'ach': m['ach'] ?? '0',
      'vfmt': m['vfmt'] ?? '',
      'acodec': m['acodec'] ?? '',
      'asr': m['asr'] ?? '0',
      'aunsup': m['aunsup'] ?? '',
      'adec': m['adec'] ?? '',
      'ffmpeg': m['ffmpeg'] ?? '',
      'pstate': m['pstate'] ?? '',
      'ff': m['ff'] ?? '',
    };
  }

  @override
  Widget buildVideo({required BoxFit fit, double? ratio, bool live = false}) {
    final vs = app.s('vsurf', 'flutter');
    if (vs == 'flutter') {
      // Platform view yok: video Flutter dokusu olarak çizilir (canlı + film/dizi).
      final tv = Media3TextureView(
        key: const ValueKey('m3flutter'),
        fit: ratio != null ? BoxFit.fill : fit,
        size: _vsize,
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
                builder: (context, t, _) {
                  if (t.isEmpty) return const SizedBox.shrink();
                  return Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0x99000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          child: fm.Text(t,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  height: 1.25)),
                        ),
                      ),
                    ),
                  );
                },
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
