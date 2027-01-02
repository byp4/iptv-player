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
        duration: Duration.zero,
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
  // Son açılan kanalın adresi (eşzamanlı). Rehber, tam ekrandan dönünce seçiciyi buna taşır;
  // app.recent 6 sn gecikmeli güncellendiği için ona güvenilemez.
  static String? lastUrl;
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  // Oynatıcı motoru: Media3 (ExoPlayer). Rehberden gelirken rehberin oynatıcısı aynen kullanılır.
  late bool _owned = widget.sharedEngine == null; // oynatıcıyı bu sayfa mı kapatır
  late PEngine eng = widget.sharedEngine ?? HybridEngine();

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
  String? _mediaProblem; // cihaz bu yayının görüntü/ses biçimini çözemiyor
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
  static const int _vodStuckTicks = 10; // 10 x 2 sn = 20 sn (yavaş sunucuya sabır)
  int _vodStill = 0;
  DateTime? _seekAt; // son elle sarma zamanı
  Duration _seekTarget = Duration.zero;
  int _vodFails = 0;
  Duration _vodPos = Duration.zero;
  // Yayından okunan gerçek bilgiler (boşsa rozet gösterilmez).
  String _fps = '';
  String _aud = '';
  String _qual = '';
  bool _hdrOn = false; // oynatıcıdan gelen (veya addan çıkarılan) HDR bilgisi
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
    _playerIsLive = () => _live;
    Media3Player.captureVolume(_showVolume);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    EpgService.playerActive = true;
    _bindEngine();
    _open(_cur, reopen: !widget.alreadyPlaying, first: true);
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
    _subs.add(eng.audioFailStream.listen(_onMediaProblem));
    // Oynatıcı bazen oynatma sürerken de uyarı verir (ör. bozuk bir altyazı/ses
    // karesi). Konum 3 sn içinde ilerliyorsa bunu hata saymayız.
    _subs.add(eng.errorStream.listen((e) {
      if (!mounted) return;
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
      // Sarmanın hemen ardından gelen sahte "bitti" kaydı silmesin.
      if (c && !_live && _progArmed && !_falseEnd) {
        _progArmed = false;
        app.clearProgress(_cur.url);
        // Ayar açıksa aynı sezonun sıradaki bölümüne geç (sezon sonunda durur).
        if (app.b('auto_next') &&
            _cur.kind == Kind.series &&
            _index + 1 < widget.channels.length) {
          _step(1);
        }
      }
    }));
  }

  // Sarmadan sonraki 45 sn içinde sona düşmek gerçek "bitti" sayılmaz
  // (yeniden bağlanma denemeleri bu kadar sürebilir).
  bool get _falseEnd =>
      _seekAt != null &&
      DateTime.now().difference(_seekAt!) < const Duration(seconds: 45) &&
      _seekTarget < eng.duration - const Duration(seconds: 60);

  // Tek motor Media3 olduğu için yedek yok: çözülemeyen biçim ekranda açıkça bildirilir.
  void _onMediaProblem(String p) {
    if (!mounted) return;
    if (p.isEmpty) {
      if (_mediaProblem != null) setState(() => _mediaProblem = null);
      return;
    }
    final video = p.startsWith('video:');
    final mime = video ? p.substring(6).split('|').first : p;
    setState(() => _mediaProblem = video
        ? 'Görüntü biçimi (${mime.isEmpty ? '?' : mime}) bu cihazda çözülemiyor'
        : 'Ses biçimi (${mime.isEmpty ? '?' : mime}) bu cihazda çözülemiyor');
  }

  @override
  void dispose() {
    _volTimer?.cancel();
    Media3Player.captureVolume(null);
    eng.setAudioDelay(0); // ayar yalnızca bu kanala ait; önizlemelere taşınmasın
    _playerIsLive = null;
    EpgService.playerActive = false;
    _lockTimer?.cancel();
    _progTimer?.cancel();
    _saveProgress();
    // Canlıda izleme ilerlemesi yok: tüm uygulamayı (rehber dahil) boşuna yeniden çizdirme.
    if (!_live) app.progressChanged();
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
      _sel = 2; // ilk seçili düğme 'Oynat/Durdur'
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
    // Açılmış filmde görüntü gecikirse yalnızca beklenir, yeniden açılmaz.
    final h = eng;
    // Otomatik modda ilk açılışın süresini motor tutar; burada yeniden açmak
    // MPV'ye geçişi iptal ediyordu.
    if (h is HybridEngine &&
        (h.opened || app.s('player_engine', 'auto') == 'auto')) return;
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
    if (++_vodStill >= _vodStuckTicks) {
      _vodStill = 0;
      _vodRecover();
    }
  }

  // Film açılıp "yükleniyor" diye kalıyorsa (sunucu sarmayı/Range isteğini
  // cevaplamıyor): Media3'ü aynı yerden yeniden açar.
  // Kaldığın yer _open → _resumeFlow ile kayıttan geri yüklenir.
  Future<void> _vodRecover() async {
    if (_wdBusy || !mounted) return;
    _wdBusy = true;
    try {
      if (_vodFails < 2) {
        _vodFails++;
        final pos = _scrubTo ?? eng.position;
        await _open(_cur, at: pos);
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
    if (_retries >= (_live ? 6 : 3)) return;
    _retries++;
    final pos = eng.position;
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: 2 + _retries), () async {
      if (!mounted) return;
      await _open(_cur, at: pos);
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

  Future<void> _toggleStats() async {
    _stats = !_stats;
    _statsTimer?.cancel();
    if (_stats) {
      _statsTimer = Timer.periodic(
          const Duration(seconds: 1), (_) => _readStats());
      _readStats();
    }
    if (mounted) setState(() {});
  }

  // Panel verisi iki motorda da İngilizce üretilir; arayüz Türkçeyse burada çevrilir.
  static const _statLabels = {
    'Video': 'Video',
    'Video decoder': 'Video çözücü',
    'Dropped frames': 'Atlanan kare',
    'Audio': 'Ses',
    'Audio decoder': 'Ses çözücü',
    'Audio output': 'Ses çıkışı',
    'Subtitles': 'Altyazı',
    'Display': 'Ekran',
    'Stream': 'Yayın',
    'Data rate': 'Veri hızı',
    'Buffer': 'Tampon',
  };

  static const _statLangs = {
    'Turkish': 'Türkçe', 'English': 'İngilizce', 'German': 'Almanca',
    'French': 'Fransızca', 'Spanish': 'İspanyolca', 'Italian': 'İtalyanca',
    'Russian': 'Rusça', 'Arabic': 'Arapça', 'Japanese': 'Japonca',
    'Korean': 'Korece', 'Chinese': 'Çince', 'Portuguese': 'Portekizce',
    'Dutch': 'Felemenkçe', 'Persian': 'Farsça', 'Hindi': 'Hintçe',
  };

  String _statValue(String key, String v) {
    if (isEn) return v;
    if (key == 'Video decoder' || key == 'Audio decoder') {
      return v
          .replaceAll('(hardware)', '(donanım)')
          .replaceAll('(software)', '(yazılım)');
    }
    if (key == 'Video' || key == 'Audio' || key == 'Dropped frames') {
      v = v.replaceAllMapped(
          RegExp(r'(\d+) of (\d+)'), (m) => '${m[1]} / ${m[2]}');
    }
    if (key == 'Audio' || key == 'Subtitles') {
      v = v.split(', ').map((x) => _statLangs[x] ?? x).join(', ');
    }
    if (key == 'Subtitles') {
      v = v
          .replaceFirst(RegExp(r'^Off\b'), 'Kapalı')
          .replaceFirst(RegExp(r'^On\b'), 'Açık')
          .replaceFirst(RegExp(r'tracks?$'), 'iz');
    }
    if (key == 'Buffer') v = v.replaceFirst(RegExp(r' s$'), ' sn');
    return v;
  }

  Widget _statsTable(String text) {
    const label = TextStyle(fontSize: 13, height: 1.35, color: Colors.white60);
    const value = TextStyle(fontSize: 13, height: 1.35, color: Colors.white);
    return Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      children: [
        for (final line in text.split('\n'))
          TableRow(children: [
            Padding(
                padding: const EdgeInsets.only(left: 4, right: 20),
                child: Text(
                    isEn
                        ? line.split('\t').first
                        : (_statLabels[line.split('\t').first] ??
                            line.split('\t').first),
                    style: label)),
            Text(_statValue(line.split('\t').first, line.split('\t').last),
                style: value),
          ]),
      ],
    );
  }

  Future<void> _readStats() async {
    if (!mounted || !_stats) return;
    final m = await eng.stats();
    // Tablo verisi o an yoksa (ör. motor değişirken) son tablo ekranda kalır.
    final panel = m['panel'] ?? '';
    if (panel.isNotEmpty && mounted && _stats) {
      setState(() => _statsText = panel);
    }
  }

  Future<void> _applyProps() async {
    _propsKey = '$_live';
  }

  // Ad/kategori HDR etiketi taşıyor mu (oynatıcı etiketi okuyamazsa yedek).
  static final RegExp _hdrName = RegExp(
      r'(?<![a-z0-9])(hdr10\+?|hdr|dolby\s*vision|dovi|hlg)(?![a-z0-9])',
      caseSensitive: false);
  bool _nameHdr(Channel c) => _hdrName.hasMatch('${c.name} ${c.group}');
  // 4K/UHD filmlerde HDR olma ihtimali yüksek: çözücü baştan SurfaceView (alt katman) ile
  // kurulsun. Aksi halde HDR ilk karelerde anlaşılınca oynatma durdurulup yeniden hazırlanıyor
  // (stop/prepare/seek) ve 4K filmler ~3 sn kasarak açılıyordu. SDR 4K film SurfaceView'da da
  // sorunsuz oynar; HDR rozeti bundan etkilenmez (yalnızca gerçek algılamadan gelir).
  static final RegExp _name4k = RegExp(
      r'(?<![a-z0-9])(4k|uhd|2160p)(?![a-z0-9])',
      caseSensitive: false);
  bool _name4kHint(Channel c) =>
      !_live && _name4k.hasMatch('${c.name} ${c.group}');

  // Film/dizi: gerçek görüntü genişliği cihaz sınırını aşıyorsa oynatma durdurulup uyarılır.
  bool _blocked4k = false;
  Future<void> _check4k(int w, int h, String decoder) async {
    // Uyarı için iki kanıt birlikte aranır: video gerçekten yazılımla (ya da yedek
    // oynatıcıyla) çözülüyor VE donanım 4K desteklemediğini bildiriyor.
    final d = decoder.toLowerCase();
    final software = d.startsWith('c2.android.') ||
        d.startsWith('omx.google.') ||
        d.contains('ffmpeg') ||
        d == 'libmpv';
    if (w <= 1920 || !software) return;
    final url = _cur.url;
    if (HybridEngine.forceSoftware.contains(url)) return; // kullanıcı denemeyi seçti
    var max = 0;
    try {
      if (await Media3Player.can4k()) return;
      max = await Media3Player.maxVideoWidth();
    } catch (_) {
      return;
    }
    if (!mounted || _blocked4k || _cur.url != url || max <= 0 || w <= max) return;
    _blocked4k = true;
    _watchdog?.cancel();
    _retryTimer?.cancel();
    _errCheck?.cancel();
    await eng.stop();
    if (!mounted) return;
    final only = _cur.kind == Kind.series
        ? 'Bu bölüm yalnızca 4K.'
        : 'Bu film yalnızca 4K.';
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF17171B),
        icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFF5C518)),
        title: fm.Text(tr('Cihazınız 4K desteklemiyor'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: fm.Text(
            '${tr(only)} ${tr('Cihazınızın işlemcisi bu çözünürlükte donanımsal video çözmeyi desteklemiyor. Sorun uygulamadan kaynaklanmıyor.')}\n\n'
            '${tr('Video')}: $w×$h\n${tr('Cihazın en büyük genişliği')}: $max\n\n'
            '${tr('Yine de izlemek için VLC veya MX Player ile deneyebilirsiniz. Orada da takılabilir.')}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
              autofocus: true,
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF5C518),
                  foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, 'ext'),
              child: fm.Text(tr('Harici oynatıcıda aç'))),
          OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'try'),
              child: fm.Text(tr('Uygulamada dene'))),
          OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              child: fm.Text(tr('Geri dön'))),
        ],
      ),
    );
    if (choice == 'try' && mounted) {
      // Aynı ekranda, uygulama içi libVLC motoruyla yeniden açılır.
      HybridEngine.forceSoftware.add(url);
      _blocked4k = false;
      _watchdog = Timer.periodic(
          const Duration(seconds: 2), (_) => _watchdogTick());
      // Sağlayıcı eski bağlantıyı bıraksın diye kısa bekleme.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted || _cur.url != url) return;
      await _open(_cur);
      return;
    }
    if (choice == 'ext') await _open4kExternal();
    if (mounted) Navigator.of(context).pop();
  }

  // 4K uyarısından harici oynatıcı: yalnızca yüklü VLC / MX Player açılır,
  // ikisi de yoksa kullanıcı uyarılıp mağazaya yönlendirilir.
  Future<void> _open4kExternal() async {
    var found = <String>[];
    try {
      found = await Media3Player.installedPlayers();
    } catch (_) {}
    if (!mounted) return;
    if (found.isNotEmpty) {
      final mx = found.where((p) => p.startsWith('com.mxtech.')).toList();
      final pkg = app.s('ext_player', 'internal') == 'mx' && mx.isNotEmpty
          ? mx.first
          : found.first;
      try {
        await AndroidIntent(
          action: 'action_view',
          data: Uri.encodeFull(_cur.url),
          type: 'video/*',
          package: pkg,
        ).launch();
      } catch (_) {}
      return;
    }
    final store = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF17171B),
        icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFF5C518)),
        title: fm.Text(tr('Harici oynatıcı bulunamadı'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18)),
        content: fm.Text(
            tr('Bu videoyu harici olarak açmak için VLC veya MX Player yüklü olmalı.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx, 'org.videolan.vlc'),
              child: fm.Text(tr('VLC yükle'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, 'com.mxtech.videoplayer.ad'),
              child: fm.Text(tr('MX Player yükle'))),
          OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              child: fm.Text(tr('Geri dön'))),
        ],
      ),
    );
    if (store == null) return;
    try {
      await AndroidIntent(
        action: 'action_view',
        data: 'market://details?id=$store',
      ).launch();
    } catch (_) {}
  }

  // Gerçek kare hızı, ses kanalı ve çözünürlük (oynatıcı istatistiklerinden).
  Future<void> _readInfo() async {
    if (!mounted || _blocked4k) return;
    final m = await eng.stats();
    if (m.isEmpty) return;
    if (!_live) await _check4k(int.tryParse(m['w'] ?? '') ?? 0,
        int.tryParse(m['h'] ?? '') ?? 0, m['decoder'] ?? '');
    if (_blocked4k) return;
    var fps = double.tryParse(m['srcfps'] ?? '') ?? 0.0;
    if (fps <= 0) fps = double.tryParse(m['fps'] ?? '') ?? 0.0;
    final h = int.tryParse(m['h'] ?? '') ?? 0;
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
      a = ch == 6 ? '5.1' : (ch == 8 ? '7.1' : (ch == 7 ? '6.1' : (ch == 2 ? 'STEREO' : (ch == 1 ? 'MONO' : '$ch.0'))));
    }
    final q = h >= 2160
        ? '4K'
        : (h >= 1080 ? 'FHD' : (h >= 720 ? 'HD' : (h > 0 ? 'SD' : '')));
    final ac = (m['acodec'] ?? '').toLowerCase();
    final hd = m['hdr'] == '1';
    if (!mounted) return;
    if (f != _fps || a != _aud || q != _qual || ac != _acodec || hd != _hdrOn) {
      setState(() {
        _hdrOn = hd;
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
      // Sahte sonda kayıtlı konum silinmesin.
      if (_falseEnd && eng.position >= d * 0.95) return;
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
        // Açılışta zaten sarıldıysa ikinci kez sarma (yeniden yükleme yapar).
        final p = eng.position;
        if (p < saved - const Duration(seconds: 3) ||
            p > saved + const Duration(minutes: 1)) {
          await eng.seek(saved);
        }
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

  // Sayfa geçiş animasyonu bitene kadar bekler (en çok 700 ms). Media3 başlatma (kod çözücü,
  // doku) animasyonla aynı anda çalışınca Mi Box'ta saniyelik takılma yapıyordu.
  Future<void> _afterTransition() async {
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.status == AnimationStatus.completed) return;
    final done = Completer<void>();
    void l(AnimationStatus st) {
      if ((st == AnimationStatus.completed || st == AnimationStatus.dismissed) &&
          !done.isCompleted) {
        done.complete();
      }
    }

    a.addStatusListener(l);
    try {
      await done.future.timeout(const Duration(milliseconds: 700));
    } catch (_) {}
    a.removeStatusListener(l);
  }

  Future<void> _open(Channel c, {bool reopen = true, bool first = false, Duration? at}) async {
    PlayerPage.lastUrl = c.url;
    _progArmed = false;
    _staleDur = eng.duration;
    _resumeFrom = null;
    _fps = '';
    _aud = '';
    _qual = '';
    _hdrOn = false;
    _acodec = '';
    eng.hdrHint = _nameHdr(c) || (c.kind != Kind.live && _name4kHint(c));
    _scrubTimer?.cancel();
    _holdTimer?.cancel();
    _scrubTo = null;
    _epgNow = null;
    _mediaProblem = null;
    _vodStill = 0;
    _vodPos = Duration.zero;
    _wdStill = 0;
    _wdGood = 0;
    _wdPos = Duration.zero;
    _wdGrace = _wdGraceTicks;
    await _applyProps();
    // Kanala / filme kayıtlı ses gecikmesi.
    await eng.setAudioDelay(_delayOf(c));
    if (!mounted) return;
    if (first && reopen) {
      await _afterTransition();
      if (!mounted) return;
    }
    if (reopen) {
      try {
        await eng.open(c.url, _hdr() ?? const <String, String>{}, live: _live);
        // Kalınan yere hemen sar: film önce baştan yüklenip sonra atlamasın.
        final start = _live ? null : (at ?? app.resumeOf(c.url));
        if (mounted && start != null && start > const Duration(seconds: 5)) {
          await eng.seek(start);
        }
        // Konumla yeniden açılışta da kaldığın yer kaydedilmeye devam etsin.
        if (at != null && at > const Duration(seconds: 5)) {
          Future.delayed(const Duration(seconds: 10), () {
            if (mounted &&
                _cur == c &&
                eng.position >= const Duration(seconds: 15)) {
              _progArmed = true;
            }
          });
        }
      } catch (e) {
        // Media3 başlatılamadı: hata gösterilir, yeniden deneme planlanır.
        if (mounted) setState(() => _err = '$e');
        _scheduleRetry();
        return;
      }
    }
    // addRecent tüm uygulamayı (arkadaki ekranlar dahil) yeniden çizdirir: açılış anında
    // saniyelik takılma yapıyordu. Oynatma oturduktan sonra yap.
    Future.delayed(const Duration(seconds: 6), () => app.addRecent(c.url));
    if (!_live && reopen && (at == null || at <= const Duration(seconds: 5))) {
      _resumeFlow(c);
    }
    if (!_live) _ensureVodMeta(c);
    // EPG sorgusu ana isolate'ta senkron SQLite okuması yapar: kod çözücü ilk kareleri
    // üretirken çalışıp kasmasın diye başlangıçtan biraz sonra.
    if (_live) Future<void>.delayed(const Duration(milliseconds: 1800))
        .then<List<Programme>?>((_) {
      if (!mounted || _cur != c) return null;
      return EpgService.forChannel(c);
    }).then((l) {
      if (l == null) return;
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
    _seekAt = DateTime.now();
    _seekTarget = t;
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
      _Act(Icons.lock_outline_rounded, 'Kilitle', _lock),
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
      if (!_live) _Act(Icons.volume_up_rounded, 'Ses', () => _modal(_audioInner)),
      if (!_live) _Act(Icons.subtitles, 'Altyazı', () => _modal(_subInner)),
      if (_live)
        _Act(Icons.event_note, 'EPG', () => _modal(() => showEpgSheet(context, ch))),
      if (!_live) _Act(Icons.aspect_ratio, 'Ekran', () => _modal(_aspectInner)),
      if (_live)
        _Act(fav ? Icons.favorite : Icons.favorite_border, 'Favori', () {
        app.toggleFav(ch.url);
        _poke();
        setState(() {});
      }, color: fav ? Colors.redAccent : null),
      _Act(Icons.settings, 'Ayarlar', _settings),
      if (!_live) _Act(Icons.replay_rounded, 'Baştan başlat', _restartFromStart),
    ];
  }

  // "Baştan başlat": filmi başa sarar, bilgi çubuğunu kapatır.
  void _restartFromStart() {
    eng.seek(Duration.zero);
    if (mounted) setState(() => _resumeFrom = null);
    _root.requestFocus();
  }

  // Uygulamanın kendi ses çubuğu (sistem çubuğu yerine).
  int _vol = 0, _volMax = 1;
  bool _volShown = false;
  Timer? _volTimer;

  void _showVolume(int level, int max) {
    if (!mounted) return;
    _volTimer?.cancel();
    _volTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _volShown = false);
    });
    setState(() {
      _vol = level;
      _volMax = max;
      _volShown = true;
    });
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

  Future<void> _subInner() async {
    Widget style(BuildContext ctx, IconData icon, String title, String key,
        Map<String, String> opts, String def) {
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(opts[app.s(key, def)] ?? ''),
        onTap: () => Navigator.pop(
            ctx,
            () => chooseOption(context, title, key, opts, def, glass: true)),
      );
    }

    final tracks = eng.subtitleTracks;
    final cur = eng.subSel;
    final t = await showDialog<Object>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: const Text('Altyazı'),
        children: [
          // Görünüm ayarları en üstte, basınca açılan tek başlıkta.
          ExpansionTile(
            leading: const Icon(Icons.tune),
            title: const Text('Altyazı ayarları'),
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: kAccent,
            children: [
              style(ctx, Icons.text_fields, 'Altyazı boyutu', 'sub_size',
                  kSubSizeOpts, 'medium'),
              style(ctx, Icons.palette, 'Altyazı rengi', 'sub_color',
                  kSubColorOpts, 'white'),
              style(ctx, Icons.format_bold, 'Altyazı stili', 'sub_style',
                  kSubStyleOpts, 'box'),
              style(ctx, Icons.vertical_align_bottom, 'Altyazı konumu', 'sub_pos',
                  kSubPosOpts, 'low'),
              style(ctx, Icons.blur_on, 'Stilize kontur', 'sub_outline', kOnOff,
                  'on'),
            ],
          ),
          const Divider(color: Color(0x33FFFFFF)),
          for (final x in tracks)
            ListTile(
              leading: _trackFlag(x.id, x.title, x.language),
              title: Text(_trackName(x, tracks, 'Altyazı')),
              trailing: x.id == cur?.id
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, x),
            ),
          if (tracks.length <= 1)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text('Bu yayında altyazı parçası bulunamadı.',
                  style: TextStyle(color: Colors.white54)),
            ),
        ],
      ),
    );
    if (t is ETrack) await eng.setSubtitle(t);
    if (t is Future<void> Function()) await t();
  }

  int _delayOf(Channel c) =>
      int.tryParse(app.s('ad_${stableHash(c.url)}')) ?? 0;

  Future<void> _setDelay(int ms) async {
    final v = ms.clamp(-5000, 5000);
    await app.setS('ad_${stableHash(_cur.url)}', '$v');
    await eng.setAudioDelay(v);
  }

  Widget _delayControls(StateSetter setSt) {
    final ms = _delayOf(_cur);
    Widget btn(IconData icon, String tip, int value) => IconButton(
          tooltip: tip,
          icon: Icon(icon, color: Colors.white),
          focusColor: kAccent.withOpacity(0.35),
          onPressed: () async {
            await _setDelay(value);
            if (mounted) setSt(() {});
          },
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Ses gecikmesi'),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            btn(Icons.fast_rewind_rounded, 'Sesi öne al', ms - 50),
            Text('${ms > 0 ? '+' : ''}$ms ms'),
            btn(Icons.fast_forward_rounded, 'Sesi geciktir', ms + 50),
            btn(Icons.restart_alt_rounded, 'Sıfırla', 0),
          ],
        ),
        const Divider(color: Color(0x33FFFFFF)),
        const Text('Ses / dublaj'),
      ],
    );
  }

  Future<void> _audioInner() async {
    final tracks = eng.audioTracks;
    final cur = eng.audioSel;
    // Bazı dosyalarda Türkçe ses yanlışlıkla "İngilizce" etiketli. Yerli yapımda
    // tek ses parçası varsa menüde Türkçe yazılır.
    var trFix = false;
    if (!_live && tracks.where((x) => x.id != 'no' && x.id != 'auto').length == 1) {
      try {
        final m = await cmFull(_cur).timeout(const Duration(seconds: 2));
        trFix = m?.turkish ?? false;
      } catch (_) {}
      if (!mounted) return;
    }
    String label(ETrack x) {
      final text = _trackName(x, tracks, 'Ses');
      if (!trFix || x.id == 'auto' || x.id == 'no') return text;
      final rest = text.indexOf(' • ');
      return '${isEn ? 'Turkish' : 'Türkçe'}${rest < 0 ? '' : text.substring(rest)}';
    }
    final t = await showDialog<ETrack>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => _GlassDialog(
        title: _delayControls(setSt),
        children: [
          for (final x in tracks)
            ListTile(
              leading: trFix
                  ? _trackFlag(x.id, null, 'tr')
                  : _trackFlag(x.id, x.title, x.language),
              title: Text(label(x)),
              trailing: x.id == cur?.id
                  ? Icon(Icons.check, color: kAccent)
                  : null,
              onTap: () => Navigator.pop(ctx, x),
            ),
          if (tracks.length <= 1)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text('Bu yayında farklı bir ses parçası bulunamadı.',
                  style: TextStyle(color: Colors.white54)),
            ),
        ],
      ),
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

  Future<void> _engineInner() =>
      _pickPlayback('Oynatıcı motoru', 'player_engine', kEngineOpts);
  Future<void> _videoDecInner() =>
      _pickPlayback('Video çözücü', 'vdec', kDecOpts);
  Future<void> _audioDecInner() =>
      _pickPlayback('Ses çözücü', 'adec', kDecOpts);

  // Seçim değişince yayın kaldığı yerden yeniden açılır.
  Future<void> _pickPlayback(
      String title, String key, Map<String, String> opts) async {
    final cur = app.s(key, 'auto');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => _GlassDialog(
        title: Text(title),
        children: [
          for (final e in opts.entries)
            ListTile(
              title: Text(e.value),
              trailing:
                  e.key == cur ? Icon(Icons.check, color: kAccent) : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ],
      ),
    );
    if (v == null || v == cur) return;
    _saveProgress();
    await app.setS(key, v);
    if (mounted) await _open(_cur);
  }

  Future<void> _externalInner() async {
    final ext = app.s('ext_player', 'internal');
    await launchExternal(_cur.url, ext == 'internal' ? 'chooser' : ext);
  }

  Future<void> _settings() => _modal(() async {
        final items = <_PItem>[
          if (!_live)
            _PItem(Icons.speed, 'Oynatma hızı', '${eng.rate}x',
                _speedInner),
          if (!_live)
            _PItem(Icons.play_circle_outline, 'Oynatıcı motoru',
                kEngineOpts[app.s('player_engine', 'auto')], _engineInner),
          _PItem(Icons.movie_outlined, 'Video çözücü',
              kDecOpts[app.s('vdec', 'auto')], _videoDecInner),
          _PItem(Icons.graphic_eq, 'Ses çözücü',
              kDecOpts[app.s('adec', 'auto')], _audioDecInner),
          if (_live)
            _PItem(Icons.hourglass_bottom, 'Canlı yayın tamponu', _liveBufName(),
                _liveBufInner),
          _PItem(Icons.speed, 'Oynatma bilgisi', _stats ? 'Açık' : 'Kapalı',
              _toggleStats),
          if (_live) ...[
            _PItem(Icons.audiotrack, 'Ses / dublaj', null, _audioInner),
            _PItem(Icons.subtitles, 'Altyazı', null, _subInner),
            _PItem(Icons.aspect_ratio, 'Pencere ölçeği',
                kAspectOpts[aspectOf(_cur)], _aspectInner),
          ],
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
              // En üstte; basınca menü kapanmaz, yalnızca tik değişir.
              if (_cur.kind == Kind.series)
                StatefulBuilder(builder: (_, setTile) {
                  final on = app.b('auto_next');
                  return ListTile(
                    leading: Icon(on
                        ? Icons.check_box
                        : Icons.check_box_outline_blank),
                    title: const Text('Sonraki bölüm'),
                    subtitle: Text(on ? 'Otomatik: Açık' : 'Otomatik: Kapalı'),
                    onTap: () async {
                      final done = app.setB('auto_next', !on);
                      setTile(() {});
                      await done;
                    },
                  );
                }),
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
    Widget v = eng.buildVideo(
        fit: fit, ratio: ratio, live: _live, underlay: true);
    // Her modda aynı sarmalayıcı: ağaç değişmez, video bileşeni yeniden kurulmaz.
    return FractionallySizedBox(widthFactor: scale, heightFactor: scale, child: v);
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

  // Dizide "Bölüm 1 • 2024 • Dram • Suç", filmde "2024 • Dram • Aksiyon".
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
    final pm = _playMetaOf(ch);
    final y = pm?.year ?? '';
    if (y.isNotEmpty) parts.add(y);
    // Birleşik metin sözlükte olmadığından türler tek tek çevrilir (İngilizce modda).
    final gs = _genreTxt(pm?.genre ?? '').split(' • ').map(tr).join(' • ');
    if (gs.isNotEmpty) parts.add(gs);
    return parts.join(' • ');
  }

  // ---- Cam efekti (glassmorphism): bulanık arka plan + yarı saydam koyu dolgu + ince kenar.
  // Performans modu (Ayarlar): 4K / 1080p'de arayüz efektlerini hafifletir.
  bool get _perfOn => !app.b('perf_off');

  Widget _glass({
    required double r,
    required Widget child,
    Color tint = const Color(0x66101828),
    Color? tintEnd, // verilirse dolgu yukarıdan aşağı tint -> tintEnd
    Color border = const Color(0x40FFFFFF),
    double bw = 1.2,
    List<BoxShadow>? shadow,
    EdgeInsetsGeometry? padding,
    bool circle = false,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(r),
        // Video üstünde degrade yerine düz dolgu (daha ucuz).
        color: Color.lerp(tint, tintEnd ?? tint, 0.5),
        border: Border.all(color: border, width: bw),
      ),
      child: child,
    );
  }

  Widget _vodPill(String t, double u, {Color? fill, TablerGlyph? icon}) => Padding(
        padding: EdgeInsets.only(left: 12 * u),
        child: Container(
          height: 49 * u,
          padding: EdgeInsets.symmetric(horizontal: 20 * u),
          decoration: BoxDecoration(
            color: fill ?? const Color(0x663A4150),
            borderRadius: BorderRadius.circular(25 * u),
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              TablerIcon(icon, size: 21 * u),
              SizedBox(width: 9 * u),
            ],
            Text(t,
                style: TextStyle(
                    fontSize: 18 * u,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ]),
        ),
      );

  // Alt paneldeki yuvarlak düğme; 'ring' = ortadaki halkalı oynat düğmesi.
  Widget _vodRound(IconData icon, bool sel, VoidCallback onTap, double u,
          {double size = 65, double iconSize = 30, bool ring = false, bool fill = true}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: size * u,
          height: size * u,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: sel
                ? const Color(0x66FFFFFF)
                : (fill ? const Color(0x1FFFFFFF) : Colors.transparent),
            border: Border.all(
                color: sel
                    ? Colors.white
                    : (ring ? const Color(0xB3FFFFFF) : Colors.transparent),
                width: 2.5 * u),
          ),
          child: Icon(icon, size: iconSize * u, color: Colors.white),
        ),
      );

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
            // Süre henüz bilinmiyorsa (motor değişirken/yüklenirken) çubuk sona değil başa durur.
            final v = dur.inMilliseconds > 0
                ? shown.inMilliseconds.toDouble().clamp(0.0, mx).toDouble()
                : 0.0;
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
                          trackHeight: 6 * u,
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: const Color(0x59FFFFFF),
                          thumbColor: Colors.white,
                          overlayShape: SliderComponentShape.noOverlay,
                          thumbShape: RoundSliderThumbShape(
                              enabledThumbRadius: 11 * u,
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

  // Canlıda o an yayınlanan program: kırmızı "Şimdi" + program adı rozeti.
  Widget _nowBadge(double u) => Padding(
        padding: EdgeInsets.only(top: 8 * u),
        child: Container(
          padding: EdgeInsets.fromLTRB(6 * u, 6 * u, 18 * u, 6 * u),
          decoration: BoxDecoration(
            color: const Color(0x993A4150),
            borderRadius: BorderRadius.circular(24 * u),
            border: Border.all(color: const Color(0x55FFFFFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding:
                  EdgeInsets.symmetric(horizontal: 12 * u, vertical: 3 * u),
              decoration: BoxDecoration(
                color: const Color(0xFFFF3B5C),
                borderRadius: BorderRadius.circular(18 * u),
              ),
              child: Text('Şimdi',
                  style: TextStyle(
                      fontSize: 17 * u,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
            SizedBox(width: 10 * u),
            Flexible(
              child: Text(_epgNow ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 20 * u,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
          ]),
        ),
      );

  // Kanal değiştirirken sol üstte: logo + kanal adı + "Şimdi" rozeti.
  // Ölçüler orta tuşla açılan bilgi çubuğuyla aynı (yer değiştirmez).
  Widget _zapBanner(Channel ch) {
    final u =
        (MediaQuery.of(context).size.width / 1526).clamp(0.5, 1.8).toDouble();
    return Padding(
      padding: EdgeInsets.fromLTRB(
          52 * u, 40 * u, (app.b('hide_clock') ? 52 : 160) * u, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_live) ...[
            channelLogoPlate(ch.logo, 112 * u, 10 * u, 6 * u),
            SizedBox(width: 26 * u),
          ],
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 6 * u),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ch.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 28 * u,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          shadows: const [Shadow(blurRadius: 4)])),
                  if (_live && _epgNow != null) _nowBadge(u),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _overlayVod(Channel ch) {
    final u =
        (MediaQuery.of(context).size.width / 1526).clamp(0.5, 1.8).toDouble();
    final meta = _playMetaOf(ch);
    final poster = meta?.poster ?? ch.logo;
    // Dizide group dizi adıdır (başlıkta zaten yazar).
    final category = ch.kind == Kind.series ? 'Dizi' : ch.group.trim();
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
                52 * u, 40 * u, (app.b('hide_clock') ? 52 : 160) * u, 40 * u),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_live)
                  channelLogoPlate(ch.logo, 112 * u, 10 * u, 6 * u)
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10 * u),
                    child: SizedBox(
                      width: 126 * u,
                      height: 138 * u,
                      child: posterImg(poster, cacheWidth: 200),
                    ),
                  ),
                SizedBox(width: 26 * u),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 6 * u),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 28 * u,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              size: 36 * u, color: Colors.white70),
                        ]),
                        if (sub.isNotEmpty && _live) _nowBadge(u),
                        // Filmde / dizide: bölüm, yıl ve türler ayrı rozet.
                        if (sub.isNotEmpty && !_live)
                          Padding(
                            padding: EdgeInsets.only(top: 6 * u),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(children: [
                                for (final p in sub.split(' • '))
                                  Container(
                                    margin: EdgeInsets.only(right: 10 * u),
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 16 * u, vertical: 6 * u),
                                    decoration: BoxDecoration(
                                      color: const Color(0x663A4150),
                                      borderRadius: BorderRadius.circular(22 * u),
                                      border: Border.all(color: const Color(0x55FFFFFF)),
                                    ),
                                    child: Text(p,
                                        style: TextStyle(
                                            fontSize: 18 * u,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white)),
                                  ),
                              ]),
                            ),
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
                      if (_live) _vodPill('CANLI', u,
                          fill: const Color(0xFFFF3B5C),
                          icon: TablerGlyphs.broadcast),
                      if (_hdrOn && !_live) _vodPill('HDR', u, icon: TablerGlyphs.sunHigh), // canlıda HDR rozeti gösterilmez
                      if (quality.isNotEmpty) _vodPill(quality, u,
                          icon: quality == '4K'
                              ? TablerGlyphs.badge4k
                              : (quality == 'SD'
                                  ? TablerGlyphs.badgeSd
                                  : TablerGlyphs.badgeHd)),
                      if (_fps.isNotEmpty) _vodPill('$_fps FPS', u, icon: TablerGlyphs.gauge),
                      if (audio.isNotEmpty) _vodPill(audio, u, icon: TablerGlyphs.waveSine),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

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
                  final acts = _acts(); // 0 kilit, 1 geri, 2 oynat, 3 ileri, 4+ sağ kapsül
                  final sel = math.min(_sel, acts.length - 1);
                  final onBtns = _row == 1;
                  Widget small(int i) => _vodRound(
                      acts[i].icon, onBtns && sel == i, acts[i].onTap, u,
                      size: 62, fill: false);
                  return Padding(
                    padding: EdgeInsets.fromLTRB(52 * u, 0, 52 * u, 34 * u),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (!_live) ...[
                        RepaintBoundary(child: _seekBarVod(u)),
                        SizedBox(height: 4 * u),
                      ],
                      _glass(
                        r: 48 * u,
                        tint: isBlack ? const Color(0xB3000000) : const Color(0x33394458),
                        border: isBlack ? const Color(0x66FFFFFF) : const Color(0x1FFFFFFF),
                        child: SizedBox(
                          // Canlıda ilerleme çubuğu olmadığı için genişlik zorlanır;
                          // yoksa panel daralıp düğmeler üst üste biner.
                          width: double.infinity,
                          height: 95 * u,
                          child: Stack(alignment: Alignment.center, children: [
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              _vodRound(acts[0].icon, onBtns && sel == 0, acts[0].onTap, u),
                              SizedBox(width: 39 * u),
                              _vodRound(
                                  _live ? Icons.skip_previous_rounded : Icons.fast_rewind_rounded,
                                  onBtns && sel == 1, acts[1].onTap, u),
                              SizedBox(width: 30 * u),
                              _vodRound(
                                  eng.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                  onBtns && sel == 2, acts[2].onTap, u,
                                  size: 90, iconSize: 46, ring: true),
                              SizedBox(width: 39 * u),
                              _vodRound(
                                  _live ? Icons.skip_next_rounded : Icons.fast_forward_rounded,
                                  onBtns && sel == 3, acts[3].onTap, u),
                            ]),
                            // Sol: kategori adı.
                            if (category.isNotEmpty)
                              Positioned(
                                left: 24 * u,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: 420 * u),
                                  child: Container(
                                    height: 49 * u,
                                    padding: EdgeInsets.symmetric(horizontal: 22 * u),
                                    decoration: BoxDecoration(
                                      color: const Color(0x24FFFFFF),
                                      borderRadius: BorderRadius.circular(25 * u),
                                      border: Border.all(color: const Color(0x55FFFFFF)),
                                    ),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      Icon(Icons.folder_outlined,
                                          size: 22 * u, color: Colors.white),
                                      SizedBox(width: 10 * u),
                                      Flexible(
                                        child: Text(category,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 19 * u,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white)),
                                      ),
                                    ]),
                                  ),
                                ),
                              ),
                            Positioned(
                              right: 10 * u,
                              child: Container(
                                height: 74 * u,
                                padding: EdgeInsets.symmetric(horizontal: 14 * u),
                                decoration: BoxDecoration(
                                  color: const Color(0x14FFFFFF),
                                  borderRadius: BorderRadius.circular(37 * u),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  for (int i = 4; i < acts.length; i++) ...[
                                    if (i == acts.length - 1)
                                      Container(
                                          width: 1.5,
                                          height: 46 * u,
                                          margin: EdgeInsets.symmetric(horizontal: 18 * u),
                                          color: const Color(0x55FFFFFF))
                                    else if (i > 4)
                                      SizedBox(width: 20 * u),
                                    small(i),
                                  ],
                                ]),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ]),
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
      child: ValueListenableBuilder<bool>(
        valueListenable: media3UnderlayActive,
        builder: (context, under, _) => Scaffold(
        backgroundColor: under ? Colors.transparent : Colors.black,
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
                          ? (_live
                              ? const LoadingBars()
                              : const CircularProgressIndicator())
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
                      child: _statsText.isEmpty
                          ? const Text('Okunuyor…',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.white60))
                          : _statsTable(_statsText),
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
              if (_mediaProblem != null)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: _ui ? (_live ? 210 : 250) : 40,
                  child: IgnorePointer(
                    child: Text(
                      _mediaProblem ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 16,
                          shadows: [Shadow(blurRadius: 6, color: Colors.black)]),
                    ),
                  ),
                ),
              if (!_ui && _showName)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: SafeArea(child: _zapBanner(ch))),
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
              // Sağ üst saat: "Saati göster" ayarı açıkken görünür.
              Positioned(
                top: 0,
                right: 0,
                child: ListenableBuilder(
                  listenable: app,
                  builder: (context, _) => app.b('hide_clock')
                      ? const SizedBox.shrink()
                      : IgnorePointer(
                          child: SafeArea(
                            child: Builder(builder: (context) {
                              // Bilgi çubuğu açıkken rozetlerle aynı hizada.
                              final u = (MediaQuery.of(context).size.width / 1526)
                                  .clamp(0.5, 1.8)
                                  .toDouble();
                              return Padding(
                                padding: _ui
                                    ? EdgeInsets.fromLTRB(0, 48 * u, 58 * u, 0)
                                    : const EdgeInsets.fromLTRB(0, 16, 20, 0),
                                child: _Clock(size: _ui ? 26 * u : 18),
                              );
                            }),
                          ),
                        ),
                ),
              ),
              if (_ui) ..._overlay(ch),
              if (_volShown)
                Positioned(
                  right: 40,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Center(child: _VolumeBar(_vol, _volMax)),
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// ---- Oynatıcı menüleri / EPG: alt panelle birebir aynı cam arka plan (renk, kenar, köşe ışığı) ----
const Color _kGlassTint = Color(0x800A0F18);
const Color _kGlassTintEnd = Color(0x99060A10);
const Color _kGlassBorder = Color(0x33A8C8FF);

// Oynatıcı açıkken dolu: menüler oynatıcı renginde ve kontrollerin üstünde açılır.
bool Function()? _playerIsLive;

// Kontrol panelinin (filmde ilerleme çubuğu dahil) kapladığı yükseklik.
double _menuBottom(BuildContext context) =>
    (_playerIsLive!() ? 138 : 190) * _glassUnit(context);

double _glassUnit(BuildContext context) =>
    (MediaQuery.of(context).size.width / 1526).clamp(0.5, 1.8).toDouble();

// Ses çubuğu: oynatıcı menüleriyle aynı yüzey rengi ve kenar.
class _VolumeBar extends StatelessWidget {
  final int level, max;
  const _VolumeBar(this.level, this.max);

  @override
  Widget build(BuildContext context) {
    final u = _glassUnit(context);
    final br = BorderRadius.circular(40 * u);
    // Buğulu cam: arkadaki görüntü bulanık olarak içinden görünür.
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: br,
            color: const Color(0x40252A36),
            border: Border.all(color: const Color(0x55FFFFFF), width: 1.3),
          ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 22 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(level == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: Colors.white, size: 34 * u),
            SizedBox(height: 16 * u),
            SizedBox(
              width: 10 * u,
              height: 260 * u,
              child: RotatedBox(
                quarterTurns: 3,
                child: LinearProgressIndicator(
                  value: max > 0 ? level / max : 0,
                  color: kAccent,
                  backgroundColor: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(5 * u),
                ),
              ),
            ),
            SizedBox(height: 14 * u),
            Text('$level',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 24 * u,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
        ),
      ),
    );
  }
}

