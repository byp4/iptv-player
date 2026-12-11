part of 'main.dart';

const kAspectOpts = {
  'fit': 'Normal',
  'fill': 'Tam ekran (uzat)',
  'w43': '4:3',
  'w169': '16:9',
  'w235': '2.35:1',
  'shrink': 'Küçült',
  'zoom': 'Yakınlaştır',
};

// ---- Film / dizi oynatıcısında gösterilen ek bilgi (poster, yıl, tür) ----
// Detay sayfaları oynatmadan hemen önce kaydeder; oynatıcı buradan okur.
class PlayMeta {
  final String? poster;
  final String year;
  final String genre;
  const PlayMeta({this.poster, this.year = '', this.genre = ''});
}

final Map<String, PlayMeta> _playMeta = {};

void stashPlayMeta(Channel it, Map<String, dynamic> info) {
  final raw = _ms(info, ['releasedate', 'releaseDate', 'release_date', 'year']);
  final year = RegExp(r'(19|20)\d{2}').firstMatch(raw)?.group(0) ?? '';
  final genre = _ms(info, ['genre'])
      .split(RegExp(r'[,/|;]'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .take(2)
      .join(' • ');
  _playMeta[it.kind == Kind.series ? 'series:${it.name}' : it.url] =
      PlayMeta(poster: it.logo, year: year, genre: genre);
}

PlayMeta? _playMetaOf(Channel c) =>
    c.kind == Kind.series ? _playMeta['series:${c.group}'] : _playMeta[c.url];

int stableHash(String s) {
  var h = 5381;
  for (final c in s.codeUnits) {
    h = ((h * 33) ^ c) & 0x7fffffff;
  }
  return h;
}

// Media3'ün görüntü/ses veremediği içerikler (kalıcı): bir sonraki açılışta doğrudan mpv'de açılır.
final Set<int> _mpvMemo = <int>{};
bool _mpvMemoLoaded = false;
bool _inMpvMemo(String url) {
  if (!_mpvMemoLoaded) {
    _mpvMemoLoaded = true;
    for (final x in app.s('mpv_memo').split(',')) {
      final n = int.tryParse(x);
      if (n != null) _mpvMemo.add(n);
    }
  }
  return _mpvMemo.contains(stableHash(url));
}

void _rememberMpv(String url) {
  _inMpvMemo(url);
  _mpvMemo.add(stableHash(url));
  final l = _mpvMemo.toList();
  final keep = l.length > 80 ? l.sublist(l.length - 80) : l;
  app.setS('mpv_memo', keep.join(','));
}

// Kullanıcının bu içerik için Media3'ü elle seçtiği içerikler (kalıcı):
// otomatik mpv geçişleri bunlara dokunmaz.
final Set<int> _m3Memo = <int>{};
bool _m3MemoLoaded = false;
bool _inM3Pin(String url) {
  if (!_m3MemoLoaded) {
    _m3MemoLoaded = true;
    for (final x in app.s('m3_memo').split(',')) {
      final n = int.tryParse(x);
      if (n != null) _m3Memo.add(n);
    }
  }
  return _m3Memo.contains(stableHash(url));
}

void _saveM3Memo() {
  final l = _m3Memo.toList();
  final keep = l.length > 80 ? l.sublist(l.length - 80) : l;
  app.setS('m3_memo', keep.join(','));
}

// Elle seçim: bu içerik Media3'te açılsın (mpv hafızasından çıkar).
void _pinMedia3(String url) {
  _inM3Pin(url);
  _inMpvMemo(url);
  final h = stableHash(url);
  _m3Memo.add(h);
  _mpvMemo.remove(h);
  _saveM3Memo();
  app.setS('mpv_memo', _mpvMemo.join(','));
}

// Elle seçim: bu içerik mpv'de açılsın (Media3 sabitlemesinden çıkar).
void _pinMpv(String url) {
  _inM3Pin(url);
  _m3Memo.remove(stableHash(url));
  _saveM3Memo();
  _rememberMpv(url);
}

// mpv'de görüntü sesten kopan içerikler için otomatik seçilen çözücü (içerik başına).
final Map<String, String> _hwMemo = <String, String>{};

// Donanım çözücünün takıldığı içerikler (kalıcı): bir sonraki açılışta doğrudan yazılım çözücü.
final Set<int> _swMemo = <int>{};
bool _swMemoLoaded = false;
bool _inSwMemo(String url) {
  if (!_swMemoLoaded) {
    _swMemoLoaded = true;
    for (final x in app.s('sw_memo').split(',')) {
      final n = int.tryParse(x);
      if (n != null) _swMemo.add(n);
    }
  }
  return _swMemo.contains(stableHash(url));
}

void _rememberSoftware(String url) {
  _inSwMemo(url);
  _swMemo.add(stableHash(url));
  final l = _swMemo.toList();
  final keep = l.length > 80 ? l.sublist(l.length - 80) : l;
  app.setS('sw_memo', keep.join(','));
}

void _forgetSoftware(String url) {
  _inSwMemo(url);
  if (_swMemo.remove(stableHash(url))) {
    app.setS('sw_memo', _swMemo.join(','));
  }
}

String _hwFor(String url) =>
    _hwMemo[url] ?? (_inSwMemo(url) ? 'no' : app.s('hwdec', 'auto'));

int _aspTs(String v) =>
    v.contains('@') ? (int.tryParse(v.split('@').last) ?? 0) : 0;
String _aspMode(String v) => v.contains('@') ? v.split('@').first : 'fit';

String aspectOf(Channel c) {
  final own = app.s('asp_${stableHash(c.url)}');
  final all = app.s('asp_all');
  final to = _aspTs(own);
  final ta = _aspTs(all);
  if (to == 0 && ta == 0) return 'fit';
  return ta > to ? _aspMode(all) : _aspMode(own);
}

SubtitleViewConfiguration subCfg() {
  final size = {
        'small': 28.0,
        'medium': 40.0,
        'large': 56.0,
        'xlarge': 72.0
      }[app.s('sub_size', 'medium')] ??
      40.0;
  final colors = <String, Color>{
    'white': Colors.white,
    'yellow': Colors.yellow,
    'green': Colors.lightGreenAccent,
    'cyan': Colors.cyanAccent,
  };
  final color = colors[app.s('sub_color', 'white')] ?? Colors.white;
  final style = app.s('sub_style', 'box');
  final outline = app.s('sub_outline', 'on') == 'on';
  return SubtitleViewConfiguration(
    style: TextStyle(
      height: 1.4,
      fontSize: size,
      color: color,
      fontWeight: style == 'bold' ? FontWeight.bold : FontWeight.normal,
      backgroundColor: style == 'box' ? const Color(0xAA000000) : null,
      shadows: outline
          ? const [Shadow(blurRadius: 4, color: Colors.black, offset: Offset(1, 1))]
          : null,
    ),
    padding: EdgeInsets.fromLTRB(
        16, 16, 16, app.s('sub_pos', 'low') == 'high' ? 90 : 24),
  );
}

String _fmtPlayerDur(Duration d) {
  final h = d.inHours;
  final m = (d.inMinutes % 60).toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class _Act {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  _Act(this.icon, this.label, this.onTap, {this.color});
}

class _CtlBtn extends StatelessWidget {
  final _Act a;
  final bool sel;
  const _CtlBtn(this.a, this.sel);
  @override
  Widget build(BuildContext context) {
    final fg = sel ? Colors.black : (a.color ?? Colors.white);
    return GestureDetector(
      onTap: a.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: sel ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(a.icon, color: fg, size: 28),
            const SizedBox(height: 4),
            Text(a.label, style: TextStyle(color: fg, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _PItem {
  final IconData icon;
  final String title;
  final String? sub;
  final Future<void> Function() action;
  _PItem(this.icon, this.title, this.sub, this.action);
}

class PlayerPage extends StatefulWidget {
  final List<Channel> channels;
  final int index;
  // Kanal rehberinden gelirken: rehberdeki küçük ekranın oynatıcısı aynen
  // tam ekrana taşınır (ikinci bir bağlantı ve siyah ekran olmaz).
  final PEngine? sharedEngine;
  final bool alreadyPlaying;
  const PlayerPage({
    super.key,
    required this.channels,
    required this.index,
    this.sharedEngine,
    this.alreadyPlaying = false,
  });
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  // Oynatıcı motoru: varsayılan Media3 (ExoPlayer); mpv yedek/seçenek.
  bool _forceMpv = false; // (kullanılmıyor: motor artık içerik başına tutulur)
  bool? _mpvOverride;
  late bool _owned = widget.sharedEngine == null; // oynatıcıyı bu sayfa mı kapatır
  bool _leftShared = false;
  final Set<String> _mpvUrls = {}; // sesi Media3'ün çözemediği yayınlar: sadece bunlar mpv'de
  String _engineNote = ''; // mpv'ye neden düşüldüğü (teşhis paneli için)
  late PEngine eng = _newEngine();

  bool _wantMpvFor(String url) {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    if (_inM3Pin(url)) return false; // elle Media3 seçilmiş
    return _forceMpv ||
        app.s('engine', 'media3') != 'media3' ||
        _mpvUrls.contains(url) ||
        _inMpvMemo(url);
  }

  PEngine _newEngine() {
    final se = widget.sharedEngine;
    if (se != null && !_leftShared) return se; // rehberin oynatıcısı aynen kullanılır
    final mpv = _mpvOverride ?? _wantMpvFor(_cur.url);
    return mpv ? MpvEngine.create(_bufBytes()) : Media3Engine();
  }

  // Tampon: ayardan; 'Otomatik' = canlıda 64 MB, film/dizide 128 MB.
  int _bufBytes() {
    final n = int.tryParse(app.s('buffer', 'auto'));
    return (n ?? (_live ? 64 : 128)) * 1024 * 1024;
  }
  late int _index = widget.index;
  final FocusNode _root = FocusNode();
  final FocusNode _restartFocus = FocusNode(); // "Baştan başlat" düğmesi (kumanda)
  bool _ui = false;
  bool _busy = false;
  bool _showName = true;
  // Seçili düğme: değişince yalnızca alt çubuk yeniden çizilir (tüm sayfa değil).
  final ValueNotifier<int> _selN = ValueNotifier<int>(1);
  int get _sel => _selN.value;
  set _sel(int v) => _selN.value = v;
  int _row = 1; // 0 = ilerleme çubuğu, 1 = düğmeler
  int _retries = 0;
  String? _epgNow;
  String? _err;
  Timer? _nameTimer;
  Timer? _hideTimer;
  Timer? _retryTimer;
  Timer? _scrubTimer;
  Timer? _errCheck;
  Timer? _infoTimer;
  // ---- Donma bekçisi (yalnızca canlı): konum ilerlemeden takılırsa yayını kendiliğinden yeniler.
  static const int _wdStallTicks = 3; // 3 x 2 sn = 6 sn ilerleme yoksa "donmuş" say
  static const int _wdGraceTicks = 6; // (yeniden) açılıştan sonra 12 sn bekle
  static const int _wdMaxFails = 5; // art arda bu kadar deneme başarısızsa seyrek dene
  static const int _wdSlowTicks = 15; // ... ve 30 sn'de bir dene
  Timer? _watchdog;
  // ---- Ekran kilidi (film / dizi): kilitliyken dokunuşlar ve tuşlar kontrolleri açmaz.
  bool _locked = false;
  bool _lockHint = false; // kilit açma düğmesi geçici olarak görünür
  Timer? _lockTimer;
  // ---- Kaldığı yerden devam (film / dizi)
  Timer? _progTimer;
  bool _progArmed = false; // yeni içeriğin süresi okunana kadar kayıt yapma
  Duration _staleDur = Duration.zero;
  Duration? _resumeFrom; // "kaldığın yerden devam ediliyor" bilgisini gösterir
  Duration _wdPos = Duration.zero;
  int _wdStill = 0;
  int _wdGrace = _wdGraceTicks;
  int _wdGood = 0;
  int _wdFails = 0;
  bool _wdBusy = false;
  // Film/dizi bekçisi: yükleme ya da sarma sonrası hiç ilerlemeyen oynatmayı kurtarır.
  static const int _vodStuckTicks = 6; // mpv: 6 x 2 sn = 12 sn takılı kalırsa müdahale
  static const int _vodStuckTicksM3 = 10; // Media3: 10 x 2 sn = 20 sn (yavaş sunucuya sabır)
  int _vodStill = 0;
  int _vodFails = 0;
  Duration _vodPos = Duration.zero;
  int _lastDropped = -1; // Media3'ün düşürdüğü kare sayısı (bozuk yayın tespiti)
  int _dropStreak = 0;
  // Yayından okunan gerçek bilgiler (boşsa rozet gösterilmez).
  String _fps = '';
  String _aud = '';
  String _qual = '';
  String _acodec = '';
  Timer? _holdTimer;
  Duration? _scrubTo; // ilerleme çubuğunda gösterilen hedef konum
  int _scrubStreak = 0;
  DateTime _lastPress = DateTime(2000);
  DateTime _lastApplied = DateTime(2000);
  final List<StreamSubscription<dynamic>> _subs = [];

  Channel get _cur => widget.channels[_index];
  bool get _live => _cur.kind == Kind.live;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    EpgService.playerActive = true;
    _bindEngine();
    _open(_cur, reopen: !widget.alreadyPlaying);
    // Rehberden gelen oynatıcının sesi zaten çözülemiyorsa hemen mpv'ye geç.
    if (eng.audioProblem.isNotEmpty) {
      Future.microtask(() => _onAudioFail(eng.audioProblem));
    }
    _flashName();
    _infoTimer = Timer.periodic(const Duration(seconds: 2), (_) => _readInfo());
    _watchdog = Timer.periodic(const Duration(seconds: 2), (_) => _watchdogTick());
    _progTimer = Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress());
    Future.delayed(const Duration(milliseconds: 800), _readInfo);
  }

  void _bindEngine() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _subs.add(eng.audioFailStream.listen(_onAudioFail));
    // Oynatıcı bazen oynatma sürerken de uyarı verir (ör. bozuk bir altyazı/ses
    // karesi). Konum 3 sn içinde ilerliyorsa bunu hata saymayız.
    _subs.add(eng.errorStream.listen((e) {
      if (!mounted) return;
      // Media3 biçimi/çözücüyü hiç desteklemiyorsa 3 sn bekleme: hemen mpv'ye geç.
      if (eng.isMedia3 && eng.lastErrorCode >= 3000) {
        _scheduleRetry();
        return;
      }
      _errCheck?.cancel();
      final before = eng.position;
      _errCheck = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        if (eng.position != before) return;
        setState(() => _err = e);
        _scheduleRetry();
      });
    }));
    _subs.add(eng.positionStream.listen((_) {
      if (_err != null &&
          mounted &&
          eng.playing &&
          !eng.buffering) {
        setState(() => _err = null);
      }
    }));
    _subs.add(eng.playingStream.listen((p) {
      if (p) _retries = 0;
      if (p && _err != null && mounted) setState(() => _err = null);
    }));
    _subs.add(eng.completedStream.listen((c) {
      if (c && _live) _scheduleRetry();
      // Film/bölüm sonuna geldi: kaldığı yer kaydını sil.
      if (c && !_live && _progArmed) {
        _progArmed = false;
        app.clearProgress(_cur.url);
      }
    }));
  }

  // Media3 bu yayının ses biçimini çözemiyor (yayın sessiz kalırdı): yalnızca bu kanal mpv'de açılır.
  void _onAudioFail(String mime) {
    if (!mounted || !eng.isMedia3) return;
    final u = eng.currentUrl;
    if (u == null || _mpvUrls.contains(u) || _inM3Pin(u)) return;
    _mpvUrls.add(u);
    _rememberMpv(u);
    if (mime.startsWith('video:')) {
      // Cihazın donanım çözücüsü bu videoyu açamadı: mpv'de de donanımı deneme, doğrudan yazılım
      // (yalnızca SD/HD; büyük videoda yazılım çözücü cihazı yorar).
      final parts = mime.substring(6).split('|');
      final hh = parts.length > 1 ? (int.tryParse(parts.last) ?? 0) : 0;
      if (hh > 0) _vidH = hh;
      if (_vidH > 0 && _vidH <= 720) {
        _hwMemo[u] = 'no';
        _rememberSoftware(u);
      }
      final v = parts.first;
      _engineNote =
          'Neden: görüntü (${v.isEmpty ? '?' : v}) Media3\'te açılmadı (çözücü desteklemiyor)';
    } else {
      _engineNote =
          'Neden: ses biçimi (${mime.isEmpty ? '?' : mime}) Media3\'te çözülemedi';
    }
    _switchEngine(mpv: true);
  }

  // Motoru değiştirir (mpv <-> Media3) ve geçerli yayını yeniden açar.
  Future<void> _switchEngine({required bool mpv, bool reopen = true}) async {
    if (mpv == !eng.isMedia3) return;
    final pos = eng.position;
    final old = eng;
    _propsKey = '';
    _mpvOverride = mpv;
    _leftShared = true;
    eng = _newEngine();
    _mpvOverride = null;
    _bindEngine();
    if (mounted) setState(() => _err = null);
    if (_owned) {
      await old.dispose();
    } else {
      // Rehberin oynatıcısı: kapatma, yalnızca durdur (çözücü serbest kalsın).
      try {
        await old.stop();
      } catch (_) {}
      _owned = true;
    }
    if (!mounted || !reopen) return;
    await _open(_cur);
    if (!_live && pos > const Duration(seconds: 5)) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) eng.seek(pos);
      });
    }
  }

  @override
  void dispose() {
    EpgService.playerActive = false;
    _lockTimer?.cancel();
    _progTimer?.cancel();
    _saveProgress();
    app.progressChanged();
    _nameTimer?.cancel();
    _hideTimer?.cancel();
    _retryTimer?.cancel();
    _scrubTimer?.cancel();
    _holdTimer?.cancel();
    _errCheck?.cancel();
    _infoTimer?.cancel();
    _watchdog?.cancel();
    _selN.dispose();
    _statsTimer?.cancel();
    if (_ftOn) WidgetsBinding.instance.removeTimingsCallback(_onTimings);
    for (final s in _subs) {
      s.cancel();
    }
    _root.dispose();
    _restartFocus.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Paylaşılan oynatıcıyı rehber kullanmaya devam eder: kapatma.
    // Rehberden gelen oynatıcıyı rehber kapatır.
    if (_owned) eng.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ yardımcılar

  void _flashName() {
    _showName = true;
    _nameTimer?.cancel();
    _nameTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showName = false);
    });
  }

  void _poke() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 7), () {
      if (mounted && !_busy && _ui) {
        setState(() => _ui = false);
        _root.requestFocus();
      }
    });
  }

  void _lock() {
    _hideTimer?.cancel();
    setState(() {
      _locked = true;
      _ui = false;
    });
    _root.requestFocus();
    _flashLockHint();
  }

  void _unlock() {
    _lockTimer?.cancel();
    if (mounted) {
      setState(() {
        _locked = false;
        _lockHint = false;
      });
    }
  }

  // Kilitliyken ekrana dokunulunca kilit açma düğmesi 3 sn görünür.
  void _flashLockHint() {
    _lockTimer?.cancel();
    setState(() => _lockHint = true);
    _lockTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _lockHint = false);
    });
  }

  void _showUi() {
    if (_locked) return;
    setState(() {
      _ui = true;
      _row = 1;
      _sel = 1; // ilk seçili düğme 'Oynat/Durdur'
    });
    _poke();
  }

  void _toggleUi() {
    if (_ui) {
      setState(() => _ui = false);
    } else {
      _showUi();
    }
  }

  Future<void> _modal(Future<void> Function() f) async {
    _busy = true;
    try {
      await f();
    } finally {
      _busy = false;
      if (mounted) {
        _root.requestFocus();
        _poke();
      }
    }
  }

  // Sessiz yenileme: oynatıcı ve görüntü yüzeyi yerinde kalır, yalnızca aynı adres
  // yeniden açılır. Son kare ekranda durur; arayüz, ad etiketi, rozetler değişmez.
  Future<void> _silentReopen() async {
    final u = _cur.url;
    _wdStill = 0;
    _wdGood = 0;
    _wdPos = Duration.zero;
    _wdGrace = _wdGraceTicks;
    try {
      await eng.open(u, _hdr() ?? const <String, String>{}, live: _live);
    } catch (_) {}
  }

  void _watchdogTick() {
    if (!mounted || _wdBusy) return;
    if (!_live) {
      _vodTick(); // ayar penceresi açıkken de film takılmasını izle
      return;
    }
    if (_busy) return;
    // Canlı değilse, kullanıcı durdurduysa veya uygulama arka plandaysa karışma.
    final life = WidgetsBinding.instance.lifecycleState;
    if (!_live ||
        !eng.playing ||
        (life != null && life != AppLifecycleState.resumed)) {
      _wdStill = 0;
      _wdPos = eng.position;
      return;
    }
    if (_retryTimer?.isActive ?? false) return; // hata yolu zaten deniyor
    if (_wdGrace > 0) {
      _wdGrace--;
      _wdPos = eng.position;
      return;
    }
    final p = eng.position;
    if (p != _wdPos) {
      // Yayın akıyor.
      _wdPos = p;
      _wdStill = 0;
      if (++_wdGood >= 5) _wdFails = 0;
      return;
    }
    _wdGood = 0;
    // Art arda denemeler işe yaramıyorsa (sunucu kapalı olabilir) seyrek dene;
    // hiçbir zaman ekrana mesaj çıkarma.
    final limit = _wdFails >= _wdMaxFails ? _wdSlowTicks : _wdStallTicks;
    if (++_wdStill >= limit) {
      _wdRecover();
    }
  }

  void _vodTick() {
    final life = WidgetsBinding.instance.lifecycleState;
    if (!eng.playing ||
        _scrubTo != null ||
        eng.currentUrl != _cur.url ||
        (life != null && life != AppLifecycleState.resumed)) {
      _vodStill = 0;
      _vodPos = eng.position;
      return;
    }
    if (_retryTimer?.isActive ?? false) return; // hata yolu zaten deniyor
    final p = eng.position;
    final moving = !eng.buffering && p != _vodPos;
    _vodPos = p;
    if (moving) {
      _vodStill = 0;
      _vodFails = 0;
      return;
    }
    if (++_vodStill >= (eng.isMedia3 ? _vodStuckTicksM3 : _vodStuckTicks)) {
      _vodStill = 0;
      _vodRecover();
    }
  }

  // Film açılıp "yükleniyor" diye kalıyorsa (sunucu sarmayı/Range isteğini
  // cevaplamıyor, Media3 takılıyor): önce mpv'ye geç, mpv de takılırsa yeniden aç.
  // Kaldığın yer _open → _resumeFlow ile kayıttan geri yüklenir.
  Future<void> _vodRecover() async {
    if (_wdBusy || !mounted) return;
    _wdBusy = true;
    try {
      if (eng.isMedia3) {
        // Yavaş sunucu olabilir: mpv 4K/1080p'de kasıyor, bu yüzden motoru değiştirme;
        // Media3'ü aynı yerden yeniden aç. Gerçek çözücü hataları ayrı yoldan mpv'ye geçer.
        if (_vodFails < 2) {
          _vodFails++;
          await _open(_cur);
        }
      } else if (_hwFor(_cur.url) != 'no' && _vidH > 0 && _vidH <= 720) {
        // mpv de ilerlemiyor: donanım çözücü bu videoda takılıyor olabilir → yazılım çözücü.
        await _forceSoftware('konum 12 sn ilerlemedi');
      } else if (_vodFails < 2) {
        _vodFails++;
        await _open(_cur);
      }
    } finally {
      _wdBusy = false;
    }
  }

  Future<void> _wdRecover() async {
    if (_wdBusy || !mounted) return;
    _wdBusy = true;
    try {
      _wdFails++;
      await _silentReopen();
    } finally {
      _wdBusy = false;
    }
  }

  void _scheduleRetry() {
    // Media3 biçimi/çözücüyü desteklemiyorsa (hata kodu 3000+) mpv'ye geç.
    if (eng.isMedia3 && eng.lastErrorCode >= 3000 && !_inM3Pin(_cur.url)) {
      _retries = 0;
      final m = eng.lastError;
      _engineNote = 'Neden: Media3 hatası ${eng.lastErrorCode} '
          '${m.length > 70 ? m.substring(0, 70) : m}';
      _mpvUrls.add(_cur.url); // yalnızca bu içerik (diğerleri etkilenmez)
      _rememberMpv(_cur.url);
      _switchEngine(mpv: true);
      return;
    }
    if (_retries >= (_live ? 6 : 3)) return;
    _retries++;
    final pos = eng.position;
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: 2 + _retries), () async {
      if (!mounted) return;
      await _open(_cur);
      if (!_live && pos > const Duration(seconds: 5)) {
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) eng.seek(pos);
        });
      }
    });
  }

  Map<String, String>? _hdr() {
    switch (app.s('ua', 'default')) {
      case 'vlc':
        return {'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20'};
      case 'chrome':
        return {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36'
        };
      case 'exo':
        return {'User-Agent': 'ExoPlayerLib/2.18.7'};
      default:
        return null;
    }
  }

  // Son uygulanan ayarların özeti: aynıysa kanal geçişinde tekrar uygulanmaz
  // (her geçişte onlarca ayar çağrısı gecikme yaratıyordu).
  String _propsKey = '';

  // ---- Oynatma bilgisi (hata ayıklama): hangi çözücü, kaç kare/sn, kaç kare atlandı.
  bool _stats = false;
  Timer? _statsTimer;
  String _statsText = '';

  // Arayüz kare süreleri (teşhis): saniyedeki kare sayısı, build / raster süresi.
  bool _ftOn = false;
  int _ftN = 0, _ftBuildUs = 0, _ftRasterUs = 0, _ftMaxUs = 0, _ftJank = 0;
  void _onTimings(List<dynamic> t) {
    for (final x in t) {
      _ftN++;
      _ftBuildUs += (x.buildDuration.inMicroseconds as int);
      _ftRasterUs += (x.rasterDuration.inMicroseconds as int);
      final tot = (x.totalSpan.inMicroseconds as int);
      if (tot > _ftMaxUs) _ftMaxUs = tot;
      if (tot > 20000) _ftJank++; // 20 ms üstü = takılan kare
    }
  }

  Future<void> _toggleStats() async {
    _stats = !_stats;
    _statsTimer?.cancel();
    if (_stats) {
      if (!_ftOn) {
        _ftOn = true;
        WidgetsBinding.instance.addTimingsCallback(_onTimings);
      }
      _statsTimer = Timer.periodic(
          const Duration(seconds: 1), (_) => _readStats());
      _readStats();
    } else if (_ftOn) {
      _ftOn = false;
      WidgetsBinding.instance.removeTimingsCallback(_onTimings);
    }
    if (mounted) setState(() {});
  }

  String _audioLine(Map<String, String> m) {
    final un = m['aunsup'] ?? '';
    if (un.isNotEmpty) return 'ÇÖZÜLEMEDİ ($un)';
    final c = m['acodec'] ?? '';
    final ch = int.tryParse(m['ach'] ?? '') ?? 0;
    final sr = int.tryParse(m['asr'] ?? '') ?? 0;
    if (c.isEmpty && ch == 0) return 'yok';
    final dec = m['adec'] ?? '';
    final base =
        '${c.isEmpty ? '?' : c}${ch > 0 ? ' ${ch}ch' : ''}${sr > 0 ? ' ${(sr / 1000).toStringAsFixed(sr % 1000 == 0 ? 0 : 1)}kHz' : ''}';
    return dec.isEmpty || dec == '-' ? base : '$base [$dec]';
  }

  Future<void> _readStats() async {
    if (!mounted || !_stats) return;
    final m = await eng.stats();
    if (m.isEmpty) return;
    String g(String k) => m[k] ?? '-';
    String f(String v, [int d = 1]) {
      final n = double.tryParse(v);
      return n == null ? v : n.toStringAsFixed(d);
    }

    var head = eng.isMedia3
        ? 'Motor: Media3 (ExoPlayer) • FFmpeg: ${m['ffmpeg'] == 'true' ? 'VAR' : 'yok'}'
        : 'Motor: mpv';
    if (!eng.isMedia3) {
      if (!_owned) {
        head += ' (rehber oynatıcısı)';
      } else if (_engineNote.isNotEmpty) {
        head += '\n$_engineNote';
      } else if (app.s('engine', 'media3') != 'media3') {
        head += ' (ayardan seçili)';
      }
    }
    final t = '$head\n'
        'Çözücü: ${g('decoder')}  (${g('vo')})\n'
        'Kodek: ${g('codec')}\n'
        'Çözünürlük: ${g('w')}x${g('h')}\n'
        'Kare/sn: ${f(g('fps'))} / kaynak ${f(g('srcfps'))}\n'
        'Ses: ${_audioLine(m)}\n'
        'Atlanan: ekran ${g('dropped')}  çözücü ${g('ddropped')}  geciken ${g('delayed')}\n'
        'A/V farkı: ${f(g('avsync'), 2)} sn   Tampon: ${f(g('buffer'))} sn\n'
        '${eng.isMedia3 ? 'Durum: ${g('pstate')} • ilk kare: ${g('ff')}' : 'Durum: konum ${g('tpos')} • boşta ${g('idle')} • önbellek-bekleme ${g('pfc')} • ses: ${g('ao')}'}';
    final n = _ftN;
    final ui = n == 0
        ? 'kare yok'
        : '$n kare/sn • build ${(_ftBuildUs / n / 1000).toStringAsFixed(1)} ms'
            ' • raster ${(_ftRasterUs / n / 1000).toStringAsFixed(1)} ms'
            ' • en uzun ${(_ftMaxUs / 1000).toStringAsFixed(0)} ms'
            ' • takılan $_ftJank';
    _ftN = 0;
    _ftBuildUs = 0;
    _ftRasterUs = 0;
    _ftMaxUs = 0;
    _ftJank = 0;
    if (mounted && _stats) setState(() => _statsText = '$t\nArayüz: $ui');
  }

  Future<void> _applyProps() async {
    final hw = _hwFor(_cur.url);
    final perf = !app.b('perf_off');
    final al = app.s('alang');
    final sl = app.s('slang');
    final lb = app.s('live_buf', 'balanced');
    final key = '$_live|$hw|$perf|$al|$sl|$lb';
    if (key == _propsKey) return;
    final e = eng;
    if (e is! MpvEngine) return; // Media3'te mpv ayarları gerekmez
    dynamic p;
    try {
      p = e.player.platform;
    } catch (_) {
      return;
    }
    final jobs = <Future<void>>[];
    void set(String k, String v) {
      jobs.add(() async {
        try {
          await p.setProperty(k, v);
        } catch (_) {}
      }());
    }

    if (al.isNotEmpty) set('alang', al);
    if (sl.isNotEmpty) set('slang', sl);
    // Otomatik: önce kopyasız donanım çözücü (düşük güçlü TV kutularında 4K için şart),
    // olmazsa kopyalı, o da olmazsa yazılım.
    set('hwdec', hw == 'auto' ? 'mediacodec,mediacodec-copy' : hw);
    set('network-timeout', '20');
    set('stream-lavf-o',
        'reconnect=1,reconnect_streamed=1,reconnect_on_network_error=1,reconnect_delay_max=4');
    set('demuxer-readahead-secs', (!_live && perf) ? '60' : '20');
    if (_live) {
      // Canlı yayında açılış hızı: akışı uzun uzun analiz etme (kanal geçişi hızlanır).
      set('demuxer-lavf-probesize', '500000');
      set('demuxer-lavf-analyzeduration', '0.5');
    } else {
      set('demuxer-lavf-probesize', '5000000');
      set('demuxer-lavf-analyzeduration', '0');
    }
    if (perf) {
      // 4K / 1080p akıcılığı: daha az duraksama, daha hafif GPU işi.
      set('cache', 'yes');
      set('cache-pause-wait',
          _live ? (lb == 'fast' ? '2' : (lb == 'safe' ? '8' : '4')) : '6');
      set('demuxer-max-back-bytes', '${32 * 1024 * 1024}');
      set('correct-downscaling', 'no');
      set('hdr-compute-peak', 'no');
      // Hafif görüntü işleme: zayıf ekran kartlarında (Mali-450 vb.) kare kaçırmayı azaltır.
      set('scale', 'bilinear');
      set('cscale', 'bilinear');
      set('dscale', 'bilinear');
      set('deband', 'no');
      set('interpolation', 'no');
      set('dither-depth', 'no');
      set('video-sync', 'audio');
      // Donanım çözücü devre dışı kalırsa yazılımda yükü azalt.
      set('vd-lavc-threads', '4');
      set('vd-lavc-skiploopfilter', 'nonref');
    }
    await Future.wait(jobs);
    _propsKey = key;
  }

  // mpv'de film: görüntü sesin çok gerisine düşüp sürekli kare atlıyorsa (cihazın donanım
  // çözücüsü bu videoda takılıyor) çözücüyü otomatik değiştirir:
  // Otomatik/Donanım → Donanım (kopyalı) → Yazılım. Seçim bu içerik için hatırlanır.
  int _hwDropPrev = -1;
  int _hwBad = 0;
  int _vidH = 0; // son bilinen video yüksekliği
  bool _hwBusy = false;

  Future<void> _mpvHealth(Map<String, String> m) async {
    if (_hwBusy ||
        !mounted ||
        !eng.playing ||
        eng.buffering ||
        _scrubTo != null ||
        eng.currentUrl != _cur.url) {
      _hwDropPrev = -1;
      _hwBad = 0;
      return;
    }
    final dr = int.tryParse(m['dropped'] ?? '') ?? -1;
    final av = (double.tryParse(m['avsync'] ?? '') ?? 0).abs();
    final delta = (_hwDropPrev >= 0 && dr >= 0) ? dr - _hwDropPrev : 0;
    _hwDropPrev = dr;
    // Sağlıklı oynatmada kare atlanmaz; 2 sn'de 15+ atlama veya 2 sn+ kopukluk bozukluktur.
    if (delta >= 15 || av > 2) {
      _hwBad++;
    } else {
      _hwBad = 0;
    }
    if (_hwBad < 3) return; // ~6 sn sürekli bozuk
    _hwBad = 0;
    _hwDropPrev = -1;
    // Yazılım çözücü yalnızca SD/HD (<=720p) için uygundur; büyük videolarda yük artar.
    if (_hwFor(_cur.url) == 'no' || _vidH <= 0 || _vidH > 720) return;
    await _forceSoftware('görüntü sesten koptu');
  }

  // mpv'de bu içerik için yazılım çözücüye geçer ve kaldığı yerden yeniden açar.
  // (Cihazın donanım çözücüsü bu videoyu kare kare/yavaş veriyorsa tek çare budur;
  // SD/720p için yazılım çözücü rahat çalışır.)
  Future<void> _forceSoftware(String why) async {
    if (!mounted || eng.isMedia3) return;
    _hwBusy = true;
    try {
      final pos = eng.position;
      _hwMemo[_cur.url] = 'no';
      _rememberSoftware(_cur.url);
      _engineNote = 'Neden: $why → çözücü Yazılım';
      await _open(_cur);
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted && pos > const Duration(seconds: 3)) eng.seek(pos);
      });
    } finally {
      Future.delayed(const Duration(seconds: 8), () => _hwBusy = false);
    }
  }

  // Gerçek kare hızı, ses kanalı ve çözünürlük (mpv özelliklerinden).
  Future<void> _readInfo() async {
    if (!mounted) return;
    final m = await eng.stats();
    if (m.isEmpty) return;
    if (!eng.isMedia3 && !_live) _mpvHealth(m);
    var fps = double.tryParse(m['srcfps'] ?? '') ?? 0.0;
    if (fps <= 0) fps = double.tryParse(m['fps'] ?? '') ?? 0.0;
    final h = int.tryParse(m['h'] ?? '') ?? 0;
    if (h > 0) _vidH = h;
    // Media3 bu canlı yayında sürekli kare düşürüyorsa (görüntü bozulur): yalnızca bu kanalı mpv'de aç.
    // 1080p ve altında mpv sorunsuz çalışır; 4K için bu yola girilmez.
    if (eng.isMedia3 && _live && h > 0 && h <= 1080) {
      final dr = int.tryParse(m['dropped'] ?? '') ?? 0;
      if (_lastDropped >= 0) {
        _dropStreak = (dr - _lastDropped) >= 10 ? _dropStreak + 1 : 0;
      }
      _lastDropped = dr;
      if (_dropStreak >= 4) {
        _dropStreak = 0;
        _lastDropped = -1;
        final u = eng.currentUrl;
        if (u != null && !_mpvUrls.contains(u) && !_inM3Pin(u)) {
          _mpvUrls.add(u);
          _rememberMpv(u);
          _engineNote = 'Neden: Media3 bu yayında çok kare düşürdü';
          _switchEngine(mpv: true);
        }
        return;
      }
    } else {
      _lastDropped = -1;
      _dropStreak = 0;
    }
    final ch = int.tryParse(m['ach'] ?? '') ?? 0;
    var f = '';
    if (fps > 0) {
      final r = (fps * 100).round() / 100;
      f = (r - r.roundToDouble()).abs() < 0.01
          ? r.round().toString()
          : r.toStringAsFixed(2);
    }
    var a = '';
    if (ch > 0) {
      a = ch == 6 ? '5.1' : (ch == 8 ? '7.1' : (ch == 7 ? '6.1' : '$ch.0'));
    }
    final q = h >= 2160
        ? '4K'
        : (h >= 1080 ? 'FHD' : (h >= 720 ? 'HD' : (h > 0 ? 'SD' : '')));
    final ac = (m['acodec'] ?? '').toLowerCase();
    if (!mounted) return;
    if (f != _fps || a != _aud || q != _qual || ac != _acodec) {
      setState(() {
        _fps = f;
        _aud = a;
        _qual = q;
        _acodec = ac;
      });
    }
  }

  // Konumu kaydeder (yalnızca film/dizi; yeni içerik yüklenene kadar bekler).
  void _saveProgress() {
    if (_live || !_progArmed) return;
    try {
      final d = eng.duration;
      if (d <= Duration.zero || eng.currentUrl != _cur.url) return;
      app.saveProgress(_cur, eng.position, d);
    } catch (_) {}
  }

  // Kayıtlı konum varsa süre okunur okunmaz oraya sarar ve kısa bir bilgi gösterir.
  Future<void> _resumeFlow(Channel c) async {
    final saved = app.resumeOf(c.url);
    for (int i = 0; i < 80; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
      if (!mounted || _cur != c) return;
      final d = eng.duration;
      if (d > Duration.zero &&
          eng.currentUrl == c.url &&
          (d != _staleDur || i >= 40)) {
        break;
      }
    }
    if (!mounted || _cur != c) return;
    final dur = eng.duration;
    if (dur <= Duration.zero) return;
    if (saved != null && saved < dur - const Duration(seconds: 30)) {
      try {
        await eng.seek(saved);
      } catch (_) {}
      if (!mounted || _cur != c) return;
      setState(() => _resumeFrom = saved);
      // Kumanda: odak doğrudan "Baştan başlat" düğmesinde başlar (Tamam = baştan başlat,
      // başka herhangi bir tuş yazıyı kapatır ve normal çalışır).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _resumeFrom != null && !_ui && !_locked) {
          _restartFocus.requestFocus();
        }
      });
      Timer(const Duration(seconds: 10), () {
        if (mounted && _resumeFrom != null) {
          _root.requestFocus();
          setState(() => _resumeFrom = null);
        }
      });
    }
    _progArmed = true;
  }

  Future<void> _open(Channel c, {bool reopen = true}) async {
    _progArmed = false;
    _staleDur = eng.duration;
    _resumeFrom = null;
    _fps = '';
    _aud = '';
    _qual = '';
    _acodec = '';
    _scrubTimer?.cancel();
    _holdTimer?.cancel();
    _scrubTo = null;
    _epgNow = null;
    _lastDropped = -1;
    _dropStreak = 0;
    _vodStill = 0;
    _vodPos = Duration.zero;
    _wdStill = 0;
    _wdGood = 0;
    _wdPos = Duration.zero;
    _wdGrace = _wdGraceTicks;
    // Sesi Media3'ün çözemediği kanallar mpv'de, diğerleri Media3'te açılır.
    if (reopen) {
      final wantMpv = _wantMpvFor(c.url);
      if (wantMpv == eng.isMedia3) await _switchEngine(mpv: wantMpv, reopen: false);
      if (!mounted) return;
    }
    // İçerik mpv'de açılıyorsa (hangi sebeple olursa olsun) bir sonraki açılışta da mpv'de açılsın.
    // Tüm uygulamanın motoru mpv seçiliyse bu içerik başına hafıza gerekmez.
    if (reopen &&
        !eng.isMedia3 &&
        defaultTargetPlatform == TargetPlatform.android &&
        app.s('engine', 'media3') == 'media3' &&
        !_inM3Pin(c.url) &&
        !_inMpvMemo(c.url)) {
      _rememberMpv(c.url);
    }
    await _applyProps();
    if (!mounted) return;
    if (reopen) {
      final f = eng.open(c.url, _hdr() ?? const <String, String>{}, live: _live);
      if (eng.isMedia3) {
        try {
          await f;
        } catch (_) {
          // Media3 başlatılamadı: mpv'ye düş.
          _engineNote = 'Neden: Media3 başlatılamadı';
          _mpvUrls.add(c.url); // yalnızca bu içerik (diğerleri etkilenmez)
          _rememberMpv(c.url);
          if (mounted) await _switchEngine(mpv: true);
          return;
        }
      }
    }
    // addRecent tüm uygulamayı (arkadaki ekranlar dahil) yeniden çizdirir: açılış anında
    // saniyelik takılma yapıyordu. Oynatma oturduktan sonra yap.
    Future.delayed(const Duration(seconds: 6), () => app.addRecent(c.url));
    if (!_live && reopen) _resumeFlow(c);
    if (!_live) _ensureVodMeta(c);
    if (_live) EpgService.forChannel(c).then((l) {
      if (!mounted || _cur != c) return;
      final now = DateTime.now();
      String? t;
      for (final p in l) {
        if (!p.start.isAfter(now) && p.stop.isAfter(now)) t = p.title;
      }
      if (t != null) setState(() => _epgNow = t);
    }).catchError((_) {});
  }

  void _step(int d) {
    _saveProgress();
    final n = widget.channels.length;
    setState(() {
      _index = (_index + d + n) % n;
      _err = null;
      _flashName();
    });
    _retries = 0;
    _wdFails = 0;
    _open(_cur);
    if (_ui) _poke();
  }

  // YouTube tarzı hızlanan ileri/geri sarma: ilk basış 10 sn, art arda
  // basışlarda adım büyür. Çubuk anında hareket eder, gerçek sarma tuşlara
  // ara verilince (~0,6 sn) tek seferde yapılır; böylece akış kasmaz.
  int _scrubStep(int n) {
    final t = n <= 1
        ? 10
        : n == 2
            ? 30
            : n == 3
                ? 60
                : n == 4
                    ? 120
                    : n == 5
                        ? 180
                        : n <= 8
                            ? 300
                            : 600;
    final d = eng.duration.inSeconds;
    final cap = d > 0 ? math.max(10, d ~/ 12) : 600;
    return math.min(t, cap);
  }

  void _scrub(int dir, bool repeat) {
    final now = DateTime.now();
    if (repeat && now.difference(_lastApplied) < const Duration(milliseconds: 180)) {
      return;
    }
    _scrubStreak = now.difference(_lastPress) < const Duration(milliseconds: 900)
        ? _scrubStreak + 1
        : 1;
    _lastPress = now;
    _lastApplied = now;
    final dur = eng.duration;
    final base = _scrubTo ?? eng.position;
    var t = base + Duration(seconds: dir * _scrubStep(_scrubStreak));
    if (t < Duration.zero) t = Duration.zero;
    if (dur > Duration.zero && t > dur) t = dur;
    _holdTimer?.cancel();
    setState(() => _scrubTo = t);
    _scrubTimer?.cancel();
    _scrubTimer = Timer(const Duration(milliseconds: 600), _commitScrub);
    _poke();
  }

  // Film/dizi: sabit adımla (5 sn) geri/ileri sar.
  void _seekBy(int sec) {
    final dur = eng.duration;
    var t = (_scrubTo ?? eng.position) + Duration(seconds: sec);
    if (t < Duration.zero) t = Duration.zero;
    if (dur > Duration.zero && t > dur) t = dur;
    _holdTimer?.cancel();
    setState(() => _scrubTo = t);
    _scrubTimer?.cancel();
    _scrubTimer = Timer(const Duration(milliseconds: 400), _commitScrub);
    _poke();
  }

  void _commitScrub() {
    _scrubTimer?.cancel();
    final t = _scrubTo;
    if (t == null) return;
    eng.seek(t);
    // Sarma tamamlanana kadar çubuk hedefte kalsın, geri sıçramasın.
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _scrubTo = null);
    });
  }

  // ---------------------------------------------------------------- kumanda

  List<_Act> _acts() {
    final ch = _cur;
    final fav = app.isFav(ch.url);
    final playing = eng.playing;
    return [
      if (_live)
        _Act(Icons.skip_previous, 'Önceki', () => _step(-1))
      else
        _Act(Icons.replay_5_rounded, '5 sn geri', () => _seekBy(-5)),
      _Act(playing ? Icons.pause : Icons.play_arrow, playing ? 'Durdur' : 'Oynat',
          () {
        eng.playOrPause();
        _poke();
      }),
      if (_live)
        _Act(Icons.skip_next, 'Sonraki', () => _step(1))
      else
        _Act(Icons.forward_5_rounded, '5 sn ileri', () => _seekBy(5)),
      if (!_live) _Act(Icons.subtitles, 'Altyazı', () => _modal(_subInner)),
      if (!_live) _Act(Icons.audiotrack, 'Ses', () => _modal(_audioInner)),
      if (_live)
        _Act(Icons.event_note, 'EPG', () => _modal(() => showEpgSheet(context, ch))),
      _Act(Icons.aspect_ratio, 'Ekran', () => _modal(_aspectInner)),
      if (_live)
        _Act(fav ? Icons.favorite : Icons.favorite_border, 'Favori', () {
        app.toggleFav(ch.url);
        _poke();
        setState(() {});
      }, color: fav ? Colors.redAccent : null),
      _Act(Icons.settings, 'Ayarlar', _settings),
    ];
  }

  // "Baştan başlat": filmi başa sarar, bilgi çubuğunu kapatır.
  void _restartFromStart() {
    eng.seek(Duration.zero);
    if (mounted) setState(() => _resumeFrom = null);
    _root.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final down = e is KeyDownEvent;
    // Kumanda odağı "Baştan başlat" düğmesindeyse: Tamam = başlat; başka tuş = yazıyı kapat
    // ve o tuş normal çalışsın (ok tuşlarıyla sarma, aşağı/yukarı ile menü vb.).
    if (_restartFocus.hasFocus) {
      final isOk = k == LogicalKeyboardKey.select ||
          k == LogicalKeyboardKey.enter ||
          k == LogicalKeyboardKey.numpadEnter ||
          k == LogicalKeyboardKey.space;
      if (isOk && !_ui) {
        if (down) _restartFromStart();
        return KeyEventResult.handled;
      }
      if (!down) return KeyEventResult.handled;
      if (mounted) setState(() => _resumeFrom = null);
      _root.requestFocus();
      // aşağıda normal tuş işleme sürer
    }
    if (_locked) {
      // Ses tuşları sistemde kalsın; diğer tuşlar yalnızca kilit düğmesini gösterir.
      if (k == LogicalKeyboardKey.audioVolumeUp ||
          k == LogicalKeyboardKey.audioVolumeDown ||
          k == LogicalKeyboardKey.audioVolumeMute) {
        return KeyEventResult.ignored;
      }
      if (down) {
        if (_lockHint &&
            (k == LogicalKeyboardKey.select ||
                k == LogicalKeyboardKey.enter ||
                k == LogicalKeyboardKey.space)) {
          _unlock();
        } else {
          _flashLockHint();
        }
      }
      return KeyEventResult.handled;
    }
    if (!_live &&
        (k == LogicalKeyboardKey.mediaFastForward ||
            k == LogicalKeyboardKey.mediaRewind)) {
      if (!_ui) {
        setState(() {
          _ui = true;
          _row = 0;
        });
      }
      _scrub(k == LogicalKeyboardKey.mediaRewind ? -1 : 1, e is KeyRepeatEvent);
      return KeyEventResult.handled;
    }
    if (_ui) {
      _poke();
      final acts = _acts();
      if (k == LogicalKeyboardKey.arrowLeft) {
        if (_row == 0) {
          if (!_live) _scrub(-1, e is KeyRepeatEvent);
        } else {
          _sel = math.max(0, _sel - 1);
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowRight) {
        if (_row == 0) {
          if (!_live) _scrub(1, e is KeyRepeatEvent);
        } else {
          _sel = math.min(acts.length - 1, _sel + 1);
        }
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowUp) {
        if (!_live && _row == 1) setState(() => _row = 0);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowDown) {
        if (_row == 0) setState(() => _row = 1);
        return KeyEventResult.handled;
      }
      if (down &&
          (k == LogicalKeyboardKey.select ||
              k == LogicalKeyboardKey.enter ||
              k == LogicalKeyboardKey.space)) {
        if (_row == 0) {
          eng.playOrPause();
        } else {
          acts[math.min(_sel, acts.length - 1)].onTap();
        }
        return KeyEventResult.handled;
      }
      if (down && k == LogicalKeyboardKey.mediaPlayPause) {
        eng.playOrPause();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (down &&
        (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.channelDown)) {
      if (_live) {
        _step(-1);
      } else {
        _showUi();
      }
      return KeyEventResult.handled;
    }
    if (down && _resumeFrom != null && k == LogicalKeyboardKey.arrowDown) {
      _restartFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (down &&
        (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.channelUp)) {
      if (_live) {
        _step(1);
      } else {
        _showUi();
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight) {
      if (_live) {
        if (down) _showUi();
      } else {
        if (!_ui) {
          setState(() {
            _ui = true;
            _row = 0;
          });
        }
        _scrub(k == LogicalKeyboardKey.arrowLeft ? -1 : 1, e is KeyRepeatEvent);
      }
      return KeyEventResult.handled;
    }
    if (down && k == LogicalKeyboardKey.mediaPlayPause) {
      eng.playOrPause();
      return KeyEventResult.handled;
    }
    if (down &&
        (k == LogicalKeyboardKey.select ||
            k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.space)) {
      _showUi();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ----------------------------------------------------------------- menüler

  String _label(String id, String? title, String? lang, String prefix) {
    if (id == 'auto') return 'Otomatik';
    if (id == 'no') return 'Kapalı';
    final parts = <String>[];
    if (title != null && title.isNotEmpty) parts.add(title);
    if (lang != null && lang.isNotEmpty) parts.add(lang);
    return parts.isEmpty ? '$prefix $id' : parts.join(' • ');
  }

  Future<void> _subInner() async {
    final tracks = eng.subtitleTracks;
    final cur = eng.subSel;
    final t = await showDialog<ETrack>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Altyazı'),
        children: [
          for (final x in tracks)
            ListTile(
              title: Text(_label(x.id, x.title, x.language, 'Altyazı')),
              trailing: x.id == cur?.id
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, x),
            ),
          if (tracks.length <= (eng.isMedia3 ? 1 : 2))
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text('Bu yayında altyazı parçası bulunamadı.',
                  style: TextStyle(color: Colors.white54)),
            ),
        ],
      ),
    );
    if (t != null) await eng.setSubtitle(t);
  }

  Future<void> _audioInner() async {
    final tracks = eng.audioTracks;
    final cur = eng.audioSel;
    final t = await showDialog<ETrack>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Ses / dublaj'),
        children: [
          for (final x in tracks)
            ListTile(
              title: Text(_label(x.id, x.title, x.language, 'Ses')),
              trailing: x.id == cur?.id
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, x),
            ),
          if (tracks.length <= (eng.isMedia3 ? 1 : 2))
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text('Bu yayında farklı bir ses parçası bulunamadı.',
                  style: TextStyle(color: Colors.white54)),
            ),
        ],
      ),
    );
    if (t != null) await eng.setAudio(t);
  }

  Future<void> _setAspect(String mode, bool all) async {
    final v = '$mode@${DateTime.now().millisecondsSinceEpoch}';
    if (all) {
      await app.setS('asp_all', v);
    } else {
      await app.setS('asp_${stableHash(_cur.url)}', v);
    }
    if (mounted) setState(() {});
  }

  Future<void> _aspectInner() async {
    bool all = app.b('asp_apply_all');
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => _GlassDialog(
          title: const Text('Ekran modu'),
          children: [
            SwitchListTile(
              title: const Text('Tüm kanallara uygula'),
              value: all,
              onChanged: (v) async {
                setSt(() => all = v);
                app.setB('asp_apply_all', v);
                // Anahtar açılınca o an seçili modu tüm kanallara hemen uygula.
                if (v) await _setAspect(aspectOf(_cur), true);
              },
            ),
            for (final e in kAspectOpts.entries)
              ListTile(
                title: Text(e.value),
                trailing: aspectOf(_cur) == e.key
                    ? Icon(Icons.check, color: kAccent)
                    : null,
                onTap: () async {
                  await _setAspect(e.key, all);
                  // Menü açık kalsın; sadece işareti güncelle.
                  if (ctx.mounted) setSt(() {});
                },
              ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Kapat'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _speedInner() async {
    const rates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final cur = eng.rate;
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Oynatma hızı'),
        children: [
          for (final r in rates)
            ListTile(
              title: Text('${r}x'),
              trailing: (r - cur).abs() < 0.01
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, r),
            ),
        ],
      ),
    );
    if (v != null) await eng.setRate(v);
  }

  String _liveBufName() {
    switch (app.s('live_buf', 'balanced')) {
      case 'fast':
        return 'Hızlı (az bekleme)';
      case 'safe':
        return 'Güvenli (takılmaya karşı)';
      default:
        return 'Dengeli';
    }
  }

  Future<void> _liveBufInner() async {
    const o = {
      'fast': 'Hızlı – kanal hemen açılır, takılma olabilir',
      'balanced': 'Dengeli – önerilen',
      'safe': 'Güvenli – kanal geç açılır ama takılma azalır',
    };
    final cur = app.s('live_buf', 'balanced');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Canlı yayın tamponu'),
        children: [
          for (final e in o.entries)
            ListTile(
              title: Text(e.value),
              trailing: e.key == cur
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ],
      ),
    );
    if (v != null && v != cur) {
      await app.setS('live_buf', v);
      _propsKey = '';
      await _open(_cur);
    }
  }

  // Oynatıcı motoru: yalnızca bu film/yayın için seçilir ve uygulama kapansa da hatırlanır.
  Future<void> _engineInner() async {
    const o = {
      'media3': 'Media3 (ExoPlayer) – önerilen, 4K için hızlı',
      'mpv': 'mpv – yedek (Media3 bozuk görüntü verirse)',
    };
    final cur = eng.isMedia3 ? 'media3' : 'mpv';
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Oynatıcı motoru (bu içerik için)'),
        children: [
          for (final e in o.entries)
            ListTile(
              title: Text(e.value),
              trailing: e.key == cur
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ],
      ),
    );
    if (v != null && v != cur) {
      final u = _cur.url;
      if (v == 'mpv') {
        _mpvUrls.add(u);
        _pinMpv(u);
      } else {
        _mpvUrls.remove(u);
        _pinMedia3(u);
      }
      _engineNote = '';
      await _switchEngine(mpv: v == 'mpv');
    }
  }

  Future<void> _hwInner() async {
    const o = {
      'auto': 'Otomatik (varsayılan)',
      'mediacodec': 'Donanım (hızlı)',
      'mediacodec-copy': 'Donanım (kopyalı) – bozuk görüntüde dene',
      'no': 'Yazılım (yavaş)',
    };
    final cur = app.s('hwdec', 'auto');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Video çözücü'),
        children: [
          for (final e in o.entries)
            ListTile(
              title: Text(e.value),
              trailing: e.key == cur
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ],
      ),
    );
    if (v != null && v != cur) {
      _hwMemo.remove(_cur.url);
      _forgetSoftware(_cur.url);
      await app.setS('hwdec', v);
      final pos = eng.position;
      await _open(_cur);
      if (!_live) {
        Future.delayed(const Duration(milliseconds: 900), () {
          if (mounted) eng.seek(pos);
        });
      }
    }
  }

  Future<void> _externalInner() async {
    final ext = app.s('ext_player', 'internal');
    await launchExternal(_cur.url, ext == 'internal' ? 'chooser' : ext);
  }

  Future<void> _settings() => _modal(() async {
        final items = <_PItem>[
          _PItem(Icons.aspect_ratio, 'Ekran modu', kAspectOpts[aspectOf(_cur)],
              _aspectInner),
          // Film/dizide Altyazı ve Ses zaten alt çubukta var; canlıda burada kalır.
          if (_live) ...[
            _PItem(Icons.subtitles, 'Altyazı seç', null, _subInner),
            _PItem(Icons.audiotrack, 'Ses / dublaj seç', null, _audioInner),
          ],
          if (!_live)
            _PItem(Icons.speed, 'Oynatma hızı', '${eng.rate}x',
                _speedInner),
          _PItem(Icons.developer_board, 'Oynatıcı motoru',
              eng.isMedia3 ? 'Media3 (ExoPlayer)' : 'mpv', _engineInner),
          if (_live)
            _PItem(Icons.hourglass_bottom, 'Canlı yayın tamponu', _liveBufName(),
                _liveBufInner),
          if (!eng.isMedia3)
            _PItem(Icons.memory, 'Video çözücü', 'Görüntü bozuksa dene', _hwInner),
          _PItem(Icons.speed, 'Oynatma bilgisi', _stats ? 'Açık' : 'Kapalı',
              _toggleStats),
          _PItem(
              Icons.text_fields,
              'Altyazı boyutu',
              kSubSizeOpts[app.s('sub_size', 'medium')],
              () => chooseOption(context, 'Altyazı boyutu', 'sub_size',
                  kSubSizeOpts, 'medium', glass: true)),
          _PItem(
              Icons.palette,
              'Altyazı rengi',
              kSubColorOpts[app.s('sub_color', 'white')],
              () => chooseOption(context, 'Altyazı rengi', 'sub_color',
                  kSubColorOpts, 'white', glass: true)),
          if (!_live)
            _PItem(Icons.lock_outline, 'Ekranı kilitle', null, () async => _lock()),
          _PItem(Icons.open_in_new, 'Harici oynatıcıda aç', null, _externalInner),
          if (_live)
            _PItem(Icons.link, 'EPG kaynağı (XMLTV)', null,
                () => epgSourceDialog(context)),
        ];
        final a = await showDialog<Future<void> Function()>(
          context: context,
          builder: (ctx) => _GlassDialog(
            title: const Text('Oynatıcı ayarları'),
            children: [
              for (final it in items)
                ListTile(
                  leading: Icon(it.icon),
                  title: Text(it.title),
                  subtitle: it.sub == null ? null : Text(it.sub!),
                  onTap: () => Navigator.pop(ctx, it.action),
                ),
            ],
          ),
        );
        if (a != null) await a();
      });

  // ------------------------------------------------------------------ arayüz

  Widget _video(Channel ch) {
    BoxFit fit = BoxFit.contain;
    double? ratio;
    double scale = 1;
    switch (aspectOf(ch)) {
      case 'fill':
        fit = BoxFit.fill;
        break;
      case 'w43':
        ratio = 4 / 3;
        break;
      case 'w169':
        ratio = 16 / 9;
        break;
      case 'w235':
        ratio = 2.35;
        break;
      case 'shrink':
        scale = 0.82;
        break;
      case 'zoom':
        fit = BoxFit.cover;
        break;
    }
    Widget v = eng.buildVideo(fit: fit, ratio: ratio, live: _live);
    if (scale != 1) {
      v = FractionallySizedBox(widthFactor: scale, heightFactor: scale, child: v);
    }
    return v;
  }

  // ---------------------------------------------------------------------------
  // Film / dizi oynatıcı arayüzü: üstte poster + ad + rozetler, altta cam panel.
  // ---------------------------------------------------------------------------
  static const Color _vodBlue = Color(0xFF3B9BFF);

  String _vodTitle(Channel ch) =>
      ch.kind == Kind.series && ch.group.isNotEmpty ? ch.group : ch.name;

  // Film başka bir yerden (arama, ana sayfa, geçmiş) açıldıysa tür / yıl bilgisi yoktur:
  // önce Cinemeta + TMDB + panel birleşik bilgisinden (detay sayfasıyla aynı kaynak),
  // olmazsa yalnızca panelin film bilgisinden çekilir.
  final Set<String> _metaTried = {};

  String _gTr(String g) {
    final t = g.trim();
    return _genreTr[t.toLowerCase()] ?? t; // Horror -> Korku, Sci-Fi -> Bilim Kurgu
  }

  String _genreTxt(String raw) => raw
      .split(RegExp(r'\s*[•,/|;]\s*'))
      .map(_gTr)
      .where((e) => e.isNotEmpty)
      .take(2)
      .join(' • ');

  Future<void> _ensureVodMeta(Channel c) async {
    final key = c.kind == Kind.series ? 'series:${c.group}' : c.url;
    final have = _playMeta[key];
    if (have != null && have.genre.isNotEmpty) return;
    if (!_metaTried.add(key)) return;
    var genre = '';
    var year = have?.year ?? '';
    try {
      final m = await cmFull(c);
      if (m != null) {
        genre = _genreTxt(m.genres.join(','));
        if (year.isEmpty) year = m.year;
      }
    } catch (_) {}
    if (genre.isEmpty) {
      try {
        final info = await _panelInfo(c, high: true);
        genre = _genreTxt(_ms(info, ['genre']));
        if (year.isEmpty) {
          final raw =
              _ms(info, ['releasedate', 'releaseDate', 'release_date', 'year']);
          year = RegExp(r'(19|20)\d{2}').firstMatch(raw)?.group(0) ?? '';
        }
      } catch (_) {}
    }
    _playMeta[key] =
        PlayMeta(poster: have?.poster ?? c.logo, year: year, genre: genre);
    if (mounted && _cur == c) setState(() {});
  }

  // Dizide "Bölüm 1 • 2024", filmde "2024".
  String _vodSub(Channel ch) {
    if (_live) return _epgNow == null ? '' : 'Şimdi: $_epgNow';
    final parts = <String>[];
    if (ch.kind == Kind.series) {
      final m = RegExp(r'^S(\d+)\s*B(\d+)').firstMatch(ch.name);
      if (m != null) {
        final sn = int.parse(m.group(1)!);
        final en = int.parse(m.group(2)!);
        if (isEn) {
          parts.add(sn > 1 ? 'Season $sn Episode $en' : 'Episode $en');
        } else {
          parts.add(sn > 1 ? 'Sezon $sn Bölüm $en' : 'Bölüm $en');
        }
      }
    }
    final y = _playMetaOf(ch)?.year ?? '';
    if (y.isNotEmpty) parts.add(y);
    return parts.join(' • ');
  }

  // ---- Cam efekti (glassmorphism): bulanık arka plan + yarı saydam koyu dolgu + ince kenar.
  bool get _blurOn => !app.b('no_glass_blur');

  Widget _glass({
    required double r,
    required Widget child,
    Color tint = const Color(0x66101828),
    Color? tintEnd, // verilirse dolgu yukarıdan aşağı tint -> tintEnd
    Color border = const Color(0x40FFFFFF),
    double bw = 1.2,
    List<BoxShadow>? shadow,
    double sigma = 1.2,
    bool blur = false, // yalnızca alt panelde: her BackdropFilter GPU'yu yorar
    EdgeInsetsGeometry? padding,
    bool circle = false,
  }) {
    final useBlur = blur && _blurOn;
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(r),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint, tintEnd ?? tint],
        ),
        border: Border.all(color: border, width: bw),
      ),
      child: child,
    );
    final blurred = useBlur
        ? BackdropFilter(
            filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: inner)
        : inner;
    if (!useBlur) return inner; // bulanıklık yok: kırpma / ek katman da yok (hafif)
    return circle
        ? ClipOval(child: blurred)
        : ClipRRect(borderRadius: BorderRadius.circular(r), child: blurred);
  }

  // Kumanda odağı: beyaz halka + mavi parıltı + hafif büyüme (cam görünüm bozulmaz).
  List<BoxShadow> _vodGlow(bool sel, double u, {double a = 0.6}) =>
      const []; // neon/gölge yok (kasma yapıyordu)

  // Sağ üstteki bilgi kutuları: şeffaf, parlak "balon" (açık cam, ince parlak kenar).
  Widget _vodPill(String t, double u) => Padding(
        padding: EdgeInsets.only(left: 12 * u),
        child: _glass(
          r: 24 * u,
          tint: const Color(0x4D2A303C),
          tintEnd: const Color(0x331A1F2A),
          border: const Color(0x2EFFFFFF),
          bw: 1.1,
          padding: EdgeInsets.symmetric(horizontal: 20 * u, vertical: 10 * u),
          child: Text(t,
              style: TextStyle(
                  fontSize: 19 * u,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ),
      );

  // Alt paneldeki yuvarlak cam düğme (oynat / önceki / sonraki).
  Widget _vodGlassBtn(IconData icon, bool sel, VoidCallback onTap, double u,
          {required double size, required double iconSize}) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: sel ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: _glass(
            r: 0,
            circle: true,
            tint: sel ? const Color(0x59FFFFFF) : const Color(0x2EFFFFFF),
            tintEnd: sel ? const Color(0x33FFFFFF) : const Color(0x0FFFFFFF),
            border: sel ? Colors.white : const Color(0x8CFFFFFF),
            bw: sel ? 2.6 : 1.5,
            child: SizedBox(
              width: size * u,
              height: size * u,
              child: Icon(icon, size: iconSize * u, color: Colors.white),
            ),
          ),
        ),
      );

  Widget _vodSkip(IconData icon, bool sel, VoidCallback onTap, double u) =>
      _vodGlassBtn(icon, sel, onTap, u, size: 62, iconSize: 32);

  Widget _vodPlay(bool sel, VoidCallback onTap, double u) => _vodGlassBtn(
      eng.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      sel,
      onTap,
      u,
      size: 80,
      iconSize: 46);

  // Altyazı / Ses / Ekran / Ayarlar: dairesiz, yalnızca simge + yazı. Odakta cam halka belirir.
  Widget _vodCtl(
      IconData icon, String label, bool sel, VoidCallback onTap, double u,
      {Color? color}) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 64 * u,
              height: 64 * u,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sel ? const Color(0x40FFFFFF) : Colors.transparent,
                border: Border.all(
                    color: sel ? Colors.white : Colors.transparent,
                    width: 2.4),
              ),
              child: Icon(icon, size: 34 * u, color: color ?? Colors.white),
            ),
            SizedBox(height: 6 * u),
            Text(label,
                style: TextStyle(
                    fontSize: 15 * u,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _seekBarVod(double u) {
    return StreamBuilder<Duration>(
      stream: eng.durationStream,
      initialData: eng.duration,
      builder: (context, ds) {
        final dur = ds.data ?? Duration.zero;
        return StreamBuilder<Duration>(
          stream: eng.positionStream,
          initialData: eng.position,
          builder: (context, ps) {
            final pos = ps.data ?? Duration.zero;
            final mx =
                dur.inMilliseconds > 0 ? dur.inMilliseconds.toDouble() : 1.0;
            final shown = _scrubTo ?? pos;
            final v = shown.inMilliseconds.toDouble().clamp(0.0, mx).toDouble();
            final tx = TextStyle(
                color: Colors.white,
                fontSize: 19 * u,
                fontWeight: FontWeight.w500);
            return Container(
              padding: EdgeInsets.symmetric(horizontal: 12 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16 * u),
                border: Border.all(
                    color: _row == 0 ? Colors.white : Colors.transparent,
                    width: 2),
              ),
              child: Row(
                children: [
                  Text(_fmtPlayerDur(shown), style: tx),
                  Expanded(
                    child: ExcludeFocus(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 4 * u,
                          activeTrackColor: const Color(0xFF4DA8FF),
                          inactiveTrackColor: const Color(0x33FFFFFF),
                          thumbColor: Colors.white,
                          overlayShape: SliderComponentShape.noOverlay,
                          thumbShape: RoundSliderThumbShape(
                              enabledThumbRadius: 10 * u,
                              elevation: 0,
                              pressedElevation: 0),
                        ),
                        child: Slider(
                          value: v,
                          max: mx,
                          onChanged: dur.inMilliseconds > 0
                              ? (x) {
                                  _poke();
                                  _holdTimer?.cancel();
                                  setState(() => _scrubTo =
                                      Duration(milliseconds: x.round()));
                                }
                              : null,
                          onChangeEnd: dur.inMilliseconds > 0
                              ? (_) => _commitScrub()
                              : null,
                        ),
                      ),
                    ),
                  ),
                  Text(_fmtPlayerDur(dur), style: tx),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _overlayVod(Channel ch) {
    final u =
        (MediaQuery.of(context).size.width / 1344).clamp(0.6, 1.8).toDouble();
    final meta = _playMetaOf(ch);
    final poster = meta?.poster ?? ch.logo;
    var genre = '';
    if (_live) {
      genre = ch.group;
    } else {
      // Filmde: kategori adı + yanında tür (ör. "TR ☀ Film | 4K  •  Korku • Bilim Kurgu").
      final cat = ch.kind == Kind.movie ? ch.group.trim() : '';
      final gs = _genreTxt(meta?.genre ?? '');
      genre = [if (cat.isNotEmpty) cat, if (gs.isNotEmpty) gs].join('  •  ');
      if (genre.isEmpty) genre = ch.kind == Kind.series ? 'Dizi' : 'Film';
    }
    final title = _vodTitle(ch);
    final sub = _vodSub(ch);

    var quality = _qual;
    if (quality.isEmpty) {
      final nu = '${ch.name} ${ch.group}'.toUpperCase();
      quality = nu.contains('4K') || nu.contains('UHD')
          ? '4K'
          : (nu.contains('FHD') || nu.contains('1080')
              ? 'FHD'
              : (nu.contains('HD') || nu.contains('720') ? 'HD' : ''));
    }
    final audio = _aud.isEmpty
        ? ''
        : (_acodec.isEmpty ? _aud : '$_aud ${_acodec.toUpperCase()}');

    final top = Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x66000000), Color(0x00000000)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                30 * u, 28 * u, (app.b('hide_clock') ? 30 : 110) * u, 40 * u),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_live)
                  Container(
                    width: 96 * u,
                    height: 96 * u,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14 * u),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14 * u),
                      child: Padding(
                        padding: EdgeInsets.all(6 * u),
                        child: FittedBox(
                            fit: BoxFit.contain, child: logoBox(ch.logo, 96)),
                      ),
                    ),
                  )
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10 * u),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10 * u),
                      child: SizedBox(
                        width: 125 * u,
                        height: 187 * u,
                        child: posterImg(poster, cacheWidth: 300),
                      ),
                    ),
                  ),
                SizedBox(width: 22 * u),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 4 * u),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 34 * u,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                shadows: const [Shadow(blurRadius: 6)])),
                        if (sub.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: 4 * u),
                            child: Text(sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 18 * u,
                                    color: Colors.white60,
                                    shadows: const [Shadow(blurRadius: 4)])),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(top: 6 * u),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_live)
                        Container(
                          margin: EdgeInsets.only(left: 12 * u),
                          padding: EdgeInsets.symmetric(
                              horizontal: 18 * u, vertical: 9 * u),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B5C),
                            borderRadius: BorderRadius.circular(30 * u),
                          ),
                          child: Text('CANLI',
                              style: TextStyle(
                                  fontSize: 17 * u,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ),
                      if (quality.isNotEmpty) _vodPill(quality, u),
                      if (_fps.isNotEmpty) _vodPill('$_fps FPS', u),
                      if (audio.isNotEmpty) _vodPill(audio, u),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final leftPill = genre.isEmpty
        ? const SizedBox.shrink()
        : _glass(
            r: 40 * u,
            tint: const Color(0x24FFFFFF),
            border: const Color(0x33FFFFFF),
            padding: EdgeInsets.symmetric(horizontal: 26 * u, vertical: 15 * u),
            child: Text(genre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 21 * u,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          );

    const ctlIcons = <IconData>[
      Icons.message_outlined, // Altyazı
      Icons.volume_up, // Ses
      Icons.aspect_ratio, // Ekran
      Icons.settings, // Ayarlar
    ];

    final bottom = Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: RepaintBoundary(
        child: Container(
          padding: EdgeInsets.only(top: 50 * u),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0xB3000000)],
            ),
          ),
          child: SafeArea(
            top: false,
            child: ValueListenableBuilder<int>(
              valueListenable: _selN,
              builder: (context, _v, _w) => StreamBuilder<bool>(
                stream: eng.playingStream,
                initialData: eng.playing,
                builder: (context, _) {
                  final acts = _acts(); // 0 oynat, 1 altyazı, 2 ses, 3 ekran, 4 ayarlar
                  final sel = math.min(_sel, acts.length - 1);
                  final onBtns = _row == 1;
                  return Padding(
                    padding: EdgeInsets.fromLTRB(30 * u, 0, 30 * u, 34 * u),
                    child: _glass(
                    r: 34 * u,
                    blur: false, // BackdropFilter video üstünde her karede GPU'yu yorar
                    sigma: 1.2,
                    tint: _kGlassTint,
                    tintEnd: _kGlassTintEnd,
                    border: _kGlassBorder,
                    bw: 1.3,
                    child: Stack(
                    children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(
                              painter: _VodPanelGlow(34 * u, _live)),
                        ),
                      ),
                    ),
                    Padding(
                    padding: EdgeInsets.fromLTRB(26 * u, 14 * u, 26 * u, 14 * u),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!_live) ...[
                          RepaintBoundary(child: _seekBarVod(u)),
                          SizedBox(height: 6 * u),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: leftPill,
                              ),
                            ),
                            _vodSkip(
                                _live
                                    ? Icons.skip_previous_rounded
                                    : Icons.replay_5_rounded,
                                onBtns && sel == 0,
                                acts[0].onTap,
                                u),
                            SizedBox(width: 18 * u),
                            _vodPlay(onBtns && sel == 1, acts[1].onTap, u),
                            SizedBox(width: 18 * u),
                            _vodSkip(
                                _live
                                    ? Icons.skip_next_rounded
                                    : Icons.forward_5_rounded,
                                onBtns && sel == 2,
                                acts[2].onTap,
                                u),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int i = 3; i < acts.length; i++) ...[
                                      if (i > 3)
                                        Container(
                                            width: 1,
                                            height: 56 * u,
                                            color: const Color(0x33FFFFFF)),
                                      _vodCtl(
                                          !_live && i - 3 < ctlIcons.length
                                              ? ctlIcons[i - 3]
                                              : acts[i].icon,
                                          acts[i].label,
                                          onBtns && sel == i,
                                          acts[i].onTap,
                                          u,
                                          color: acts[i].color),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    ),
                    ],
                    ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    return [top, bottom];
  }

  List<Widget> _overlay(Channel ch) => _overlayVod(ch);

  @override
  Widget build(BuildContext context) {
    final ch = _cur;
    return PopScope(
      canPop: !_ui && !_locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (_locked) {
            _flashLockHint();
            return;
          }
          setState(() => _ui = false);
          _root.requestFocus();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: _root,
          autofocus: true,
          onKeyEvent: _onKey,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _locked ? _flashLockHint : _toggleUi,
                  child: ListenableBuilder(
                    listenable: app,
                    builder: (context, _) => _video(ch),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: StreamBuilder<bool>(
                      stream: eng.bufferingStream,
                      initialData: eng.buffering,
                      builder: (context, s) => (s.data ?? false)
                          ? const CircularProgressIndicator()
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              if (_stats)
                Positioned(
                  left: 12,
                  top: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xAA000000),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_statsText.isEmpty ? 'Okunuyor…' : _statsText,
                          style: const TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              fontFamily: 'monospace',
                              color: Color(0xFF7CFF9B))),
                    ),
                  ),
                ),
              if (_err != null)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: _ui ? (_live ? 210 : 250) : 40,
                  child: IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _retries >= (_live ? 6 : 3)
                              ? 'Oynatma hatası'
                              : 'Oynatma hatası, yeniden deneniyor…',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                        Text(
                          _err ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!_ui && _showName)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: SafeArea(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                            20, 14, app.b('hide_clock') ? 20 : 84, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 20,
                                    color: Colors.white,
                                    shadows: [Shadow(blurRadius: 4)])),
                            if (_epgNow != null)
                              Text(_epgNow!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.white70,
                                      shadows: [Shadow(blurRadius: 4)])),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_locked && _lockHint)
                Positioned.fill(
                  child: SafeArea(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 28),
                        child: GestureDetector(
                          onTap: _unlock,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  color: Color(0xDD14141A),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.lock_open,
                                    color: Colors.white, size: 30),
                              ),
                              const SizedBox(height: 6),
                              const Text('Kilidi aç',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white,
                                      shadows: [Shadow(blurRadius: 4)])),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_resumeFrom != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _ui ? (_live ? 220 : 260) : 48,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
                      decoration: BoxDecoration(
                        color: const Color(0xDD14141A),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                              'Kaldığın yerden devam: ${_fmtPlayerDur(_resumeFrom!)}',
                              style: const TextStyle(
                                  fontSize: 14, color: Colors.white)),
                          const SizedBox(width: 6),
                          ListenableBuilder(
                            listenable: _restartFocus,
                            builder: (context, _) {
                              final f = _restartFocus.hasFocus;
                              return TextButton(
                                focusNode: _restartFocus,
                                onPressed: _restartFromStart,
                                style: TextButton.styleFrom(
                                  backgroundColor: f
                                      ? kAccent.withOpacity(0.28)
                                      : Colors.transparent,
                                  side: BorderSide(
                                      color: f ? kAccent : Colors.transparent,
                                      width: 2),
                                ),
                                child: Text(f ? 'Baştan başlat (Tamam)' : 'Baştan başlat ▼'),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Sağ üst saat: "Saati gizle" ayarı kapalıyken görünür.
              Positioned(
                top: 0,
                right: 0,
                child: ListenableBuilder(
                  listenable: app,
                  builder: (context, _) => app.b('hide_clock')
                      ? const SizedBox.shrink()
                      : const IgnorePointer(
                          child: SafeArea(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(0, 16, 20, 0),
                              child: _Clock(size: 18),
                            ),
                          ),
                        ),
                ),
              ),
              if (_ui) ..._overlay(ch),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Film oynatıcısı alt panel parıltıları (gölge / bulanıklık YOK: yalnızca gradyan, hafif) ----
// Köşeler hafif parlak; sol üstten ortaya doğru mavi ışık; oynat düğmesinin altında yumuşak
// mavi ışık; sağ alt köşede parlak mavi ışık.
class _VodPanelGlow extends CustomPainter {
  final double radius;
  final bool live;
  final Color glow;
  const _VodPanelGlow(this.radius, this.live,
      {this.glow = const Color(0x403B9BFF)});

  void _blob(Canvas c, Offset center, double rx, double ry, Color col,
      {List<double>? stops}) {
    if (rx <= 0 || ry <= 0) return;
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(1, ry / rx);
    final rect = Rect.fromCircle(center: Offset.zero, radius: rx);
    c.drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(
            colors: [col, col.withOpacity(col.opacity * 0.35), col.withOpacity(0)],
            stops: stops ?? const [0.0, 0.45, 1.0],
          ).createShader(rect));
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.save();
    canvas.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius)));
    // yalnızca sağ üst ve sol alt köşede hafif mavi ışık (tek katman, ucuz)
    _blob(canvas, Offset(w, 0), w * 0.16, h * 0.80, glow);
    _blob(canvas, Offset(0, h), w * 0.16, h * 0.80, glow);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VodPanelGlow o) =>
      o.radius != radius || o.live != live || o.glow != glow;
}

