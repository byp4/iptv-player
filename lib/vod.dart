part of 'main.dart';

// ======================================================================
//  TiviMate tarzı FİLM / DİZİ ekranı (tüm temalarda aynı)
//
//  * Tam ekran arka plan görseli (backdrop) + sol tarafta başlık, puan, yıl,
//    süre, tür, oyuncular, yönetmen, konu.
//  * Altta 7 sütunlu afiş ızgarası; odak hangi afişteyse üst bilgi onunla değişir.
//  * Afişe basınca detay sayfası SOLUK geçişle açılır: üst bölüm birebir aynı
//    kalır, sadece afiş ızgarası yerine düğmeler gelir; aşağı kaydırınca
//    oyuncular / bölümler / benzer içerikler / bilgiler görünür.
//  * Renkler temadan bağımsızdır (turuncu vurgu): her temada aynı görünür.
// ======================================================================

const kVodOrange = Color(0xFFFF6A1F);
const kVodRed = Color(0xFFE8502F);
const kVodSlate = Color(0xFF10171C);



double _vu(BuildContext c) =>
    (MediaQuery.sizeOf(c).height / 540).clamp(0.6, 2.4).toDouble();

Route<T> vodRoute<T>(WidgetBuilder b) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 160),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (c, _, __) => b(c),
      transitionsBuilder: (c, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    );

// ------------------------------------------------------------ BİLGİ ÖNBELLEĞİ
// Panel bilgisi hemen, eksik alanlar (konu/oyuncu/arka plan) IMDb kaynaklarından
// ardından gelir. Aynı bilgi liste ekranı ile detay ekranı arasında paylaşılır:
// detay açılınca metin zaten hazırdır.

final Map<String, Map<String, dynamic>> _vodInfo = {};

// Tüm kaynaklar (panel + IMDb/Cinemeta) tamamlandı mı? Tamamlanmadan afiş yedek
// görseli gösterilmez: önce yarım afiş, sonra tam arka plan gelme sorunu biter.
bool vodSettled(Channel c) =>
    c.kind == Kind.live || _vodInfo.containsKey(_ageKey(c));

Map<String, dynamic> vodInfoSync(Channel c) {
  if (c.kind == Kind.live) return <String, dynamic>{};
  final k = _ageKey(c);
  return _vodInfo[k] ?? _panelCache[k] ?? <String, dynamic>{};
}

Future<void> vodLoadInfo(Channel c, void Function(Map<String, dynamic>) cb,
    {bool high = false}) async {
  if (c.kind == Kind.live) return;
  final k = _ageKey(c);
  final hit = _vodInfo[k];
  if (hit != null) {
    cb(hit);
    return;
  }
  var info = <String, dynamic>{};
  try {
    info = await _panelInfo(c, high: high);
  } catch (_) {}
  cb(info);
  try {
    final m = await withExtraInfo(c, info);
    if (!identical(m, info)) {
      info = m;
      cb(m);
    }
  } catch (_) {}
  if (_vodInfo.length > 600) _vodInfo.remove(_vodInfo.keys.first);
  _vodInfo[k] = info;
  cb(info); // son durum: yedek görsel artık gösterilebilir
}

String vodBackdropUrl(Map<String, dynamic> info) {
  final b = _ms(info, ['backdrop_path', 'backdrop']);
  return b.startsWith('http') ? b : '';
}

ImageProvider vodBackdropImage(String url) =>
    ResizeImage(NetworkImage(url), width: 1280);

String _vodDur(String raw) {
  final s = _fmtDur(raw); // "1h 38m" / "45m"
  if (s.isEmpty || isEn) return s;
  return s.replaceAll('h', 'sa').replaceAll('m', 'dk');
}

String _vodYear(Channel it, Map<String, dynamic> info) {
  final m = RegExp(r'((?:19|20)\d{2})').firstMatch(
      _ms(info, ['releasedate', 'releaseDate', 'release_date', 'year']));
  if (m != null) return m.group(1)!;
  final n = RegExp(r'((?:19|20)\d{2})').allMatches(it.name).toList();
  return n.isEmpty ? '' : n.last.group(1)!;
}

// ------------------------------------------------------------------ ARKA PLAN

// Geniş arka plan görseli olmayan filmlerde: afiş tüm ekranı kaplar (yumuşak, büyütülmüş),
// üstünde sağda net afiş durur. Eskiden sadece sağ yarıda afiş vardı.
Widget _vodPosterFallback(String? p) {
  const none = SizedBox.shrink();
  if (p == null || !p.startsWith('http')) {
    return const ColoredBox(color: Color(0xFF141C22));
  }
  // İki katman aynı cacheWidth'i kullanır: görsel bir kez indirilip çözülür.
  return Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Color(0xFF141C22)),
      Image.network(p,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.35),
          cacheWidth: 600,
          frameBuilder: _fadeFrame,
          errorBuilder: (_, __, ___) => none),
      const ColoredBox(color: Color(0x33000000)),
      Align(
        alignment: Alignment.centerRight,
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: Image.network(p,
              fit: BoxFit.cover,
              cacheWidth: 600,
              frameBuilder: _fadeFrame,
              errorBuilder: (_, __, ___) => none),
        ),
      ),
    ],
  );
}

