part of 'main.dart';

// ---- Canlı TV kanal rehberi (TV ve yatay telefon) ----
// Solda kategoriler, ortada kanal x zaman çizelgesi, sağda küçük ekran ve
// program ayrıntısı. Kanala basınca küçük ekranda oynar; aynı kanala tekrar
// basınca AYNI oynatıcı tam ekrana geçer (ikinci bir bağlantı açılmaz).

Color get _gdBg => _tint(0.07);
Color get _gdRow => _tint(0.10);
Color get _gdBlock => _tint(0.16);
Color get _gdAmber => kAccent; // vurgu rengi (tema)
Color get _gdSel => _tint(0.20);
// Çizelgede görünen süre: dar (telefon) ekranda 1 saat, geniş (TV) ekranda 1,5 saat.
int _gdMin(double tlW) => tlW < 420 ? 60 : 90;

const List<Color> _gdEdges = [
  Color(0xFF4FA3FF),
  Color(0xFF8B7CFF),
  Color(0xFF35C4B5),
  Color(0xFFE06C9F),
  Color(0xFF6FB07F),
  Color(0xFF7FB7D9),
];

String _gdHm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

DateTime _gdRoundNow() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, n.hour, n.minute - n.minute % 15);
}

String _gdDateLabel(DateTime d) {
  const trDays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  const trMon = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
  ];
  const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const enMon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final days = isEn ? enDays : trDays;
  final mon = isEn ? enMon : trMon;
  return '${days[d.weekday - 1]}, ${d.day} ${mon[d.month - 1]}';
}