// Ortak cam yüzey: düz dolgu + ince kenar.
class _GlassSurface extends StatelessWidget {
  final double radius;
  final Widget child;
  const _GlassSurface({required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // Bütün pencereler oynatıcı menüsüyle aynı, saydam olmayan zemini kullanır.
        color: kPanelColor,
        border: Border.all(color: const Color(0x33FFFFFF), width: 1.3),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

// Siyah cam yüzey: Media Player menüleriyle aynı dolgu + ince kenar,
// yalnızca lacivert tonlar nötr siyah/gri yapıldı. Menü, profil ve yapay zeka ekranlarında kullanılır.
// Seçili temaya göre pencere zemini.
Color get kPanelColor =>
    isBlack ? const Color(0xFF08080B) : const Color(0xFF252A36);
const Color _kBlackGlassBorder = Color(0x33FFFFFF);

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
        color: kPanelColor,
        border: Border.all(color: _kBlackGlassBorder, width: 1.3),
      ),
      child: ClipRRect(
        borderRadius: br,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

class _GlassDialog extends StatefulWidget {
  final Widget? title;
  final List<Widget> children;
  const _GlassDialog({this.title, required this.children});

  @override
  State<_GlassDialog> createState() => _GlassDialogState();
}

class _GlassDialogState extends State<_GlassDialog> {
  bool _more = false; // liste sığmıyor: sağda noktalar gösterilir
  int _at = 0; // büyük nokta (odaktaki / görünen satır)

  Widget? get title => widget.title;
  List<Widget> get children => widget.children;

  bool _metrics(ScrollMetrics m, bool scrolled) {
    final more = m.maxScrollExtent > 1;
    var at = _at;
    if (scrolled && more) {
      at = (m.pixels / m.maxScrollExtent * (children.length - 1))
          .round()
          .clamp(0, children.length - 1);
    }
    if (more != _more || at != _at) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _more = more;
            _at = at;
          });
        }
      });
    }
    return false;
  }

  Widget _dots(double u) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < children.length; i++)
            Container(
              margin: EdgeInsets.symmetric(vertical: 4 * u),
              width: (i == _at ? 11 : 7) * u,
              height: (i == _at ? 11 : 7) * u,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i == _at
                    ? const Color(0xFFE6ECF8)
                    : const Color(0x55FFFFFF),
              ),
            ),
        ],
      );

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
      // Menüler sağda açılır; oynatıcıda ilerleme çubuğunun hemen üstünde.
      alignment: _playerIsLive != null ? Alignment.bottomRight : Alignment.centerRight,
      insetPadding: _playerIsLive != null
          ? EdgeInsets.fromLTRB(40, 12, 52 * u, _menuBottom(context))
          : const EdgeInsets.fromLTRB(40, 24, 12, 24),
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
                    child: Stack(
                      children: [
                        NotificationListener<ScrollMetricsNotification>(
                          onNotification: (n) => _metrics(n.metrics, false),
                          child: NotificationListener<ScrollUpdateNotification>(
                            onNotification: (n) => _metrics(n.metrics, true),
                            child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                  0, 6, _more ? 26 * u : 0, 6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (int i = 0; i < children.length; i++)
                                    Focus(
                                      canRequestFocus: false,
                                      skipTraversal: true,
                                      onFocusChange: (f) {
                                        if (f && mounted) setState(() => _at = i);
                                      },
                                      child: children[i],
                                    ),
                                ],
                              ),
                            )),
                          ),
                        ),
                        if (_more)
                          Positioned(
                            right: 8 * u,
                            top: 0,
                            bottom: 0,
                            child: IgnorePointer(
                              child: Center(
                                child: FittedBox(
                                    fit: BoxFit.scaleDown, child: _dots(u)),
                              ),
                            ),
                          ),
                      ],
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