class VodBackdrop extends StatelessWidget {
  final Channel item;
  final Map<String, dynamic> info;
  final bool detail;
  final bool settled;
  const VodBackdrop(
      {super.key,
      required this.item,
      required this.info,
      this.detail = false,
      this.settled = true});

  @override
  Widget build(BuildContext context) {
    final bd = vodBackdropUrl(info);
    final pimg = _ms(info, ['movie_image', 'cover_big', 'cover']);
    final String? poster = pimg.startsWith('http') ? pimg : item.logo;
    final Widget img = bd.isNotEmpty
        ? Image(
            key: ValueKey('bd$bd'),
            image: vodBackdropImage(bd),
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            frameBuilder: _fadeFrame,
            errorBuilder: (_, __, ___) => _vodPosterFallback(poster))
        : (!settled
            ? const ColoredBox(key: ValueKey('wait'), color: kVodSlate)
            : KeyedSubtree(
                key: ValueKey('p${poster ?? ''}'),
                child: _vodPosterFallback(poster)));
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: kVodSlate),
        RepaintBoundary(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            layoutBuilder: (cur, prev) => Stack(
              fit: StackFit.expand,
              children: [...prev, if (cur != null) cur],
            ),
            child: img,
          ),
        ),
        // Soldan sağa: yazıların okunması için koyu geçiş.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: [0.0, 0.34, 0.66],
              colors: [Color(0xF2080C0F), Color(0xB3080C0F), Color(0x00080C0F)],
            ),
          ),
        ),
        // Üstten hafif gölge.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.2],
              colors: [Color(0x66000000), Color(0x00000000)],
            ),
          ),
        ),
        // Alttan koyulaşma (listede daha koyu, detayda daha hafif).
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: detail ? const [0.45, 0.75, 1.0] : const [0.42, 0.62, 1.0],
              colors: detail
                  ? const [Color(0x00101A20), Color(0x66101A20), Color(0xCC16222A)]
                  : const [Color(0x00080C0F), Color(0xCC080C0F), Color(0xFA05080A)],
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- ÜST BİLGİ BLOĞU

class VodInfoBlock extends StatelessWidget {
  final Channel item;
  final Map<String, dynamic> info;
  const VodInfoBlock({super.key, required this.item, required this.info});

