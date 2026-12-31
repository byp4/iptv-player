part of 'main.dart';

// Detay geçişi: sayfa hazır olana kadar saydam kalır (alttaki ekran görünür),
// sonra yumuşakça belirir; arada siyah ekran olmaz.
Route<void> _softRoute(Widget page) => PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeInOut),
          child: child),
    );

void openItem(BuildContext context, List<Channel> list, int i) {
  final c = list[i];
  if (c.kind == Kind.movie) {
    Navigator.push(context, _softRoute(MovieDetailPage(item: c)));
  } else if (c.kind == Kind.series &&
      (c.url.startsWith('series://') || c.url.startsWith('mseries://'))) {
    Navigator.push(context, _softRoute(SeriesDetailPage(item: c)));
  } else {
    openChannel(context, list, i);
  }
}

Widget itemTile(BuildContext context, List<Channel> list, int i) {
  final c = list[i];
  final fav = app.isFav(c.url);
  return ListTile(
    focusColor: kFocus,
    leading: logoBox(c.logo, 44),
    title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: c.group.isEmpty
        ? null
        : Text(c.group, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: c.kind != Kind.live
        ? null
        : IconButton(
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                color: fav ? Colors.redAccent : null),
            onPressed: () => app.toggleFav(c.url),
          ),
    onTap: () => openItem(context, list, i),
  );
}