// ------------------------------------------------------------ PARÇA BAYRAKLARI

// Dil kodu (ISO 639-1 / 639-2) veya parça adındaki dil sözcüğü -> ülke kodu.
// Her satır: ülke kodu, ardından o bayrağı alan kodlar ve adlar.
const _kFlagLangs = <String, String>{
  'TR': 'tr tur turkish türkçe turkce',
  'GB': 'en eng english ingilizce',
  'DE': 'de deu ger german deutsch almanca',
  'FR': 'fr fra fre french français francais fransızca',
  'ES': 'es spa spanish español espanol ispanyolca',
  'IT': 'it ita italian italiano italyanca',
  'RU': 'ru rus russian русский rusça',
  'SA': 'ar ara arabic العربية arapça',
  'JP': 'ja jpn japanese japonca',
  'KR': 'ko kor korean korece',
  'CN': 'zh zho chi chinese mandarin çince',
  'PT': 'pt por portuguese português portekizce',
  'NL': 'nl nld dut dutch nederlands felemenkçe',
  'IR': 'fa fas per persian farsi farsça',
  'IN': 'hi hin hindi hintçe ta tam tamil te tel telugu',
  'PL': 'pl pol polish polski lehçe',
  'SE': 'sv swe swedish svenska isveççe',
  'NO': 'no nor nb nob norwegian norsk norveççe',
  'DK': 'da dan danish dansk danca',
  'FI': 'fi fin finnish suomi fince',
  'GR': 'el ell gre greek yunanca',
  'BG': 'bg bul bulgarian bulgarca',
  'RO': 'ro ron rum romanian română romence',
  'HU': 'hu hun hungarian magyar macarca',
  'CZ': 'cs ces cze czech çekçe',
  'SK': 'sk slk slo slovak slovakça',
  'SI': 'sl slv slovenian slovence',
  'HR': 'hr hrv croatian hırvatça',
  'RS': 'sr srp serbian sırpça',
  'BA': 'bs bos bosnian boşnakça',
  'AL': 'sq sqi alb albanian arnavutça',
  'MK': 'mk mkd mac macedonian makedonca',
  'UA': 'uk ukr ukrainian ukraynaca',
  'IL': 'he heb iw hebrew ibranice',
  'AZ': 'az aze azerbaijani azerice',
  'GE': 'ka kat geo georgian gürcüce',
  'AM': 'hy hye arm armenian ermenice',
  'KZ': 'kk kaz kazakh kazakça',
  'UZ': 'uz uzb uzbek özbekçe',
  'PK': 'ur urd urdu urduca',
  'TH': 'th tha thai tayca',
  'VN': 'vi vie vietnamese vietnamca',
  'ID': 'id ind indonesian endonezce',
  'MY': 'ms msa may malay malayca',
  'EE': 'et est estonian estonca',
  'LV': 'lv lav latvian letonca',
  'LT': 'lt lit lithuanian litvanca',
  'IS': 'is isl ice icelandic izlandaca',
};