  @override
  Widget build(BuildContext context) {
    final u = _vu(context);
    var rate = _fmtRate(_ms(info, ['rating']));
    if (rate.isEmpty && ratingCached(item) > 0) {
      rate = _fmtRate(ratingCached(item).toStringAsFixed(1));
    }
    final year = _vodYear(item, info);
    final dur = _vodDur(_ms(info, ['duration', 'episode_run_time']));
    final genre = _ms(info, ['genre']);
    final cast = _ms(info, ['cast', 'actors']);
    final dir = _ms(info, ['director']);
    final plot = _ms(info, ['plot', 'description']);
    final meta = [
      if (year.isNotEmpty) year,
      if (dur.isNotEmpty) dur,
      if (genre.isNotEmpty) genre,
    ].join(' • ');
    final lab = TextStyle(fontSize: 12.5 * u, color: Colors.white60);
    final val = TextStyle(fontSize: 12.5 * u, color: Colors.white);
    const sh = [Shadow(blurRadius: 8, color: Colors.black87)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        fm.Text(item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 22 * u,
                fontWeight: FontWeight.w600,
                height: 1.12,
                color: Colors.white,
                shadows: sh)),
        SizedBox(height: 9 * u),
        Row(
          children: [
            if (rate.isNotEmpty)
              Container(
                margin: EdgeInsets.only(right: 9 * u),
                padding: EdgeInsets.symmetric(horizontal: 5 * u, vertical: 1.5 * u),
                decoration: BoxDecoration(
                  color: const Color(0xDDDDE1E4),
                  borderRadius: BorderRadius.circular(3 * u),
                ),
                child: fm.Text(rate,
                    style: TextStyle(
                        fontSize: 10.5 * u,
                        color: const Color(0xFF50565B),
                        fontWeight: FontWeight.w500)),
              ),
            Flexible(
              child: fm.Text(meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13 * u,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                      shadows: sh)),
            ),
          ],
        ),
        SizedBox(height: 9 * u),
        if (cast.isNotEmpty)
          fm.Text.rich(
            TextSpan(children: [
              TextSpan(text: '${tr('Oyuncular')}:  ', style: lab),
              TextSpan(text: cast, style: val),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (dir.isNotEmpty) ...[
          SizedBox(height: 3 * u),
          fm.Text.rich(
            TextSpan(children: [
              TextSpan(text: '${tr('Yönetmen')}:  ', style: lab),
              TextSpan(text: dir, style: val),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (plot.isNotEmpty) ...[
          SizedBox(height: 9 * u),
          fm.Text(plot,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5 * u,
                  height: 1.3,
                  color: Colors.white,
                  shadows: sh)),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- AFİŞ KARTI

class VodPoster extends StatefulWidget {
  final Channel item;
  final VoidCallback onTap;
  final VoidCallback onFocus;
  final FocusNode? focusNode;
  final VoidCallback? onLeftEdge; // satırın ilk afişinde SOL tuşu: kategorilere dön
  // Yön tuşları ızgarada elle yürütülür; true dönerse tuş işlenmiş sayılır.
  final bool Function(LogicalKeyboardKey k)? onNav;
  const VodPoster({
    super.key,
    required this.item,
    required this.onTap,
    required this.onFocus,
    this.focusNode,
    this.onLeftEdge,
    this.onNav,
  });
  @override
  State<VodPoster> createState() => _VodPosterState();
}

class _VodPosterState extends State<VodPoster> {
  bool _f = false;
  double _rate = 0;
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    _loadRate();
  }

  @override
  void didUpdateWidget(VodPoster old) {
    super.didUpdateWidget(old);
    if (old.item.url != widget.item.url) _loadRate();
  }

  void _loadRate() {
    final c = widget.item;
    _rate = ratingCached(c);
    if (_rate > 0) return;
    Future.delayed(Duration(milliseconds: c.kind == Kind.series ? 0 : 100), () {
      if (!mounted || widget.item.url != c.url) return;
      ratingFor(c,
              imdb: true,
              bg: true,
              alive: () => mounted && widget.item.url == c.url)
          .then((v) {
        if (!mounted || widget.item.url != c.url) return;
        if (v > 0) {
          setState(() => _rate = v);
        } else if (_tries++ < 1) {
          Future.delayed(const Duration(seconds: 20), () {
            if (mounted && widget.item.url == c.url) _loadRate();
          });
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = _vu(context);
    final c = widget.item;
    final rate = c.rating > 0 ? c.rating : _rate;
    final r = BorderRadius.circular(11 * u);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (n, e) {
        final k = e.logicalKey;
        final dir = k == LogicalKeyboardKey.arrowLeft ||
            k == LogicalKeyboardKey.arrowRight ||
            k == LogicalKeyboardKey.arrowUp ||
            k == LogicalKeyboardKey.arrowDown;
        if (!dir || !(e is KeyDownEvent || e is KeyRepeatEvent)) {
          return KeyEventResult.ignored;
        }
        if (k == LogicalKeyboardKey.arrowLeft &&
            widget.onLeftEdge != null &&
            e is KeyDownEvent) {
          widget.onLeftEdge!();
          return KeyEventResult.handled;
        }
        if (widget.onNav != null && widget.onNav!(k)) {
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          focusNode: widget.focusNode,
          borderRadius: r,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          onFocusChange: (v) {
            setState(() => _f = v);
            if (v) widget.onFocus();
          },
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            decoration: BoxDecoration(
              borderRadius: r,
              border: Border.all(
                  color: _f ? Colors.white : Colors.transparent,
                  width: 2.5 * u),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8.5 * u),
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        posterImg(c.logo),
                        if (rate > 0)
                          Positioned(
                            left: 5 * u,
                            bottom: 5 * u,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 5 * u, vertical: 2 * u),
                              decoration: BoxDecoration(
                                color: kVodRed,
                                borderRadius: BorderRadius.circular(4 * u),
                              ),
                              child: fm.Text(rate.toStringAsFixed(1),
                                  style: TextStyle(
                                      fontSize: 10.5 * u,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    height: 26 * u,
                    width: double.infinity,
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.symmetric(horizontal: 6 * u),
                    color: _f ? Colors.white : const Color(0xFF2A3036),
                    child: fm.Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11.5 * u,
                            fontWeight: FontWeight.w500,
                            color: _f ? Colors.black : Colors.white)),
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

// -------------------------------------------------------------- KÜÇÜK İKON

class _VodIcon extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _VodIcon({required this.icon, required this.onTap});
  @override
  State<_VodIcon> createState() => _VodIconState();
}

class _VodIconState extends State<_VodIcon> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = _vu(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: const CircleBorder(),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: Container(
          padding: EdgeInsets.all(6 * u),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _f ? const Color(0x55FFFFFF) : Colors.transparent,
          ),
          child: Icon(widget.icon, size: 22 * u, color: Colors.white),
        ),
      ),
    );
  }
}

// ======================================================= FİLM / DİZİ LİSTESİ
//
//  İki durum vardır (global [vodFull]):
//   * Kategori paneli açık: solda yan menü + kategori listesi, sağda üst bilgi ve afişler.
//   * Tam ekran: kategori listesi ve yan menü gizlenir. Kategoriden SAĞ tuşla girilir,
//     ilk sütundaki afişte SOL tuş (ya da Geri) kategorilere döndürür.

final ValueNotifier<bool> vodFull = ValueNotifier<bool>(false);

class _VodCatRow extends StatefulWidget {
  final String label;
  final bool selected;
  final bool raw;
  final bool dim;
  final FocusNode focusNode;
  final VoidCallback onFocus;
  final VoidCallback onTap;
  final VoidCallback? onRight;
  final void Function(int d) onMove;
  const _VodCatRow({
    super.key,
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.onFocus,
    required this.onTap,
    required this.onMove,
    this.raw = false,
    this.dim = false,
    this.onRight,
  });
  @override
  State<_VodCatRow> createState() => _VodCatRowState();
}

class _VodCatRowState extends State<_VodCatRow> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (n, e) {
        final k = e.logicalKey;
        // Yukarı/aşağı: odak yürütmesi burada elle yapılır (liste tembel olduğu için
        // otomatik odak geçişi görünmeyen satırlara/yanlış yere atlıyordu).
        if (e is KeyDownEvent || e is KeyRepeatEvent) {
          if (k == LogicalKeyboardKey.arrowDown) {
            widget.onMove(1);
            return KeyEventResult.handled;
          }
          if (k == LogicalKeyboardKey.arrowUp) {
            widget.onMove(-1);
            return KeyEventResult.handled;
          }
        }
        if (e is KeyDownEvent &&
            k == LogicalKeyboardKey.arrowRight &&
            widget.onRight != null) {
          widget.onRight!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 44,
          decoration: BoxDecoration(
            color: sel ? _gdSel : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: _f ? _gdAmber : Colors.transparent, width: _f ? 2.5 : 0),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              focusNode: widget.focusNode,
              borderRadius: BorderRadius.circular(14),
              focusColor: Colors.transparent,
              onFocusChange: (v) {
                if (mounted) setState(() => _f = v);
                if (v) widget.onFocus();
              },
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 20,
                      color: sel ? _gdAmber : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: widget.raw
                          ? fm.Text(widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: widget.dim ? Colors.white70 : null))
                          : Text(widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: widget.dim ? Colors.white70 : null)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatEntry {
  final String label;
  final String key;
  final bool raw;
  final bool action;
  final VoidCallback? run;
  const _CatEntry(this.label, this.key,
      {this.raw = false, this.action = false, this.run});
}

class VodBrowseView extends StatefulWidget {
  final Kind kind;
  const VodBrowseView({super.key, required this.kind});
  @override
  State<VodBrowseView> createState() => _VodBrowseViewState();
}

class _VodBrowseViewState extends State<VodBrowseView> {
  String _cat = '';
  int _fi = 0;
  Channel? _hero;
  Map<String, dynamic> _heroInfo = {};
  String _infoUrl = '';
  Timer? _infoT;
  Timer? _qT;
  Timer? _selT;
  bool _searching = false;
  String _q = '';
  int _cols = 7;
  double _rowH = 200;
  final TextEditingController _sc = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final Map<String, FocusNode> _catNodes = {};
  final ScrollController _catScroll = ScrollController();
  List<_CatEntry> _catEntries = const [];
  double _catExt = 37;
  double _catPad = 10;
  double _catViewH = 400;

  FocusNode _nodeFor(String key) =>
      _catNodes.putIfAbsent(key, () => FocusNode(debugLabel: 'cat_$key'));
  final Map<int, FocusNode> _pNodes = {};
  FocusNode _pNode(int i) =>
      _pNodes.putIfAbsent(i, () => FocusNode(debugLabel: 'poster_$i'));

  // Izgarada yön tuşları: hep sabit düğümlerle, tek afiş odaklı.
  bool _gridNav(List<Channel> items, int i, LogicalKeyboardKey k) {
    final cols = _cols;
    if (cols <= 0 || items.isEmpty) return true;
    final c = i % cols, r = i ~/ cols;
    final lastRow = (items.length - 1) ~/ cols;
    int t = i;
    if (k == LogicalKeyboardKey.arrowRight) {
      if (c < cols - 1 && i + 1 < items.length) t = i + 1;
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      if (c > 0) {
        t = i - 1;
      } else {
        return false;
      }
    } else if (k == LogicalKeyboardKey.arrowDown) {
      if (i + cols < items.length) {
        t = i + cols;
      } else if (r < lastRow) {
        t = items.length - 1;
      }
    } else if (k == LogicalKeyboardKey.arrowUp) {
      if (r > 0) {
        t = i - cols;
      } else {
        return false; // en üst satır: varsayılan davranış (arama simgesine çıkabilir)
      }
    }
    if (t != i) {
      final n = _pNode(t);
      n.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !n.hasFocus && n.context != null) n.requestFocus();
      });
    }
    return true; // sağ uçta/altta kalır, arama simgesine kaçmaz
  }
  bool _wasFull = false;
  String _ck = '';
  List<Channel> _cl = const [];

  bool get _full => vodFull.value;

  @override
  void initState() {
    super.initState();
    _wasFull = false;
    Future.microtask(() => vodFull.value = false);
    vodFull.addListener(_onFullChanged);
  }

  @override
  void dispose() {
    vodFull.removeListener(_onFullChanged);
    Future.microtask(() => vodFull.value = false);
    _infoT?.cancel();
    _qT?.cancel();
    _selT?.cancel();
    _saveT?.cancel();
    _sc.dispose();
    _scroll.dispose();
    for (final n in _catNodes.values) {
      n.dispose();
    }
    _catScroll.dispose();
    for (final n in _pNodes.values) {
      n.dispose();
    }
    if (_hero != null) metaUnfocus(_hero!);
    super.dispose();
  }

  void _onFullChanged() {
    final f = vodFull.value;
    if (f == _wasFull) return;
    _wasFull = f;
    if (mounted) setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (f) {
        _pNode(_fi).requestFocus();
      } else {
        _focusCatCur();
      }
    });
  }

  String _cur() {
    final saved =
        _cat.isNotEmpty ? _cat : app.s('vodcat_${widget.kind.name}');
    if (saved.isNotEmpty) {
      if (saved.startsWith('__')) return saved;
      if (app.categories(widget.kind).any((c) => c.name == saved)) return saved;
    }
    final cats = app.categories(widget.kind);
    return cats.isNotEmpty ? cats.first.name : '__all';
  }

  String _title(String cat) {
    switch (cat) {
      case '__all':
        return tr('Tümü');
      case '__fav':
        return tr('Favoriler');
      case '__trend':
        return widget.kind == Kind.movie
            ? tr('Trend Filmler')
            : tr('Trend Diziler');
      case '__cont':
        return tr('Kaldığın Yerden Devam Et');
    }
    return cat;
  }

  List<Channel> _items() {
    final k = widget.kind;
    final sort = app.s('sort_${k.name}', 'default');
    final cat = _cur();
    final key =
        '$cat|$_q|$sort|${app.rev}|${app.favorites.length}|${app.watchProgress.length}';
    if (key == _ck) return _cl;
    List<Channel> l;
    if (cat == '__fav') {
      l = app.channels.where((c) => c.kind == k && app.isFav(c.url)).toList();
    } else if (cat == '__trend') {
      l = app.trend(k);
    } else if (cat == '__cont') {
      l = app.continueItems(k);
    } else if (cat == '__all') {
      l = app.itemsOf(k);
    } else {
      l = app.inGroup(k, cat);
    }
    final q = foldTr(_q.trim());
    if (q.isNotEmpty) l = l.where((c) => foldedName(c).contains(q)).toList();
    if (cat != '__trend' && cat != '__cont') {
      if (sort == 'rating') {
        l = [...l]..sort((a, b) => b.rating.compareTo(a.rating));
      } else if (sort == 'new') {
        l = [...l]..sort((a, b) => b.added.compareTo(a.added));
      } else if (sort == 'az' || sort == 'za') {
        l = sortChannels(l, sort);
      }
    }
    _ck = key;
    _cl = l;
    prefetchRatings(l, count: 21);
    return l;
  }

  void _setCat(String key) {
    if (key == _cur() && _hero == null && _fi == 0) return;
    setState(() {
      _cat = key;
      _hero = null;
      _fi = 0;
      _infoUrl = '';
      _heroInfo = {};
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final old = _pNodes.values.toList();
    _pNodes.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final n in old) {
        n.dispose();
      }
    });
    _saveCatQuiet(key);
  }

  // app.setS tüm uygulamayı yeniden çizdirir ve diske yazar: gezinirken çok yavaştı.
  // Burada sadece değer saklanır, yeniden çizim yok.
  Timer? _saveT;
  void _saveCatQuiet(String key) {
    final k = 'vodcat_${widget.kind.name}';
    app._s[k] = key;
    _saveT?.cancel();
    _saveT = Timer(const Duration(milliseconds: 700), () {
      SharedPreferences.getInstance().then((p) => p.setString('s_$k', key));
    });
  }

  void _ensureCatVisible(int i, {bool center = false}) {
    if (!_catScroll.hasClients) return;
    final top = _catPad + i * _catExt;
    final bottom = top + _catExt;
    final off = _catScroll.offset;
    final max = _catScroll.position.maxScrollExtent;
    double? to;
    if (center) {
      to = top - (_catViewH - _catExt) / 2;
    } else if (top < off + _catExt * 0.2) {
      to = top - _catExt * 0.5;
    } else if (bottom > off + _catViewH - _catExt * 0.2) {
      to = bottom - _catViewH + _catExt * 0.5;
    }
    if (to != null) _catScroll.jumpTo(to.clamp(0.0, max).toDouble());
  }

  void _focusCatIndex(int i) {
    if (i < 0 || i >= _catEntries.length) return;
    final n = _nodeFor(_catEntries[i].key);
    _ensureCatVisible(i);
    n.requestFocus();
    // Satır henüz oluşmadıysa bir sonraki karede tekrar dene.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !n.hasFocus && n.context != null) n.requestFocus();
    });
  }

  void _focusCatCur() {
    final cur = _cur();
    final i = _catEntries.indexWhere((e) => e.key == cur);
    if (i < 0) return;
    _ensureCatVisible(i, center: true);
    final n = _nodeFor(cur);
    n.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !n.hasFocus) n.requestFocus();
    });
  }

  // Kategori satırına odak gelince, kısa bir beklemeden sonra o kategori açılır.
  void _previewCat(String key) {
    _selT?.cancel();
    _selT = Timer(const Duration(milliseconds: 300), () {
      if (mounted && key != _cur()) _setCat(key);
    });
  }

  void _onQ(String v) {
    _qT?.cancel();
    _qT = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _q = v;
        _hero = null;
        _fi = 0;
        _infoUrl = '';
      });
    });
  }

  void _closeSearch() {
    _sc.clear();
    _qT?.cancel();
    setState(() {
      _searching = false;
      _q = '';
      _hero = null;
      _fi = 0;
      _infoUrl = '';
    });
  }

  void _onFocus(List<Channel> items, int i) {
    if (!mounted || i >= items.length) return;
    final row = i ~/ _cols;
    setState(() {
      _fi = i;
      _hero = items[i];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final t = (row * _rowH).clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.animateTo(t.toDouble(),
          duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
    });
    for (var j = 1; j <= 3 && i + j < items.length; j++) {
      final c = items[i + j];
      _panelInfo(c).then((m) {
        final bd = vodBackdropUrl(m);
        if (bd.isNotEmpty && mounted) {
          precacheImage(vodBackdropImage(bd), context, onError: (_, __) {});
        }
      }).catchError((_) {});
    }
  }

  void _startInfo(Channel c) {
    _infoT?.cancel();
    if (_vodInfo.containsKey(_ageKey(c))) return;
    _infoT = Timer(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      metaFocus(c);
      vodLoadInfo(c, (m) {
        if (!mounted || _infoUrl != c.url) return;
        setState(() => _heroInfo = m);
      }, high: true);
    });
  }

  Widget _catPanel(BuildContext context, double u, double w) {
    final k = widget.kind;
    final cats = app.categories(k);
    final cur = _cur();
    final cont = app.continueItems(k);
    final trend = app.trend(k);

    void enter(String key) {
      _selT?.cancel();
      _setCat(key);
      vodFull.value = true;
    }

    final es = <_CatEntry>[
      if (cont.isNotEmpty) const _CatEntry('Kaldığın Yerden Devam Et', '__cont'),
      const _CatEntry('Favoriler', '__fav'),
      if (trend.isNotEmpty)
        _CatEntry(k == Kind.movie ? 'Trend Filmler' : 'Trend Diziler', '__trend'),
      const _CatEntry('Tümü', '__all'),
      for (final c in cats) _CatEntry(c.name, c.name, raw: true),
      _CatEntry('Sırala', 'act_sort',
          action: true, run: () => showSortSheet(context, k)),
      _CatEntry('Kategorileri gizle / göster', 'act_hide',
          action: true,
          run: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => CategoryPickerPage(
                      title: 'Kategorileri gizle', kind: k)))),
      _CatEntry('Listeyi yenile', 'act_reload',
          action: true, run: () => app.load()),
    ];
    _catEntries = es;
    _catExt = 48; // 44 satır + 4 boşluk = 48 (Canlı TV kategorileriyle aynı ölçü)
    _catPad = 4;

    return SizedBox(
      width: w,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(builder: (context, box) {
            _catViewH = box.maxHeight;
            return ListView.builder(
              controller: _catScroll,
              itemExtent: _catExt,
              padding: EdgeInsets.fromLTRB(6, _catPad, 6, 12),
              itemCount: es.length,
              itemBuilder: (context, i) {
                final e = es[i];
                return _VodCatRow(
                  key: ValueKey('cat_${e.key}'),
                  label: e.label,
                  raw: e.raw,
                  dim: e.action,
                  selected: !e.action && e.key == cur,
                  focusNode: _nodeFor(e.key),
                  onFocus: () {
                    if (e.action) {
                      _selT?.cancel();
                    } else {
                      _previewCat(e.key);
                    }
                  },
                  onTap: e.action ? e.run! : () => enter(e.key),
                  onRight: e.action ? null : () => enter(e.key),
                  onMove: (d) => _focusCatIndex(i + d),
                );
              },
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) => ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final totalW = MediaQuery.sizeOf(context).width;
        final u = _vu(context);
        final W = box.maxWidth, H = box.maxHeight;
        final full = _full;
        final items = _items();
        if (app.count(widget.kind) == 0) {
          return ColoredBox(
            color: kVodSlate,
            child: Center(
              child: Text(
                  app.loading
                      ? ''
                      : (app.softLoading
                          ? 'Liste yükleniyor…'
                          : 'Bu bölümde içerik yok'),
                  style: const TextStyle(color: Colors.white54)),
            ),
          );
        }
        final hero = items.isEmpty
            ? null
            : (_hero != null && items.any((c) => c.url == _hero!.url)
                ? _hero!
                : items.first);
        if (hero != null && _infoUrl != hero.url) {
          _infoUrl = hero.url;
          _heroInfo = vodInfoSync(hero);
          final h = hero;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _startInfo(h);
          });
        }
        // Canlı TV rehberiyle aynı yerleşim: [yan menü][kategori sütunu][içerik kartı].
        final catW = math.min(W < 900 ? 150.0 : 210.0, W * 0.2);
        final panelW = full ? 0.0 : catW;
        final gapR = full ? 0.0 : 8.0, gapV = full ? 0.0 : 6.0;
        final iw = W - panelW - gapR;
        final ih = H - 2 * gapV;
        final avail = iw;
        final padX = 12 * u, gap = 10 * u;
        // Afiş boyutu iki durumda da aynı; panel açıkken sığan sütun sayısı azalır.
        final base = (totalW / (130 * u)).round().clamp(5, 9);
        final cw = (totalW - 2 * padX - (base - 1) * gap) / base;
        _cols = (((avail - 2 * padX + gap) / (cw + gap)) + 0.001)
            .floor()
            .clamp(2, 12);
        final rowH = cw * 1.5 + 26 * u + 14 * u;
        _rowH = rowH;
        final rows = (items.length / _cols).ceil();
        final cat = _cur();

        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: panelW,
              top: gapV,
              bottom: gapV,
              right: gapR,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(full ? 0 : 18),
                child: ColoredBox(
                  color: kVodSlate,
                  child: Stack(
            fit: StackFit.expand,
            children: [
              if (hero != null)
                VodBackdrop(
                    item: hero, info: _heroInfo, settled: vodSettled(hero))
              else
                const SizedBox.expand(),
              if (hero != null)
                Positioned(
                  left: 16 * u,
                  top: 36 * u,
                  width: full ? iw * 0.38 : avail * 0.62,
                  child: VodInfoBlock(item: hero, info: _heroInfo),
                ),
              // Kategori başlığı + sıra sayacı
              Positioned(
                left: padX + 4 * u,
                right: padX + 4 * u,
                top: ih * 0.468,
                height: 26 * u,
                child: Row(
                  children: [
                    Expanded(
                      child: fm.Text(_title(cat),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13.5 * u,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ),
                    if (items.isNotEmpty)
                      fm.Text('${_fi + 1} / ${items.length}',
                          style: TextStyle(
                              fontSize: 15 * u,
                              fontWeight: FontWeight.w600,
                              color: Colors.white)),
                  ],
                ),
              ),
              // Afiş ızgarası
              Positioned(
                left: 0,
                right: 0,
                top: ih * 0.515,
                bottom: 0,
                child: items.isEmpty
                    ? Center(
                        child: Text(
                            (app.softLoading || app.loading)
                                ? 'Liste yükleniyor…'
                                : 'İçerik bulunamadı',
                            style: const TextStyle(color: Colors.white54)))
                    : ListView.builder(
                        key: ValueKey(
                            '$cat|$_q|${app.s('sort_${widget.kind.name}')}|$_cols'),
                        controller: _scroll,
                        itemExtent: rowH,
                        cacheExtent: rowH * 2,
                        padding: EdgeInsets.symmetric(horizontal: padX),
                        itemCount: rows + 1,
                        itemBuilder: (context, r) {
                          if (r >= rows) return const SizedBox.shrink();
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var c = 0; c < _cols; c++) ...[
                                if (c > 0) SizedBox(width: gap),
                                SizedBox(
                                  width: cw,
                                  height: rowH - 14 * u,
                                  child: (r * _cols + c) < items.length
                                      ? VodPoster(
                                          key: ValueKey(items[r * _cols + c].url),
                                          item: items[r * _cols + c],
                                          focusNode: _pNode(r * _cols + c),
                                          onNav: (k) => _gridNav(
                                              items, r * _cols + c, k),
                                          onLeftEdge: c == 0
                                              ? () => vodFull.value = false
                                              : null,
                                          onFocus: () =>
                                              _onFocus(items, r * _cols + c),
                                          onTap: () => openItem(
                                              context, items, r * _cols + c),
                                        )
                                      : null,
                                ),
                              ],
                            ],
                          );
                        },
                      ),
              ),
              // Üst sağ: arama (+ tam ekranda kategorilere dön)
              Positioned(
                top: 10 * u,
                right: 14 * u,
                child: Row(
                  children: [
                    if (_searching)
                      SizedBox(
                        width: 240 * u,
                        child: TextField(
                          controller: _sc,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: _onQ,
                          decoration: InputDecoration(
                            hintText: 'Ara...',
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xCC000000),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 14 * u, vertical: 9 * u),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20 * u),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    SizedBox(width: 6 * u),
                    _VodIcon(
                        icon: _searching ? Icons.close : Icons.search,
                        onTap: _searching
                            ? _closeSearch
                            : () => setState(() => _searching = true)),
                    if (full) ...[
                      SizedBox(width: 4 * u),
                      _VodIcon(
                          icon: Icons.menu_open,
                          onTap: () => vodFull.value = false),
                    ],
                  ],
                ),
              ),
            ],
                  ),
                ),
              ),
            ),
            // Kategori sütunu (tam ekranda gizli)
            if (!full)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: panelW,
                child: _catPanel(context, u, panelW),
              ),
          ],
        );
      },
    ));
  }
}