Map<String, String>? _gdPreviewHeaders() {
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

// Aynı anda en fazla 4 EPG isteği; ekrandan çıkan satırların isteği atlanır.
int _gdEpgActive = 0;
final List<Completer<void>> _gdEpgWaiters = [];

// Satır başına EPG sonucu kısa süre önbellekte tutulur: tam ekrandan dönünce ya da liste
// kaydırılınca aynı kanallar için ana isolate'ta tekrar senkron SQLite okuması yapılmaz.
final Map<String, ({List<Programme> l, DateTime t})> _gdEpgCache = {};

Future<List<Programme>> _gdEpgLimited(Channel c, bool Function() alive,
    {bool fresh = false}) async {
  if (!fresh) {
    final h = _gdEpgCache[c.url];
    if (h != null && DateTime.now().difference(h.t).inSeconds < 90) return h.l;
  }
  while (_gdEpgActive >= 4) {
    final w = Completer<void>();
    _gdEpgWaiters.add(w);
    await w.future;
  }
  _gdEpgActive++;
  try {
    if (!alive()) return const <Programme>[];
    final l = await EpgService.forChannel(c);
    if (_gdEpgCache.length > 400) _gdEpgCache.clear();
    _gdEpgCache[c.url] = (l: l, t: DateTime.now());
    return l;
  } finally {
    _gdEpgActive--;
    if (_gdEpgWaiters.isNotEmpty) _gdEpgWaiters.removeAt(0).complete();
  }
}

class LiveGuideView extends StatefulWidget {
  const LiveGuideView({super.key});
  @override
  State<LiveGuideView> createState() => _LiveGuideViewState();
}

class _LiveGuideViewState extends State<LiveGuideView> {
  String? _group = '__recent'; // '__fav', '__recent' veya kategori adı (Tümü yok; Son İzlenenler ile açılır)
  DateTime _t0 = _gdRoundNow();
  Channel? _shown; // üzerinde durulan kanal (program ayrıntısı)
  Channel? _prev; // küçük ekranda oynayan kanal
  bool _full = false; // tam ekran açıkken küçük ekran çizilmez
  Future<List<Programme>> _panelF = Future.value(const <Programme>[]);
  PEngine? _eng; // küçük ekranın oynatıcısı (Media3)
  Timer? _tPanel;
  Timer? _infoT;
  String _info = ''; // yayından okunan gerçek teknik bilgi
  String _ck = '';
  List<Channel> _cl = const [];
  final ScrollController _sc = ScrollController(); // kanal listesi
  // Sağ panel ayrı yenilenir: kanal üzerinde gezerken liste ve kategoriler yeniden çizilmez.
  final ValueNotifier<int> _panelRev = ValueNotifier<int>(0);
  // AFK: bir kanal satırında 10 sn hiçbir tuşa basılmazsa o kanal tam ekrana geçer.
  static const Duration _idleFull = Duration(seconds: 10);
  Timer? _idleT;
  String? _idleUrl; // şu an üzerinde durulan kanal satırı (yoksa null)
  bool _idleArmed = false; // kullanıcı en az bir tuşa bastı (açılışta kendiliğinden başlamaz)
  // Satırlara "şu kanala odaklan" demek için (tam ekrandan dönünce güncel kanal seçilsin).
  final ValueNotifier<String?> _focusUrl = ValueNotifier<String?>(null);

  bool get _previewOn => !app.b('guide_noprev');

  // AFK sayacını (yeniden) kurar: her etkileşimde ve küçük ekranda yeni yayın
  // başlayınca çağrılır. Böylece tam ekrandan dönüp başka kanala geçince de çalışır.
  void _armIdle() {
    if (!mounted || _full) return;
    _idleArmed = true;
    _idleT?.cancel();
    _idleT = Timer(_idleFull, () => _idleFire(_prev?.url ?? ''));
  }

  // Dokunmatik kullanımda tuş olayı gelmez: ekrana her dokunuş sayacı yeniler.
  void _onPointer(PointerEvent e) {
    if (e is PointerDownEvent || e is PointerUpEvent) _armIdle();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    EpgService.ready.addListener(_onEpgReady);
  }

  // Rehber veritabanına yeni veri girdi: üzerinde durulan kanalın ayrıntısını tazele.
  void _onEpgReady() {
    final c = _shown;
    if (!mounted || c == null) return;
    _panelF = EpgService.forChannel(c);
    _panelRev.value++;
  }

  @override
  void dispose() {
    EpgService.ready.removeListener(_onEpgReady);
    WidgetsBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _tPanel?.cancel();
    _infoT?.cancel();
    _eng?.dispose();
    EpgService.previewActive = false;
    _idleT?.cancel();
    _sc.dispose();
    _focusUrl.dispose();
    _panelRev.dispose();
    super.dispose();
  }

  // Tam ekrandan dönünce: en son izlenen kanalı listede bul, ortaya kaydır ve seç.
  void _focusPlayed() {
    if (!mounted) return;
    // Son oynatılan kanal: oynatıcının eşzamanlı kaydı (app.recent 6 sn gecikmeli, bayat kalıyordu
    // ve seçici başka satıra kayıyordu).
    final url = PlayerPage.lastUrl ?? (app.recent.isEmpty ? null : app.recent.first);
    if (url == null) {
      setState(() {});
      return;
    }
    final l = _channels();
    final i = l.indexWhere((c) => c.url == url);
    if (i < 0) {
      setState(() {});
      return;
    }
    final c = l[i];
    _idleArmed = false; // dönüşte kendiliğinden tekrar tam ekrana geçme; bir tuşa basınca başlar
    _idleT?.cancel();
    _tPanel?.cancel();
    setState(() {
      _shown = c;
      _panelF = EpgService.forChannel(c);
    });
    if (_sc.hasClients) {
      final vp = _sc.position.viewportDimension;
      final top = i * 62.0;
      final cur = _sc.offset;
      // Satır zaten görünüyorsa kaydırma yok: tüm satırlar yeniden kurulup EPG sorgulamaz.
      if (top < cur || top + 62 > cur + vp) {
        final off = (top - vp / 2 + 31)
            .clamp(0.0, _sc.position.maxScrollExtent)
            .toDouble();
        _sc.jumpTo(off);
      }
    }
    // Sayfa geçiş animasyonu bitince odağı ver (aksi halde eski satıra geri döner).
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _focusUrl.value = null;
      _focusUrl.value = url;
    });
  }

  List<Channel> _channels() {
    final sort = app.s('sort_live', 'default');
    final key =
        '$_group|$sort|${app.rev}|${app.favorites.length}|${app.recent.length}';
    if (key == _ck) return _cl;
    List<Channel> l;
    if (_group == '__fav') {
      l = app.channels
          .where((c) => c.kind == Kind.live && app.isFav(c.url))
          .toList();
    } else if (_group == '__recent') {
      final idx = {
        for (int i = 0; i < app.recent.length; i++) app.recent[i]: i
      };
      l = app.channels
          .where((c) => c.kind == Kind.live && idx.containsKey(c.url))
          .toList();
      l.sort((a, b) => idx[a.url]!.compareTo(idx[b.url]!));
    } else {
      l = app.sortedGroup(Kind.live, _group, sort);
    }
    _ck = key;
    _cl = l;
    return l;
  }

  // Kanalın üzerinde gezerken sağ panel (program bilgisi) gecikmeli güncellenir.
  void _onRowBlur() {
    _idleT?.cancel();
    _idleUrl = null;
  }

  void _startIdle(Channel c) {
    _idleT?.cancel();
    _idleUrl = c.url;
    if (!_idleArmed || _full) return;
    _idleT = Timer(_idleFull, () => _idleFire(c.url));
  }

  // AFK süresi dolunca yalnızca küçük ekranda yayını olan kanal tam ekrana geçer
  // (seçili satır değil). Küçük ekranda yayın yoksa hiçbir şey yapmaz.
  void _idleFire(String url) {
    if (!mounted || _full || !_idleArmed) return;
    if (ModalRoute.of(context)?.isCurrent == false) return; // üstte pencere/sayfa var
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    if (app.s('ext_player', 'internal') != 'internal') return;
    final p = _prev;
    final e = _eng;
    if (!_previewOn || p == null || e == null) return;
    if (!e.playing && !e.buffering) return;
    var l = _channels();
    var i = l.indexWhere((c) => c.url == p.url);
    if (i < 0) {
      // Oynayan kanal şu an görünen grupta değilse tüm canlı kanallardan aç.
      l = app.channels.where((c) => c.kind == Kind.live).toList();
      i = l.indexWhere((c) => c.url == p.url);
      if (i < 0) return;
    }
    _idleArmed = false; // tam ekrandan dönünce tekrar tekrar açılmasın
    _goFull(l, i);
  }

  void _onRowFocus(Channel c) {
    _startIdle(c);
    _tPanel?.cancel();
    _tPanel = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _shown = c;
      _panelF = EpgService.forChannel(c);
      _panelRev.value++;
    });
  }

  PEngine _makeEngine() => HybridEngine();

  Future<void> _startPreview(Channel c) async {
    try {
      _eng ??= _makeEngine();
      EpgService.previewActive = true;
      if (mounted) setState(() => _prev = c);
      _info = '';
      _armIdle();
      await _eng!.open(c.url, _gdPreviewHeaders() ?? const <String, String>{},
          live: true);
      _armIdle(); // yayın açıldıktan sonra 10 sn say
      _infoT?.cancel();
      _infoT = Timer.periodic(const Duration(seconds: 2), (_) => _readInfo());
      Future.delayed(const Duration(milliseconds: 1200), _readInfo);
    } catch (_) {}
  }

  // Yayından okunan GERÇEK bilgiler: çözünürlük, video kodeği, kare hızı, ses.
  Future<void> _readInfo() async {
    final eng = _eng;
    if (!mounted || eng == null || _prev == null || _full) return;
    final m = await eng.stats();
    if (m.isEmpty) return;
    final w = int.tryParse(m['w'] ?? '') ?? 0;
    final h = int.tryParse(m['h'] ?? '') ?? 0;
    if (h == 0) return;
    final vc = (m['vfmt'] ?? '').toLowerCase();
    var fps = double.tryParse(m['srcfps'] ?? '') ?? 0.0;
    if (fps <= 0) fps = double.tryParse(m['fps'] ?? '') ?? 0.0;
    final ac = (m['acodec'] ?? '').toLowerCase();
    final ch = int.tryParse(m['ach'] ?? '') ?? 0;
    final sr = int.tryParse(m['asr'] ?? '') ?? 0;

    const vNames = {
      'h264': 'H.264',
      'hevc': 'H.265',
      'mpeg2video': 'MPEG-2',
      'mpeg4': 'MPEG-4',
      'vp8': 'VP8',
      'vp9': 'VP9',
      'av1': 'AV1',
      'mpeg2': 'MPEG-2',
      'vc1': 'VC-1',
    };
    const aNames = {
      'aac': 'AAC',
      'ac3': 'AC3',
      'eac3': 'E-AC3',
      'mp2': 'MP2',
      'mp3': 'MP3',
      'opus': 'Opus',
      'dts': 'DTS',
      'vorbis': 'Vorbis',
      'flac': 'FLAC',
    };
    final q = h >= 2160 ? '4K' : (h >= 1080 ? 'FHD' : (h >= 720 ? 'HD' : 'SD'));
    final video = <String>['$q $w×$h'];
    if (vc.isNotEmpty) video.add(vNames[vc] ?? vc.toUpperCase());
    if (fps > 0) {
      final r = (fps * 100).round() / 100;
      video.add(
          '${(r - r.roundToDouble()).abs() < 0.01 ? r.round().toString() : r.toStringAsFixed(2)} fps');
    }
    final audio = <String>[];
    if (ac.isNotEmpty) audio.add(aNames[ac] ?? ac.toUpperCase());
    if (ch > 0) {
      audio.add(ch == 6 ? '5.1' : (ch == 8 ? '7.1' : (ch == 7 ? '6.1' : '$ch.0')));
    }
    if (sr > 0) {
      audio.add(sr % 1000 == 0
          ? '${sr ~/ 1000} kHz'
          : '${(sr / 1000).toStringAsFixed(1)} kHz');
    }
    final txt = audio.isEmpty
        ? video.join(' · ')
        : '${video.join(' · ')}, ${audio.join(' · ')}';
    if (mounted && txt != _info) setState(() => _info = txt);
  }

  // Alttaki kapatma tuşu: küçük ekrandaki yayını durdurur.
  Future<void> _closePreview() async {
    _infoT?.cancel();
    try {
      await _eng?.stop();
      EpgService.previewActive = false;
    } catch (_) {}
    if (mounted) {
      setState(() {
        _prev = null;
        _info = '';
      });
    }
  }

  // 1. basış: küçük ekranda oynat. Oynayan kanala 2. basış: tam ekran.
  Future<void> _select(List<Channel> list, int i) async {
    final c = list[i];
    if (app.s('ext_player', 'internal') != 'internal') {
      await openChannel(context, list, i);
      return;
    }
    if (!await checkChannelPin(context, c)) return;
    if (!mounted) return;
    // Dokunarak açılan kanalın bilgisi sağ panelde görünsün (üstteki satır seçili kalmasın).
    _tPanel?.cancel();
    setState(() {
      _shown = c;
      _panelF = EpgService.forChannel(c);
    });
    if (!_previewOn || _prev?.url == c.url) {
      await _goFull(list, i);
    } else {
      await _startPreview(c);
    }
  }

  Future<void> _goFull(List<Channel> list, int i) async {
    final c = list[i];
    if (_previewOn && _eng != null && _prev?.url == c.url) {
      // Küçük ekranın oynatıcısı aynen tam ekrana taşınır: yeniden bağlanma ve siyah ekran olmaz.
      setState(() => _full = true);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerPage(
            channels: list,
            index: i,
            sharedEngine: _eng,
            alreadyPlaying: true,
          ),
        ),
      );
      if (!mounted) return;
      _syncFromPlayer();
      _full = false; // tek setState: _focusPlayed içinde (üç ayrı yeniden çizim yoktu)
      _focusPlayed();
      // Tam ekran oynatıcı yayını durdurduysa önizlemeyi yenile.
      final e = _eng;
      final p = _prev;
      if (e != null && p != null && !e.playing && !e.buffering) _startPreview(p);
    } else {
      // Önizleme kapalıyken ya da başka kanalken: ayrı oynatıcı.
      try {
        await _eng?.stop();
      EpgService.previewActive = false;
      } catch (_) {}
      if (mounted) setState(() => _prev = null);
      if (!mounted) return;
      await openChannel(context, list, i);
      _focusPlayed();
    }
  }

  // Tam ekranda kanal değiştirildiyse küçük ekran da onu göstersin.
  void _syncFromPlayer() {
    final uri = _eng?.currentUrl;
    if (uri == null) return;
    for (final c in app.channels) {
      if (c.url == uri) {
        _prev = c;
        _shown = c;
        _panelF = EpgService.forChannel(c);
        return;
      }
    }
  }

  void _shift(int hours) =>
      setState(() => _t0 = _t0.add(Duration(hours: hours)));

  // ------------------------------------------------------------- sol: kategoriler

  // Kategori listesinin üstündeki arama / gizleme butonları.
  Future<void> _searchCats() async {
    // Arama sayfası video yüzeyini durdurur; küçük ekrandaki yayını önce kapat.
    await _closePreview();
    if (!mounted) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => ItemsPage(kind: Kind.live, searchFirst: true)));
  }

  Future<void> _hideCats() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                CategoryPickerPage(title: 'Kategorileri gizle', kind: Kind.live)));
    if (!mounted) return;
    // Seçili kategori gizlendiyse Son İzlenenler'e dön.
    final g = _group;
    if (g != null &&
        g != '__fav' &&
        g != '__recent' &&
        !app.categories(Kind.live).any((c) => c.name == g)) {
      setState(() => _group = '__recent');
    }
  }

  Widget _catTools() {
    Widget btn(IconData icon, String tip, VoidCallback fn) => IconButton(
          tooltip: tip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
          focusColor: _gdAmber.withOpacity(0.35),
          icon: Icon(icon, size: 22),
          onPressed: fn,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
      child: Row(
        children: [
          btn(Icons.search, tr('Kategorilerde ara'), _searchCats),
          btn(Icons.visibility_off_outlined, tr('Kategorileri gizle / göster'),
              _hideCats),
        ],
      ),
    );
  }

  Widget _cats(double w) {
    final cats = app.categories(Kind.live);
    return SizedBox(
      width: w,
      child: Column(
        children: [
          _catTools(),
          Expanded(child: _catList(cats)),
        ],
      ),
    );
  }

  Widget _catList(List<CatInfo> cats) {
    {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
        itemCount: cats.length + 2,
        itemBuilder: (context, i) {
          String? key;
          String label;
          int? count;
          CatInfo? cat;
          if (i == 0) {
            key = '__fav';
            label = 'Favoriler';
          } else if (i == 1) {
            key = '__recent';
            label = 'Son İzlenenler';
          } else {
            cat = cats[i - 2];
            key = cat.name;
            label = cat.name;
          }
          final sel = _group == key;
          final CatInfo? c2 = cat;
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: LongSelect(
              onTap: () => setState(() => _group = key),
              onLong: c2 == null
                  ? null
                  : () => CategoriesView(kind: Kind.live)._menu(context, c2),
              child: _GCat(
                label: label,
                count: count,
                selected: sel,
                onTap: () => setState(() => _group = key),
              ),
            ),
          );
        },
      );
    }
  }

  // ------------------------------------------------------------- orta: çizelge

  Widget _timeAxis(double tlW) {
    final mins = _gdMin(tlW);
    final ppm = tlW / mins;
    final step = ppm * 30 >= 56 ? 30 : 60;
    // Etiketler her zaman tam saat / buçuk üzerinde olsun.
    final off = (step - _t0.minute % step) % step;
    return SizedBox(
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int m = off; m < mins; m += step)
            Positioned(
              left: m * ppm,
              top: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_gdHm(_t0.add(Duration(minutes: m))),
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white60)),
                  Container(width: 1, height: 6, color: Colors.white24),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: _gdBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kanal Rehberi',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text(_gdDateLabel(_t0),
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
          _GPill('<< 1 Saat', () => _shift(-1)),
          const SizedBox(width: 6),
          _GPill('Şimdi', () => setState(() => _t0 = _gdRoundNow())),
          const SizedBox(width: 6),
          _GPill('1 Saat >>', () => _shift(1)),
        ],
      ),
    );
  }

  Widget _grid(List<Channel> l, double colW) {
    return LayoutBuilder(builder: (context, box) {
      final tlW = box.maxWidth - colW - 4;
      final now = DateTime.now();
      final nowMin = now.difference(_t0).inSeconds / 60.0;
      final mins = _gdMin(tlW);
      final lineX = colW + 2 + nowMin * (tlW / mins);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              Row(
                children: [
                  SizedBox(width: colW + 2),
                  Expanded(child: _timeAxis(tlW)),
                ],
              ),
              Expanded(
                child: l.isEmpty
                    ? Center(
                        child: Text(
                            (app.softLoading || app.loading) ? 'Liste yükleniyor…' : 'İçerik bulunamadı',
                            style: const TextStyle(color: Colors.white54)))
                    : ListView.builder(
                        controller: _sc,
                        itemExtent: 62,
                        itemCount: l.length,
                        itemBuilder: (context, i) => _GuideRow(
                          key: ValueKey(l[i].url),
                          channel: l[i],
                          number: i + 1,
                          t0: _t0,
                          minutes: mins,
                          colW: colW,
                          playing: _prev?.url == l[i].url,
                          autofocus: i == 0,
                          focusUrl: _focusUrl,
                          onFocus: _onRowFocus,
                          onBlur: _onRowBlur,
                          onOpen: () => _select(l, i),
                        ),
                      ),
              ),
            ],
          ),
          if (nowMin >= 0 && nowMin <= mins) ...[
            Positioned(
              left: lineX - 1,
              top: 22,
              bottom: 0,
              width: 2,
              child: IgnorePointer(child: ColoredBox(color: _gdAmber)),
            ),
            Positioned(
              left: lineX - 22,
              top: 0,
              child: IgnorePointer(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _gdAmber,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_gdHm(now),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: kOnAccent)),
                ),
              ),
            ),
          ],
        ],
      );
    });
  }

  // ------------------------------------------------------------- sağ: panel

  Widget _tech() {
    if (_prev == null || _info.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(_info,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5, color: Colors.white60)),
    );
  }

  Widget _screen() {
    final pl = _eng;
    final playing = pl != null && _prev != null && !_full;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.black,
          child: playing
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    // Ağır 4K yayında önizleme de gerçek video yüzeyine çizilir (tünelli).
                    pl!.buildVideo(fit: BoxFit.contain, live: true, underlay: true),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: StreamBuilder<bool>(
                            stream: pl!.bufferingStream,
                            initialData: pl.buffering,
                            builder: (context, s) => (s.data ?? false)
                                ? const SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5))
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC000000)],
                          ),
                        ),
                        child: Text(_prev!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: _shown == null
                      ? const Icon(Icons.live_tv,
                          size: 36, color: Colors.white24)
                      : logoBox(_shown!.logo, 56),
                ),
        ),
      ),
    );
  }

  Widget _programme() {
    return FutureBuilder<List<Programme>>(
      key: ValueKey(_shown?.url ?? ''),
      future: _panelF,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final now = DateTime.now();
        final all = [...(s.data ?? const <Programme>[])]
          ..sort((a, b) => a.start.compareTo(b.start));
        Programme? cur;
        for (final p in all) {
          if (!p.start.isAfter(now) && p.stop.isAfter(now)) cur = p;
        }
        final next = all.where((p) => p.start.isAfter(now)).toList();
        final Programme? nx = next.isEmpty ? null : next.first;
        if (cur == null && nx == null) {
          return const Align(
            alignment: Alignment.topLeft,
            child: Text('Program bilgisi yok',
                style: TextStyle(color: Colors.white54)),
          );
        }
        final head = cur ?? nx!;
        final isNow = cur != null;
        final total = head.stop.difference(head.start).inSeconds;
        final done = now.difference(head.start).inSeconds;
        final left = head.stop.difference(now).inMinutes;
        return LayoutBuilder(builder: (context, box) {
        final big = box.maxHeight >= 190; // TV: büyük yazı, telefon: sıkışık
        return ClipRect(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  isNow
                      ? 'ŞİMDİ  •  ${_gdHm(head.start)} – ${_gdHm(head.stop)}  •  $left dk'
                      : 'SIRADAKİ  •  ${_gdHm(head.start)} – ${_gdHm(head.stop)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: big ? 13 : 11,
                      fontWeight: FontWeight.bold,
                      color: isNow ? _gdAmber : Colors.white54)),
              const SizedBox(height: 3),
              Text(head.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: big ? 22 : 16,
                      fontWeight: FontWeight.bold,
                      height: 1.15)),
              if (isNow) ...[
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: total > 0
                        ? (done / total).clamp(0.0, 1.0).toDouble()
                        : 0.0,
                    minHeight: big ? 4 : 3,
                    color: _gdAmber,
                    backgroundColor: Colors.white12,
                  ),
                ),
              ],
              if (isNow && nx != null) ...[
                const SizedBox(height: 5),
                Text('Sıradaki: ${_gdHm(nx.start)}  ${nx.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: big ? 14 : 12, color: Colors.white60)),
              ],
              if (head.desc.isNotEmpty)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 5, bottom: _prev != null ? 48 : 0),
                    child: _FitText(
                        head.desc,
                        TextStyle(
                            fontSize: big ? 14 : 12,
                            color: Colors.white70,
                            height: 1.25)),
                  ),
                ),
            ],
          ),
        );
        });
      },
    );
  }

  Widget _panel(double w) {
    final c = _shown;
    return SizedBox(
      width: w,
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _gdBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _screen(),
            _tech(),
            if (c != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _tint(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: logoBox(c.logo, 32),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(child: _programme()),
            ] else
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                        'Önizleme için Tamam, tam ekran için tekrar Tamam',
                        style: TextStyle(fontSize: 12, color: Colors.white38)),
                  ),
                ),
              ),
          ],
            ),
            // Kapatma tuşu eski yerinde (sağ alt köşe); program bilgisi altında kalmasın diye üstte durur.
            if (_prev != null)
              Positioned(
                right: 0,
                bottom: 0,
                child: _GPower(onTap: _closePreview),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Her tuş basışı AFK sayacını yeniden başlatır (odak değişimi satırda zaten başlatır).
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, e) {
        if (e is KeyDownEvent) {
          _armIdle();
        }
        return KeyEventResult.ignored;
      },
      child: ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final l = _channels();
        return LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 900;
          final catW = math.min(narrow ? 150.0 : 210.0, box.maxWidth * 0.2);
          final panW = math.min(320.0, box.maxWidth * 0.3);
          final colW = narrow ? 128.0 : 170.0;
          return Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
            child: Row(
              children: [
                _cats(catW),
                Expanded(child: _grid(l, colW)),
                // RepaintBoundary yok: video deliği alttaki zemini de silebilmeli.
                ValueListenableBuilder<int>(
                  valueListenable: _panelRev,
                  builder: (_, __, ___) => _panel(panW),
                ),
              ],
            ),
          );
        });
      },
    ),
    );
  }
}