/// Parçanın dili (_kFlagLangs anahtarı); anlaşılamazsa null.
String? _trackLang(String? title, String? lang) {
  String? find(String word) {
    for (final e in _kFlagLangs.entries) {
      if (e.value.split(' ').contains(word)) return e.key;
    }
    return null;
  }

  final byCode =
      find((lang ?? '').trim().toLowerCase().split(RegExp('[-_]')).first);
  if (byCode != null) return byCode;
  // Dil kodu yoksa parça adına bak; kısa kodlar ("it", "is") burada sayılmaz.
  for (final w in (title ?? '')
      .replaceAll('İ', 'i')
      .toLowerCase()
      .split(RegExp(r'[\s\-_.,;:()\[\]/|•]+'))) {
    if (w.length > 3) {
      final c = find(w);
      if (c != null) return c;
    }
  }
  return null;
}

/// Bayrağın ülke kodu: bölge belirtilmişse (pt-BR, en-US) o ülke.
String? _trackCountry(String? title, String? lang) {
  final code = (lang ?? '').trim().split(RegExp('[-_]'));
  if (code.length > 1 && RegExp(r'^[a-zA-Z]{2}$').hasMatch(code.last)) {
    return code.last.toUpperCase();
  }
  return _trackLang(title, lang);
}