// ======================================================== DETAY SAYFASI İSKELETİ

class VodBtn extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  final bool autofocus;
  const VodBtn({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.autofocus = false,
  });
  @override
  State<VodBtn> createState() => _VodBtnState();
}

class _VodBtnState extends State<VodBtn> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = _vu(context);
    final p = widget.primary;
    final r = BorderRadius.circular(6 * u);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      decoration: BoxDecoration(
        color: p
            ? Colors.white
            : (_f ? const Color(0xE6A3AEB9) : const Color(0x998592A0)),
        borderRadius: r,
        border: Border.all(
            color: _f
                ? (p ? const Color(0xFF8A9096) : Colors.white)
                : Colors.transparent,
            width: 2.2 * u),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: r,
          focusColor: Colors.transparent,
          onFocusChange: (v) {
            setState(() => _f = v);
            if (v) {
              // Aşağıdaki bölümlerden yukarı dönünce sayfa en üste çıksın.
              final sc = Scrollable.maybeOf(context);
              if (sc != null && sc.position.pixels > 0) {
                sc.position.animateTo(0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut);
              }
            }
          },
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 8 * u),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon,
                    size: 17 * u, color: p ? Colors.black : Colors.white),
                SizedBox(width: 6 * u),
                Text(widget.label,
                    style: TextStyle(
                        fontSize: 12.5 * u,
                        fontWeight: FontWeight.w600,
                        color: p ? Colors.black : Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

VodBtn vodMyListBtn(BuildContext context, Channel it) {
  final added = app.inMyList(it);
  return VodBtn(
    label: added ? 'Listemden çıkar' : 'Listeme ekle',
    icon: added ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined,
    onTap: () {
      app.toggleMyList(it);
      final msg = added
          ? 'Listemden çıkarıldı'
          : (it.kind == Kind.series
              ? "Listem > Diziler'e eklendi"
              : "Listem > Filmler'e eklendi");
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(msg), duration: const Duration(seconds: 2)));
    },
  );
}