// ---------------------------------------------------------------- parçalar

class _GCat extends StatefulWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;
  const _GCat({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  @override
  State<_GCat> createState() => _GCatState();
}

class _GCatState extends State<_GCat> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return Container(
      decoration: BoxDecoration(
        color: sel ? _gdSel : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: _f ? _gdAmber : Colors.transparent, width: _f ? 2.5 : 0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 20,
                  color: sel ? _gdAmber : Colors.transparent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold)),
                ),
                if (widget.count != null)
                  Text(kfmt(widget.count!),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GPill extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _GPill(this.label, this.onTap);
  @override
  State<_GPill> createState() => _GPillState();
}

class _GPillState extends State<_GPill> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: _tint(0.13),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: _f ? _gdAmber : Colors.transparent, width: _f ? 2.5 : 0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(widget.label, style: const TextStyle(fontSize: 12)),
          ),
        ),
      ),
    );
  }
}

class _GuideRow extends StatefulWidget {
  final Channel channel;
  final int number;
  final DateTime t0;
  final int minutes;
  final double colW;
  final bool playing;
  final bool autofocus;
  final ValueNotifier<String?> focusUrl;
  final ValueChanged<Channel> onFocus;
  final VoidCallback onBlur;
  final VoidCallback onOpen;
  const _GuideRow({
    super.key,
    required this.channel,
    required this.number,
    required this.t0,
    required this.minutes,
    required this.colW,
    required this.playing,
    required this.autofocus,
    required this.focusUrl,
    required this.onFocus,
    required this.onBlur,
    required this.onOpen,
  });
  @override
  State<_GuideRow> createState() => _GuideRowState();
}