// [anchor] verilirse kategori sıralaması olarak o düğmenin hemen altında açılır.
Future<void> showSortSheet(BuildContext context, Kind kind,
    {BuildContext? anchor}) {
  final opts =
      anchor != null || kind == Kind.live ? kSortOpts : kItemSortOpts;
  final key = '${anchor != null ? 'cat_sort' : 'sort'}_${kind.name}';
  final box = anchor?.findRenderObject() as RenderBox?;
  final at = box?.localToGlobal(Offset(0, box.size.height + 4));
  const icons = <String, IconData>{
    'default': Icons.star_border,
    'rating': Icons.workspace_premium_outlined,
    'new': Icons.schedule,
    'az': Icons.south,
    'za': Icons.north,
  };
  final cur = app.s(key, 'default');
  // Küçük pencere: sağ üstte, sıralama simgesinin yakınında açılır.
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x66000000),
    useSafeArea: at == null,
    builder: (ctx) => Dialog(
      alignment: at != null ? Alignment.topLeft : Alignment.topRight,
      insetPadding: at != null
          ? EdgeInsets.only(left: at.dx, top: at.dy, right: 16, bottom: 16)
          : const EdgeInsets.only(top: 56, right: 16, left: 16, bottom: 16),
      backgroundColor: const Color(0xFF14141A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 240,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final e in opts.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: FocusCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    autofocus: e.key == cur,
                    onTap: () {
                      app.setS(key, e.key);
                      Navigator.pop(ctx);
                    },
                    child: Row(
                      children: [
                        Icon(icons[e.key] ?? Icons.sort,
                            size: 18, color: e.key == cur ? kAccent : null),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(e.value,
                              style: TextStyle(
                                  fontSize: 15,
                                  color:
                                      e.key == cur ? kAccent : Colors.white)),
                        ),
                        if (e.key == cur)
                          Icon(Icons.check, size: 18, color: kAccent),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------- KATEGORİLER

class CategoriesView extends StatelessWidget {
  final Kind kind;
  const CategoriesView({super.key, required this.kind});

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Future<void> _menu(BuildContext context, CatInfo cat) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(cat.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            ListTile(
              autofocus: true,
              leading: const Icon(Icons.visibility_off),
              title: const Text('Bu kategoriyi gizle'),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('İptal'),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) await _hide(context, cat);
  }

  Future<void> _hide(BuildContext context, CatInfo cat) async {
    await app.setHidden(kind, {...app.hiddenOf(kind), cat.name});
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '"${cat.name}" gizlendi. Ayarlar > Portal bölümünden geri açabilirsin.')));
    }
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Row(
        children: [
          const Expanded(
            child: Text('Tüm Kategoriler',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          ),
          if (kind == Kind.live)
            IconButton(
            icon: const Icon(Icons.favorite, color: Color(0xFFFF3B5C), size: 24),
            onPressed: () => _push(
                context, ItemsPage(kind: kind, special: 'fav', title: 'Favoriler')),
          ),
          IconButton(
            icon: const Icon(Icons.search, size: 24),
            onPressed: () => _push(context, ItemsPage(kind: kind, searchFirst: true)),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, size: 24),
            onSelected: (v) {
              if (v == 'hide') {
                _push(context,
                    CategoryPickerPage(title: 'Kategorileri gizle', kind: kind));
              } else if (v == 'sort') {
                chooseOption(context, 'Kategori sıralaması',
                    'cat_sort_${kind.name}', kSortOpts, 'default');
              } else {
                app.load();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'hide', child: Row(children: [Icon(Icons.visibility_outlined, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Kategorileri gizle / göster')])),
              PopupMenuItem(value: 'sort', child: Row(children: [Icon(Icons.format_list_numbered, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Kategori sıralaması')])),
              PopupMenuItem(value: 'reload', child: Row(children: [Icon(Icons.refresh, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Listeyi yenile')])),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String name, int count, VoidCallback onTap,
      {bool accent = false, CatInfo? cat}) {
    return Container(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x14FFFFFF)))),
      child: LongSelect(
        onTap: onTap,
        onLong: cat == null ? null : () => _menu(context, cat),
        child: ListTile(
        focusColor: kFocus,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        onTap: onTap,
        onLongPress: cat == null ? null : () => _menu(context, cat),
        title: Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: accent ? kAccent : Colors.white)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accent ? Colors.transparent : kSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(kfmt(count),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: accent ? Colors.white54 : kAccent)),
            ),
            const Icon(Icons.chevron_right, size: 20, color: Colors.white38),
            // Kategori satırının en sağında: dikey üç nokta -> "Kategoriyi gizle"
            if (cat != null)
              PopupMenuButton<String>(
                tooltip: '',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(Icons.more_vert, size: 22, color: Colors.white70),
                onSelected: (v) {
                  if (v == 'hide') _hide(context, cat);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'hide', child: Text('Kategoriyi gizle')),
                ],
              )
            else
              const SizedBox(width: 36),
          ],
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
        final cats = app.categories(kind);
        final trend = kind == Kind.live ? <Channel>[] : app.trend(kind);
        final cont = kind == Kind.live ? <Channel>[] : app.continueItems(kind);
        final off = (trend.isNotEmpty ? 1 : 0) + (cont.isNotEmpty ? 1 : 0);
        final total = app.count(kind);
        if (total == 0) {
          return Center(
            child: Text(
                app.loading
                    ? ''
                    : (app.softLoading
                        ? 'Liste yükleniyor…'
                        : 'Bu bölümde içerik yok'),
                style: const TextStyle(color: Colors.white54)),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          itemCount: off + 2 + cats.length,
          itemBuilder: (context, i) {
            if (cont.isNotEmpty && i == 0) {
              return ContinueRow(kind: kind, items: cont);
            }
            if (trend.isNotEmpty && i == (cont.isNotEmpty ? 1 : 0)) {
              return TrendRow(kind: kind, items: trend);
            }
            final j = i - off;
            if (j == 0) return _header(context);
            if (j == 1) {
              if (kind == Kind.live) {
                return _row(context, 'Tümü', total,
                    () => _push(context, ItemsPage(kind: kind)),
                    accent: true);
              }
              final nw = app.newest(kind);
              if (nw.isEmpty) return const SizedBox.shrink();
              return _row(
                  context,
                  'Son Eklenenler',
                  nw.length,
                  () => _push(
                      context,
                      ItemsPage(
                          kind: kind,
                          special: 'new',
                          title: 'Son Eklenenler')),
                  accent: true);
            }
            final c = cats[j - 2];
            return _row(context, c.name, c.count,
                () => _push(context, ItemsPage(kind: kind, group: c.name)),
                cat: c);
          },
        );
      },
    );
  }
}

// Satırın içindeki bir öğeye odak gelince satırın tamamını (başlığıyla) ekrana kaydırır.
// Aşağı inip yukarı çıkınca "Kaldığın Yerden Devam Et" başlığı kesik kalmasın diye.
class FocusScrollRow extends StatelessWidget {
  final Widget child;
  const FocusScrollRow({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) {
        if (!f) return;
        // Odağın kendi küçük kaydırmasından SONRA çalışsın.
        Future.delayed(const Duration(milliseconds: 90), () {
          if (!context.mounted) return;
          Scrollable.ensureVisible(context,
              alignment: 0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut);
        });
      },
      child: child,
    );
  }
}

// "Kaldığın yerden devam et": izlemeye başlanmış film / dizi bölümleri.
class ContinueRow extends StatelessWidget {
  final Kind kind;
  final List<Channel> items;
  const ContinueRow({super.key, required this.kind, required this.items});

  @override
  Widget build(BuildContext context) {
    // Başlık odaklanamaz; odak satıra gelince tüm satır (başlık dahil) görünür kalsın.
    return FocusScrollRow(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Kaldığın Yerden Devam Et',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ),
        SizedBox(
          height: 250,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: 128,
              child: PosterCard(
                item: items[i],
                progress: app.progressFrac(items[i].url),
                onTap: () => openChannel(context, [items[i]], 0),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    ));
  }
}

class TrendRow extends StatelessWidget {
  final Kind kind;
  final List<Channel> items;
  const TrendRow({super.key, required this.kind, required this.items});

  @override
  Widget build(BuildContext context) {
    final title = kind == Kind.movie ? 'Trend Filmler' : 'Trend Diziler';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      ItemsPage(kind: kind, trend: true, title: title))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                ),
                const Icon(Icons.chevron_right, size: 26),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: 128,
              child: PosterCard(
                item: items[i],
                rank: i + 1,
                showTitle: false,
                onTap: () => openItem(context, items, i),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ----------------------------------------------------------- İÇERİK LİSTESİ

class ItemsPage extends StatefulWidget {
  final Kind kind;
  final String? group;
  final String special; // '' veya 'fav'
  final bool trend;
  final bool searchFirst;
  final String? title;
  const ItemsPage({
    super.key,
    required this.kind,
    this.group,
    this.special = '',
    this.trend = false,
    this.searchFirst = false,
    this.title,
  });
  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  String _ck = '';
  List<Channel> _cl = const [];

  @override
  void initState() {
    super.initState();
    if (widget.searchFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && isWide(MediaQuery.sizeOf(context).width)) _askSearch();
      });
    }
    // Arama/listeleme sırasında video decoder'i durur (ses sürer): platform view
    // yüzeyi ile klavye/kaydırma çakışmaz. Yeni oynatma açılınca otomatik geri gelir.
    Media3Player.suspendVideo();
  }

  // Arama metni: sayfayı yeniden kurmadan yalnızca liste dinler; yazarken 280 ms debounce.
  final ValueNotifier<String> _qn = ValueNotifier<String>('');
  Timer? _deb;
  String get _q => _qn.value;

  void _onQ(String v) {
    _deb?.cancel();
    if (v.isEmpty) {
      _qn.value = '';
      return;
    }
    _deb = Timer(const Duration(milliseconds: 280), () {
      if (mounted) _qn.value = v;
    });
  }

  bool _searching = false;
  final TextEditingController _sc = TextEditingController();

  @override
  void dispose() {
    _deb?.cancel();
    _qn.dispose();
    _sc.dispose();
    Media3Player.resumeVideo();
    super.dispose();
  }

  // Arama simgesine basınca açılır pencere yerine, aynı yerde arama çubuğu açılır.
  void _askSearch() {
    _sc.text = _q;
    setState(() => _searching = true);
  }

  void _closeSearch() {
    _sc.clear();
    _deb?.cancel();
    _qn.value = '';
    setState(() => _searching = false);
  }

  Widget _tvBar() {
    final poster = widget.kind != Kind.live;
    return Row(
      children: [
        if (_searching)
          Expanded(
            child: TextField(
              controller: _sc,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onQ,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: poster ? 'Ara...' : 'Kanal ara...',
                filled: true,
                fillColor: const Color(0xFF1B1B22),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 10),
        FocusIconBtn(
            icon: _searching ? Icons.close : Icons.search,
            onTap: _searching ? _closeSearch : _askSearch),
        const SizedBox(width: 10),
        FocusIconBtn(
            icon: Icons.tune,
            onTap: () => showSortSheet(context, widget.kind)),
      ],
    );
  }

  List<Channel> _base() {
    if (widget.trend) return app.trend(widget.kind);
    if (widget.special == 'new') return app.newest(widget.kind);
    if (widget.special == 'fav') {
      return app.channels
          .where((c) => c.kind == widget.kind && app.isFav(c.url))
          .toList();
    }
    return app.inGroup(widget.kind, widget.group);
  }

  List<Channel> _list() {
    final sort = app.s('sort_${widget.kind.name}', 'default');
    final key = '$_q|$sort|${app.rev}|${app.favorites.length}';
    if (key == _ck) return _cl;
    // Düz kategori görünümü: hazır (önbellekli) sıralı liste.
    final plain = !widget.trend && widget.special.isEmpty;
    var l = plain
        ? app.sortedGroup(widget.kind, widget.group, sort)
        : _base();
    final q = foldTr(_q.trim());
    if (q.isNotEmpty) l = l.where((c) => foldedName(c).contains(q)).toList();
    if (plain) {
      // Zaten sıralı (filtreleme sırayı bozmaz).
    } else if (widget.special == 'new') {
      // Son Eklenenler: sıra zaten en yeniden eskiye, kullanıcı sıralaması uygulanmaz.
    } else if (sort == 'rating') {
      l = [...l]..sort((a, b) => ratingCached(b).compareTo(ratingCached(a)));
    } else if (sort == 'new') {
      l = [...l]..sort((a, b) => b.added.compareTo(a.added));
    } else if (sort == 'az' || sort == 'za') {
      l = sortChannels(l, sort);
    }
    _ck = key;
    _cl = l;
    if (widget.kind != Kind.live) prefetchRatings(l, count: q.isEmpty ? 36 : 16);
    return l;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title ?? widget.group ?? kindName(widget.kind);
    final poster = widget.kind != Kind.live;
    final wide = isWide(MediaQuery.sizeOf(context).width);
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // Klavye açılınca tüm ızgara yeniden yerleşmesin (arama çubuğu zaten üstte).
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Text(title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: wide
                    ? _tvBar()
                    : Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autofocus: widget.searchFirst,
                        onChanged: _onQ,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: poster ? 'Ara...' : 'Kanal ara...',
                          filled: true,
                          fillColor: const Color(0xFF1B1B22),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 16),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      icon: const Icon(Icons.tune),
                      style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF1B1B22),
                          minimumSize: const Size(56, 56)),
                      onPressed: () => showSortSheet(context, widget.kind),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: Listenable.merge([app, _qn]),
                  builder: (context, _) {
                    var l = _list();
                    // Arama ekranında film/dizi için en fazla 14 sonuç çizilir (TV'de kasmasın).
                    // Arama yine tüm liste içinde yapılır.
                    if (poster &&
                        (_searching || widget.searchFirst || _q.isNotEmpty) &&
                        l.length > 14) {
                      l = l.sublist(0, 14);
                    }
                    if (l.isEmpty) {
                      return Center(
                          child: Text(
                              (app.softLoading || app.loading) ? 'Liste yükleniyor…' : 'İçerik bulunamadı',
                              style: const TextStyle(color: Colors.white54)));
                    }
                    if (!poster) {
                      return ListView.builder(
                        itemCount: l.length,
                        itemBuilder: (context, i) => itemTile(context, l, i),
                      );
                    }
                    return LayoutBuilder(builder: (context, box) {
                      final cols = isWide(box.maxWidth)
                          ? (box.maxWidth ~/ 125).clamp(6, 12)
                          : 5;
                      return GridView.builder(
                        addAutomaticKeepAlives: false,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          childAspectRatio: 0.5,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                        ),
                        itemCount: l.length,
                        itemBuilder: (context, i) => PosterCard(
                          item: l[i],
                          onTap: () => openItem(context, l, i),
                        ),
                      );
                    });
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
