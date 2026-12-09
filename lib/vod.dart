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

Widget _vodPosterFallback(String? p) => Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF141C22)),
        if (p != null && p.startsWith('http'))
          Align(
            alignment: Alignment.centerRight,
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: Image.network(p,
                  fit: BoxFit.cover,
                  cacheWidth: 600,
                  frameBuilder: _fadeFrame,
                  errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          ),
      ],
    );

class VodBackdrop extends StatelessWidget {
  final Channel item;
  final Map<String, dynamic> info;
  final bool detail;
  const VodBackdrop(
      {super.key, required this.item, required this.info, this.detail = false});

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
        : KeyedSubtree(
            key: ValueKey('p${poster ?? ''}'),
            child: _vodPosterFallback(poster));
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
  final bool autofocus;
  const VodPoster({
    super.key,
    required this.item,
    required this.onTap,
    required this.onFocus,
    this.autofocus = false,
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
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        autofocus: widget.autofocus,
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
                color: _f ? kVodRed : Colors.transparent, width: 2.5 * u),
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
                  color: _f ? kVodRed : const Color(0xFF2A3036),
                  child: fm.Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11.5 * u,
                          fontWeight: FontWeight.w500,
                          color: Colors.white)),
                ),
              ],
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
  bool _searching = false;
  String _q = '';
  int _cols = 7;
  double _rowH = 200;
  final TextEditingController _sc = TextEditingController();
  final ScrollController _scroll = ScrollController();
  String _ck = '';
  List<Channel> _cl = const [];

  @override
  void dispose() {
    _infoT?.cancel();
    _qT?.cancel();
    _sc.dispose();
    _scroll.dispose();
    if (_hero != null) metaUnfocus(_hero!);
    super.dispose();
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
    setState(() {
      _cat = key;
      _hero = null;
      _fi = 0;
      _infoUrl = '';
      _heroInfo = {};
    });
    app.setS('vodcat_${widget.kind.name}', key);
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

  // Odak bir afişe gelince: üst bilgi hemen o filmin adıyla değişir, ayrıntılar
  // kısa bir beklemeden sonra (hızlı gezinmede istek birikmesin) yüklenir.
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
    // Yakındaki filmlerin panel bilgisini ve arka planını önceden hazırla.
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

  Future<void> _openMenu(BuildContext context) {
    final k = widget.kind;
    final cats = app.categories(k);
    final cur = _cur();
    final cont = app.continueItems(k);
    final trend = app.trend(k);
    final w = MediaQuery.sizeOf(context).width;
    Widget row(BuildContext ctx, String label, int? n, String key,
        {bool raw = false}) {
      final sel = key == cur;
      return ListTile(
        autofocus: sel,
        selected: sel,
        selectedColor: kVodOrange,
        focusColor: const Color(0x33FFFFFF),
        dense: true,
        title: raw
            ? fm.Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)
            : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: n == null ? null : fm.Text(kfmt(n)),
        onTap: () {
          Navigator.pop(ctx);
          _setCat(key);
        },
      );
    }

    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'kapat',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (ctx, _, __) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: const Color(0xF2101820),
          child: SizedBox(
            width: (w * 0.36).clamp(260.0, 460.0).toDouble(),
            height: double.infinity,
            child: SafeArea(
              child: ListView(
                children: [
                  if (cont.isNotEmpty)
                    row(ctx, 'Kaldığın Yerden Devam Et', cont.length, '__cont'),
                  row(ctx, 'Favoriler', null, '__fav'),
                  if (trend.isNotEmpty)
                    row(ctx, k == Kind.movie ? 'Trend Filmler' : 'Trend Diziler',
                        trend.length, '__trend'),
                  row(ctx, 'Tümü', app.count(k), '__all'),
                  for (final c in cats) row(ctx, c.name, c.count, c.name, raw: true),
                  const Divider(color: Colors.white24),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.sort),
                    title: const Text('Sırala'),
                    onTap: () {
                      Navigator.pop(ctx);
                      showSortSheet(context, k);
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.visibility_off_outlined),
                    title: const Text('Kategorileri gizle / göster'),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => CategoryPickerPage(
                                  title: 'Kategorileri gizle', kind: k)));
                    },
                  ),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.refresh),
                    title: const Text('Listeyi yenile'),
                    onTap: () {
                      Navigator.pop(ctx);
                      app.load();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final size = MediaQuery.sizeOf(context);
        final u = _vu(context);
        final W = size.width, H = size.height;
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
        _cols = (W / (130 * u)).round().clamp(5, 9);
        final padX = 12 * u, gap = 10 * u;
        final cw = (W - 2 * padX - (_cols - 1) * gap) / _cols;
        final rowH = cw * 1.5 + 26 * u + 14 * u;
        _rowH = rowH;
        final rows = (items.length / _cols).ceil();
        final cat = _cur();

        return ColoredBox(
          color: kVodSlate,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hero != null)
                VodBackdrop(item: hero, info: _heroInfo)
              else
                const SizedBox.expand(),
              if (hero != null)
                Positioned(
                  left: 16 * u,
                  top: 36 * u,
                  width: W * 0.38,
                  child: VodInfoBlock(item: hero, info: _heroInfo),
                ),
              // Üst sağ: arama + kategori menüsü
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
                    SizedBox(width: 4 * u),
                    _VodIcon(icon: Icons.menu_open, onTap: () => _openMenu(context)),
                  ],
                ),
              ),
              // Kategori başlığı + sıra sayacı
              Positioned(
                left: padX + 4 * u,
                right: padX + 4 * u,
                top: H * 0.468,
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
              // Afiş ızgarası: odaktaki satır üstte, bir sonraki satır aşağıdan görünür.
              Positioned(
                left: 0,
                right: 0,
                top: H * 0.515,
                bottom: 0,
                child: items.isEmpty
                    ? Center(
                        child: Text(
                            (app.softLoading || app.loading)
                                ? 'Liste yükleniyor…'
                                : 'İçerik bulunamadı',
                            style: const TextStyle(color: Colors.white54)))
                    : ListView.builder(
                        key: ValueKey('$cat|$_q|${app.s('sort_${widget.kind.name}')}'),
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
                                          autofocus: r == 0 &&
                                              c == 0 &&
                                              !_searching &&
                                              _q.isEmpty,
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
            ],
          ),
        );
      },
    );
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
            ? (_f ? const Color(0xFFFF8142) : kVodOrange)
            : (_f ? const Color(0xE6A3AEB9) : const Color(0x998592A0)),
        borderRadius: r,
        border: Border.all(
            color: _f ? Colors.white : Colors.transparent, width: 2.2 * u),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: r,
          focusColor: Colors.transparent,
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 8 * u),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 17 * u, color: Colors.white),
                SizedBox(width: 6 * u),
                Text(widget.label,
                    style: TextStyle(
                        fontSize: 12.5 * u,
                        fontWeight: FontWeight.w600,
                        color: Colors.white)),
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
          VodBackdrop(item: widget.item, info: widget.info, detail: true),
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
                height: H,
                child: Stack(
                  children: [
                    Positioned(
                      left: 16 * u,
                      top: 36 * u,
                      width: W * 0.38,
                      child: VodInfoBlock(item: widget.item, info: widget.info),
                    ),
                    Positioned(
                      left: 16 * u,
                      right: 16 * u,
                      top: H * 0.655,
                      child: ListenableBuilder(
                        listenable: app,
                        builder: (context, _) => Wrap(
                          spacing: 10 * u,
                          runSpacing: 8 * u,
                          children: widget.buttons(context),
                        ),
                      ),
                    ),
                  ],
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