class _GuideRowState extends State<_GuideRow> {
  bool _f = false;
  bool _dead = false;
  final FocusNode _fn = FocusNode();
  List<Programme>? _eps; // null = yükleniyor

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 250), _load);
    EpgService.ready.addListener(_onEpgReady);
    widget.focusUrl.addListener(_checkFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFocus());
  }

  // Dışarıdan "bu kanala odaklan" isteği geldiyse odağı al.
  void _checkFocus() {
    if (!mounted || widget.focusUrl.value != widget.channel.url) return;
    widget.focusUrl.value = null;
    _fn.requestFocus();
  }

  Future<void> _load({bool fresh = false}) async {
    if (_dead) return;
    final l = await _gdEpgLimited(widget.channel, () => !_dead, fresh: fresh);
    if (!_dead && mounted) setState(() => _eps = l);
  }

  // Rehber (XMLTV) veritabanına yazıldı: bilgisi boş kalmış satırlar yeniden sorulur.
  void _onEpgReady() {
    if (_dead || !mounted) return;
    if (_eps != null) _load(fresh: true); // veri/saat düzeltmesi değişmiş olabilir
  }

  @override
  void dispose() {
    EpgService.ready.removeListener(_onEpgReady);
    _dead = true;
    widget.focusUrl.removeListener(_checkFocus);
    _fn.dispose();
    super.dispose();
  }

  Widget _blocks() {
    final eps = _eps;
    if (eps == null) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final mins = widget.minutes;
      final ppm = w / mins;
      final t0 = widget.t0;
      final t1 = t0.add(Duration(minutes: mins));
      final now = DateTime.now();
      final sorted = [...eps]..sort((a, b) => a.start.compareTo(b.start));
      final kids = <Widget>[];
      var lastEnd = 0.0; // önceki hücrenin bittiği yer (px): üst üste binmeyi engeller
      var overlap = false;
      for (final p in sorted) {
        if (!p.stop.isAfter(t0) || !p.start.isBefore(t1)) continue;
        overlap = true;
        var s = p.start.isBefore(t0)
            ? 0.0
            : p.start.difference(t0).inSeconds / 60.0 * ppm;
        final e = p.stop.isAfter(t1)
            ? w
            : p.stop.difference(t0).inSeconds / 60.0 * ppm;
        if (e <= lastEnd) continue; // tamamen başka programın içinde kalıyor
        if (s < lastEnd) s = lastEnd;
        final bw = e - s - 3;
        lastEnd = e;
        final cur = !p.start.isAfter(now) && p.stop.isAfter(now);
        if (bw < 56) continue; // dar hücre: hiç gösterilmez (yazı sığmaz)
        final hi = cur && _f; // odaktaki satırın şimdiki programı dolu renk
        final total = p.stop.difference(p.start).inSeconds;
        final double prog = cur && total > 0
            ? (now.difference(p.start).inSeconds / total).clamp(0.0, 1.0).toDouble()
            : 0.0;
        final edge = _gdEdges[stableHash(p.title) % _gdEdges.length];
        kids.add(Positioned(
          left: s,
          width: bw,
          top: 6,
          bottom: 6,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            clipBehavior: Clip.hardEdge,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: hi ? _gdAmber : _gdBlock),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(color: edge),
                ),
                Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 3, 6, 5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: hi ? kOnAccent : Colors.white)),
                          if (bw >= 96)
                            Text('${_gdHm(p.start)} - ${_gdHm(p.stop)}',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: hi ? kOnAccent : Colors.white54)),
                        ],
                      ),
                    ),
                  ),
                if (cur) ...[
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: ColoredBox(color: Color(0x33FFFFFF)),
                  ),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    width: bw * prog,
                    height: 3,
                    child: ColoredBox(color: hi ? kOnAccent : _gdAmber),
                  ),
                ],
              ],
            ),
          ),
        ));
      }
      if (kids.isEmpty && overlap) return const SizedBox.shrink();
      if (kids.isEmpty) {
        return const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 8),
            child: Text('Bilgi Yok',
                style: TextStyle(fontSize: 12, color: Colors.white38)),
          ),
        );
      }
      return Stack(children: kids);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.channel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Container(
        decoration: BoxDecoration(
          // İzlenen kanal: satır zemini vurgu renginden belirgin şekilde tonlanır;
          // odak (kumanda seçicisi) ise dolu kanal hücresi + kalın çerçeve ile ayrışır.
          color: widget.playing && !_f
              ? Color.alphaBlend(_gdAmber.withOpacity(0.18), _gdRow)
              : _gdRow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _f
                ? _gdAmber
                : (widget.playing ? _gdAmber.withOpacity(0.85) : Colors.transparent),
            width: _f ? 3 : (widget.playing ? 2.5 : 0),
          ),
          boxShadow: _f
              ? [BoxShadow(color: _gdAmber.withOpacity(0.45), blurRadius: 14)]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            focusNode: _fn,
            borderRadius: BorderRadius.circular(16),
            onFocusChange: (v) {
              setState(() => _f = v);
              if (v) {
                widget.onFocus(c);
              } else {
                widget.onBlur();
              }
            },
            onTap: () {
              _fn.requestFocus(); // dokunulan satır seçili olsun
              widget.onOpen();
            },
            child: Row(
              children: [
                SizedBox(
                  width: widget.colW,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 2, 5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: _f ? _gdAmber : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 26,
                            child: Text(
                                widget.number.toString().padLeft(3, '0'),
                                style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        _f ? kOnAccent.withOpacity(0.7) : Colors.white38)),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _tint(0.05),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: logoBox(c.logo, 28),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (widget.playing)
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Icon(Icons.play_circle_fill_rounded,
                                  size: 18, color: _f ? kOnAccent : _gdAmber),
                            ),
                          Expanded(
                            child: Text(c.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: _f
                                        ? kOnAccent
                                        : (widget.playing
                                            ? _gdAmber
                                            : Colors.white))),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(child: _blocks()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Alttaki kapatma (güç) tuşu
class _GPower extends StatefulWidget {
  final VoidCallback onTap;
  const _GPower({required this.onTap});
  @override
  State<_GPower> createState() => _GPowerState();
}

class _GPowerState extends State<_GPower> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _f ? _gdAmber : _tint(0.13),
        border: Border.all(
            color: _f ? Colors.white : Colors.white12, width: _f ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.all(9),
            child: Icon(Icons.power_settings_new,
                size: 24, color: _f ? kOnAccent : null),
          ),
        ),
      ),
    );
  }
}

// Verilen yüksekliğe sığan kadar satır gösterir (taşma yerine "…" ile keser).
class _FitText extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _FitText(this.text, this.style);
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final lh = (style.fontSize ?? 13) * (style.height ?? 1.2);
      final lines = box.maxHeight.isFinite ? (box.maxHeight / lh).floor() : 6;
      if (lines < 1) return const SizedBox.shrink();
      return Text(text,
          maxLines: lines, overflow: TextOverflow.ellipsis, style: style);
    });
  }
}