VodBtn vodFavBtn(Channel it) {
  final fav = app.isFav(it.url);
  return VodBtn(
    label: fav ? 'Favoriden çıkar' : 'Favori',
    icon: fav ? Icons.favorite : Icons.favorite_border,
    onTap: () => app.toggleFav(it.url),
  );
}

Widget vodHeading(BuildContext context, String t) => Padding(
      padding: EdgeInsets.fromLTRB(0, 18 * _vu(context), 0, 8 * _vu(context)),
      child: Text(t,
          style: TextStyle(
              fontSize: 17 * _vu(context), fontWeight: FontWeight.w600)),
    );

// IMDb tarzı bilgi şeridi (puan, yaş sınırı, yıl, süre, tür).
Widget vodFacts(BuildContext context, Channel it, Map<String, dynamic> info) {
  final u = _vu(context);
  var rate = _fmtRate(_ms(info, ['rating']));
  if (rate.isEmpty && ratingCached(it) > 0) {
    rate = _fmtRate(ratingCached(it).toStringAsFixed(1));
  }
  final age = _detailAge(it, info);
  final year = _vodYear(it, info);
  final dur = _vodDur(_ms(info, ['duration', 'episode_run_time']));
  final genre = _ms(info, ['genre']);
  final dir = _ms(info, ['director']);
  if (rate.isEmpty && age.isEmpty && year.isEmpty && dur.isEmpty && genre.isEmpty) {
    return const SizedBox.shrink();
  }
  final st = TextStyle(fontSize: 13 * u, color: Colors.white70);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      vodHeading(context, 'Bilgiler'),
      Wrap(
        spacing: 12 * u,
        runSpacing: 8 * u,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (rate.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 7 * u, vertical: 3 * u),
              decoration: BoxDecoration(
                color: const Color(0xFFF5C518),
                borderRadius: BorderRadius.circular(6 * u),
              ),
              child: fm.Text('IMDb  $rate',
                  style: TextStyle(
                      fontSize: 13 * u,
                      fontWeight: FontWeight.w700,
                      color: Colors.black)),
            ),
          if (age.isNotEmpty) ageBadge(age, size: 11 * u / 1),
          if (year.isNotEmpty) fm.Text(year, style: st),
          if (dur.isNotEmpty) fm.Text(dur, style: st),
          if (genre.isNotEmpty) fm.Text(genre, style: st),
          if (dir.isNotEmpty) fm.Text('${tr('Yönetmen')}: $dir', style: st),
        ],
      ),
    ],
  );
}