// Menüde görünen dil adları: Türkçe|İngilizce arayüz.
const _kLangNames = <String, String>{
  'TR': 'Türkçe|Turkish', 'GB': 'İngilizce|English', 'DE': 'Almanca|German',
  'FR': 'Fransızca|French', 'ES': 'İspanyolca|Spanish',
  'IT': 'İtalyanca|Italian', 'RU': 'Rusça|Russian', 'SA': 'Arapça|Arabic',
  'JP': 'Japonca|Japanese', 'KR': 'Korece|Korean', 'CN': 'Çince|Chinese',
  'PT': 'Portekizce|Portuguese', 'NL': 'Felemenkçe|Dutch',
  'IR': 'Farsça|Persian', 'IN': 'Hintçe|Indian', 'PL': 'Lehçe|Polish',
  'SE': 'İsveççe|Swedish', 'NO': 'Norveççe|Norwegian', 'DK': 'Danca|Danish',
  'FI': 'Fince|Finnish', 'GR': 'Yunanca|Greek', 'BG': 'Bulgarca|Bulgarian',
  'RO': 'Romence|Romanian', 'HU': 'Macarca|Hungarian', 'CZ': 'Çekçe|Czech',
  'SK': 'Slovakça|Slovak', 'SI': 'Slovence|Slovenian',
  'HR': 'Hırvatça|Croatian', 'RS': 'Sırpça|Serbian', 'BA': 'Boşnakça|Bosnian',
  'AL': 'Arnavutça|Albanian', 'MK': 'Makedonca|Macedonian',
  'UA': 'Ukraynaca|Ukrainian', 'IL': 'İbranice|Hebrew',
  'AZ': 'Azerice|Azerbaijani', 'GE': 'Gürcüce|Georgian',
  'AM': 'Ermenice|Armenian', 'KZ': 'Kazakça|Kazakh', 'UZ': 'Özbekçe|Uzbek',
  'PK': 'Urduca|Urdu', 'TH': 'Tayca|Thai', 'VN': 'Vietnamca|Vietnamese',
  'ID': 'Endonezce|Indonesian', 'MY': 'Malayca|Malay',
  'EE': 'Estonca|Estonian', 'LV': 'Letonca|Latvian',
  'LT': 'Litvanca|Lithuanian', 'IS': 'İzlandaca|Icelandic',
};