// ---- Oynatıcı menüleri / EPG: alt panelle birebir aynı cam arka plan (renk, kenar, köşe ışığı) ----
const Color _kGlassTint = Color(0x800A0F18);
const Color _kGlassTintEnd = Color(0x99060A10);
const Color _kGlassBorder = Color(0x33A8C8FF);

double _glassUnit(BuildContext context) =>
    (MediaQuery.of(context).size.width / 1344).clamp(0.6, 1.8).toDouble();

// Ortak cam yüzey: degrade dolgu + ince kenar + yalnızca sağ üst / sol alt köşe ışığı.
class _GlassSurface extends StatelessWidget {
  final double radius;
  final Widget child;
  const _GlassSurface({required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_kGlassTint, _kGlassTintEnd],
        ),
        border: Border.all(color: _kGlassBorder, width: 1.3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _VodPanelGlow(radius, false)),
                ),
              ),
            ),
            // Ink/odak vurgusu dolgunun üstüne çizilsin diye saydam Material.
            Material(type: MaterialType.transparency, child: child),
          ],
        ),
      ),
    );
  }
}

// Siyah cam yüzey: Media Player menüleriyle aynı degrade + ince kenar + köşe ışığı,
// yalnızca lacivert tonlar nötr siyah/gri yapıldı. Menü, profil ve yapay zeka ekranlarında kullanılır.
const Color _kBlackGlassTint = Color(0xF20A0A0A);
const Color _kBlackGlassTintEnd = Color(0xF2050505);
const Color _kBlackGlassBorder = Color(0x33FFFFFF);
const Color _kBlackGlassGlow = Color(0x1AFFFFFF);