class VodDetailScaffold extends StatefulWidget {
  final Channel item;
  final Map<String, dynamic> info;
  final List<Widget> Function(BuildContext) buttons;
  final List<Widget> sections;
  const VodDetailScaffold({
    super.key,
    required this.item,
    required this.info,
    required this.buttons,
    required this.sections,
  });
  @override
  State<VodDetailScaffold> createState() => _VodDetailScaffoldState();
}

class _VodDetailScaffoldState extends State<VodDetailScaffold> {
  final ScrollController _sc = ScrollController();

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final u = _vu(context);
    final W = size.width, H = size.height;
    return Scaffold(
      backgroundColor: kVodSlate,
      body: Stack(
        fit: StackFit.expand,
        children: [
          VodBackdrop(
              item: widget.item,
              info: widget.info,
              detail: true,
              settled: vodSettled(widget.item)),
          // Aşağı kaydırınca arka plan yavaşça kararır (altındaki bölümler okunsun).
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _sc,
              builder: (context, _) {
                final off = _sc.hasClients ? _sc.offset : 0.0;
                final o = (off / (H * 0.6)).clamp(0.0, 0.92).toDouble();
                return ColoredBox(color: const Color(0xFF0B1115).withOpacity(o));
              },
            ),
          ),
          ListView(
            controller: _sc,
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: H * 0.655,
                child: Stack(
                  children: [
                    Positioned(
                      left: 16 * u,
                      top: 36 * u,
                      width: W * 0.38,
                      child: VodInfoBlock(item: widget.item, info: widget.info),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16 * u),
                child: ListenableBuilder(
                  listenable: app,
                  builder: (context, _) => Wrap(
                    spacing: 10 * u,
                    runSpacing: 8 * u,
                    children: widget.buttons(context),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16 * u, 0, 16 * u, 40 * u),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    vodFacts(context, widget.item, widget.info),
                    ...widget.sections,
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