// Hintçe ile aynı bayrağı paylaşan diller kendi adıyla yazılır.
const _kIndianNames = <String, String>{
  'ta': 'Tamilce|Tamil', 'tam': 'Tamilce|Tamil',
  'te': 'Teluguca|Telugu', 'tel': 'Teluguca|Telugu',
};

/// Menü satırı. Dosyadaki parça adı HİÇ gösterilmez (site adı / reklam
/// içerebilir); yalnızca dil, kanal, kbps ve altyazı türü yazılır.
String _trackText(ETrack t, String prefix, int no) {
  if (t.id == 'auto') return 'Otomatik';
  if (t.id == 'no') return 'Kapalı';
  final title = t.title ?? '';
  final low = title.toLowerCase();
  final key = _trackLang(t.title, t.language);
  final code = (t.language ?? '').toLowerCase();
  final names = _kIndianNames[code] ?? _kLangNames[key];
  final parts = <String>[
    names == null ? '$prefix $no' : names.split('|')[isEn ? 1 : 0]
  ];
  if (prefix == 'Ses') {
    final ch = RegExp(r'\b([1-8])\s?ch\b').firstMatch(low)?.group(1);
    final layout = RegExp(r'(?<![\d.])[257]\.[01](?![\d.])').firstMatch(low);
    if (ch != null) {
      parts.add(const {'1': 'Mono', '2': '2.0', '6': '5.1', '8': '7.1'}[ch] ??
          '${ch}ch');
    } else if (layout != null) {
      parts.add(layout.group(0)!);
    }
    final rate = RegExp(r'(\d{2,5})\s?kb(?:ps|/s)').firstMatch(low)?.group(1);
    if (rate != null) parts.add('$rate kbps');
  } else {
    if (low.contains('forced') || low.contains('zorunlu')) {
      parts.add(isEn ? 'Forced' : 'Zorunlu');
    }
    if (RegExp(r'\bsdh\b').hasMatch(low)) parts.add('SDH');
  }
  return parts.join(' • ');
}