class BlackGlassSurface extends StatelessWidget {
  final double radius;
  final BorderRadius? borderRadius;
  final Widget child;
  const BlackGlassSurface(
      {super.key, this.radius = 24, this.borderRadius, required this.child});

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_kBlackGlassTint, _kBlackGlassTintEnd],
        ),
        border: Border.all(color: _kBlackGlassBorder, width: 1.3),
      ),
      child: ClipRRect(
        borderRadius: br,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                      painter: _VodPanelGlow(radius, false,
                          glow: _kBlackGlassGlow)),
                ),
              ),
            ),
            Material(type: MaterialType.transparency, child: child),
          ],
        ),
      ),
    );
  }
}

class _GlassDialog extends StatelessWidget {
  final Widget? title;
  final List<Widget> children;
  const _GlassDialog({this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final u = _glassUnit(context);
    final ts = (Theme.of(context).textTheme.titleLarge ?? const TextStyle())
        .copyWith(color: Colors.white, fontSize: 20);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      // Menüler ekranın en sağında açılır.
      alignment: Alignment.centerRight,
      insetPadding: const EdgeInsets.fromLTRB(40, 24, 12, 24),
      child: _GlassSurface(
        radius: 24 * u,
        child: IntrinsicWidth(
          stepWidth: 56,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 260, maxWidth: 400),
            child: ListTileTheme.merge(
              dense: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 4),
                      child: DefaultTextStyle(style: ts, child: title!),
                    ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