/// Aynı görünen satırlar (ör. iki Türkçe altyazı) numarayla ayrılır.
String _trackName(ETrack t, List<ETrack> all, String prefix) {
  final real = all.where((x) => x.id != 'no' && x.id != 'auto').toList();
  final no = real.indexWhere((x) => x.id == t.id) + 1;
  final text = _trackText(t, prefix, no);
  final same = [
    for (int i = 0; i < real.length; i++)
      if (_trackText(real[i], prefix, i + 1) == text) real[i].id
  ];
  return same.length > 1 ? '$text (${same.indexOf(t.id) + 1})' : text;
}

/// Ses / altyazı satırının solundaki bayrak.
Widget _trackFlag(String id, String? title, String? lang) {
  final c = id == 'no' || id == 'auto' ? null : _trackCountry(title, lang);
  return SizedBox(
    width: 32,
    child: Center(
      child: c == null
          ? Icon(id == 'no' ? Icons.block : Icons.language,
              size: 24, color: Colors.white70)
          // Ülke kodundaki iki harf, bayrak emojisine çevrilir.
          : Text(
              String.fromCharCodes(c.codeUnits.map((u) => 0x1F1E6 + u - 65)),
              style: const TextStyle(fontSize: 24, height: 1.2)),
    ),
  );
}
