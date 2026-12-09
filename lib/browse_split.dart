part of 'main.dart';

// =============================================================================
// Film / Dizi ekranı (TV ve yatay telefon düzeni)
//
//   ┌───────────────────────────────────────────────────────────┐
//   │  TREND (büyük afişler)  — bir afişe odaklanınca/yaklaşınca │
//   │  yerini büyük afiş + puan + tür + açıklama paneli alır     │
//   ├──────────────┬────────────────────────────────────────────┤
//   │ Kategoriler  │  Seçili kategorinin afişleri (ızgara)       │
//   └──────────────┴────────────────────────────────────────────┘
//
// Odak (hover): üstte büyük afiş + bilgi (Cinemeta).
// Tıklama     : afiş sabit kalır, altında Oynat / Fragman / İzleme Listesi / Favori.
// Geri        : aksiyon panelini kapatır, odak tıklanan afişe döner.
// Tüm afiş ve bilgiler yalnızca Cinemeta'dan gelir (cinemeta.dart).
// =============================================================================

// Geri tuşu: açık aksiyon paneli varsa önce onu kapatır (Shell çağırır).
bool Function()? splitBack;

// Dikey telefon: eski kategori listesi; yatay / TV: yeni bölünmüş ekran.
class SplitBrowseGate extends StatelessWidget {
  final Kind kind;
  const SplitBrowseGate({super.key, required this.kind});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = isWide(box.maxWidth) || box.maxWidth > box.maxHeight;
      return wide ? SplitBrowseView(kind: kind) : CategoriesView(kind: kind);
    });
  }
}

class _CatRow {
  final String key; // '__cont', '__all' ya da kategori adı
  final String label;
  final int count;
  final CatInfo? cat;
  const _CatRow(this.key, this.label, this.count, [this.cat]);
}

class SplitBrowseView extends StatefulWidget {
  final Kind kind;
  const SplitBrowseView({super.key, required this.kind});
  @override
  State<SplitBrowseView> createState() => _SplitBrowseViewState();
}

class _SplitBrowseViewState extends State<SplitBrowseView> {
  String _sel = '__all';
  String? _pendingCat;
  Timer? _catT;
  Timer? _hoverT;
  Channel? _hover;
  Channel? _selected;
  FocusNode? _selNode;
  FocusNode _gridFirst = FocusNode();
  final Map<String, FocusNode> _catNodes = {};

  String _ck = '';
  List<Channel> _cl = const [];

  @override
  void initState() {
    super.initState();
    splitBack = _onBack;
    _cmLoad();
  }

  @override
  void dispose() {
    _catT?.cancel();
    _hoverT?.cancel();
    if (splitBack == _onBack) splitBack = null;
    _gridFirst.dispose();
    for (final n in _catNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  // ---- durum ------------------------------------------------------------------
  bool _onBack() {
    if (_selected == null) return false;
    final n = _selNode;
    _selNode = null;
    setState(() => _selected = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (n != null && n.context != null) n.requestFocus();
    });
    return true;
  }

  void _setHover(Channel? c) {
    _hoverT?.cancel();
    if (c == null) {
      if (_hover != null && mounted) setState(() => _hover = null);
      return;
    }
    // Hızlı gezinirken her afişte istek atılmasın.
    _hoverT = Timer(const Duration(milliseconds: 160), () {
      if (mounted) setState(() => _hover = c);
    });
  }

  void _select(Channel c) {
    _selNode = FocusManager.instance.primaryFocus;
    _hoverT?.cancel();
    setState(() {
      _selected = c;
      _hover = c;
    });
  }

  void _onItemFocus(Channel c) {
    final s = _selected;
    if (s != null && s.url != c.url) setState(() => _selected = null);
    _setHover(c);
  }

  void _applySel(String key) {
    _pendingCat = null;
    if (!mounted) return;
    final old = _gridFirst;
    setState(() {
      _sel = key;
      _hover = null;
      _selected = null;
      _gridFirst = FocusNode(); // yeni ızgara, yeni ilk-öğe düğümü
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  // Kategoriye odak gelince kısa beklemeyle seçilir (hızlı gezinirken ızgara yenilenmesin).
  void _selectCat(String key, {bool immediate = false}) {
    _catT?.cancel();
    _setHover(null);
    if (_selected != null) setState(() => _selected = null);
    if (key == _sel) {
      _pendingCat = null;
      return;
    }
    _pendingCat = key;
    if (immediate) {
      _applySel(key);
      return;
    }
    _catT = Timer(const Duration(milliseconds: 220), () {
      final p = _pendingCat;
      if (p != null) _applySel(p);
    });
  }

  void _flushCat() {
    _catT?.cancel();
    final p = _pendingCat;
    if (p != null) _applySel(p);
  }

  void _focusGrid() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _gridFirst.context != null) _gridFirst.requestFocus();
    });
  }

  KeyEventResult _gridLeft(FocusNode n, KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      final t = _catNodes[_sel];
      if (t != null && t.context != null) {
        t.requestFocus();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _push(Widget p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));

  // ---- liste ------------------------------------------------------------------
  List<Channel> _items(List<Channel> cont) {
    final sort = app.s('sort_${widget.kind.name}', 'default');
    final key = '$_sel|$sort|${app.rev}|${cont.length}';
    if (key == _ck) return _cl;
    List<Channel> l;
    if (_sel == '__cont') {
      l = cont;
    } else if (_sel == '__all') {
      l = app.inGroup(widget.kind, null);
    } else {
      l = app.inGroup(widget.kind, _sel);
    }
    if (_sel != '__cont') {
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
    prefetchRatings(l, count: 24);
    return l;
  }

  // ---- görünüm ----------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final total = app.count(widget.kind);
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
        final cats = app.categories(widget.kind);
        final cont = app.continueItems(widget.kind);
        final trend = app.trend(widget.kind);
        // Seçili kategori gizlendi / devam listesi boşaldı ise "Tümü"ne dön.
        if (_sel == '__cont' && cont.isEmpty) _sel = '__all';
        if (_sel != '__cont' &&
            _sel != '__all' &&
            !cats.any((c) => c.name == _sel)) {
          _sel = '__all';
        }
        final items = _items(cont);
        final shown = _selected ?? _hover;
        return LayoutBuilder(builder: (context, box) {
          final topH = (trend.isNotEmpty || shown != null)
              ? (box.maxHeight * 0.44).clamp(170.0, 340.0).toDouble()
              : 0.0;
          final leftW = (box.maxWidth * 0.24).clamp(190.0, 300.0).toDouble();
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              children: [
                if (topH > 0)
                  SizedBox(
                    height: topH,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: shown != null
                          ? _SplitHero(
                              key: ValueKey('${shown.url}|${_selected != null}'),
                              item: shown,
                              locked: _selected != null,
                            )
                          : KeyedSubtree(
                              key: const ValueKey('trend'),
                              child: _trendRow(topH, trend),
                            ),
                    ),
                  ),
                if (topH > 0) const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: leftW, child: _catPane(cats, cont, total)),
                      const SizedBox(width: 12),
                      Expanded(child: _gridPane(items)),
                    ],
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  Widget _trendRow(double h, List<Channel> trend) {
    final title = widget.kind == Kind.movie ? 'Trend Filmler' : 'Trend Diziler';
    final pw = (h - 34) * 2 / 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 0, 6),
          child: Text(title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: trend.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: pw,
              child: PosterCard(
                key: ValueKey('t${trend[i].url}'),
                item: trend[i],
                rank: i + 1,
                showTitle: false,
                cacheWidth: 360,
                onFocus: () {
                  if (_selected != null) setState(() => _selected = null);
                  _setHover(null);
                },
                onTap: () => _select(trend[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---- sol: kategoriler -----------------------------------------------------------
  Widget _catPane(List<CatInfo> cats, List<Channel> cont, int total) {
    final rows = <_CatRow>[
      if (cont.isNotEmpty) _CatRow('__cont', 'Kaldığın Yerden Devam Et', cont.length),
      _CatRow('__all', 'Tümü', total),
      for (final c in cats) _CatRow(c.name, c.name, c.count, c),
    ];
    final kind = widget.kind;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Tüm Kategoriler',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.favorite, color: Color(0xFFFF3B5C), size: 21),
              onPressed: () =>
                  _push(ItemsPage(kind: kind, special: 'fav', title: 'Favoriler')),
            ),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: const Icon(Icons.search, size: 21),
              onPressed: () => _push(ItemsPage(kind: kind, searchFirst: true)),
            ),
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.more_horiz, size: 21),
              onSelected: (v) {
                if (v == 'hide') {
                  _push(CategoryPickerPage(title: 'Kategorileri gizle', kind: kind));
                } else if (v == 'sort') {
                  chooseOption(context, 'Kategori sıralaması',
                      'cat_sort_${kind.name}', kSortOpts, 'default');
                } else if (v == 'isort') {
                  showSortSheet(context, kind);
                } else {
                  app.load();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'hide', child: Text('Kategorileri gizle / göster')),
                PopupMenuItem(value: 'sort', child: Text('Kategori sıralaması')),
                PopupMenuItem(value: 'isort', child: Text('Afişleri sırala')),
                PopupMenuItem(value: 'reload', child: Text('Listeyi yenile')),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final r = rows[i];
              return _CatTile(
                key: ValueKey('c${r.key}'),
                row: r,
                selected: _sel == r.key,
                focusNode: _catNodes.putIfAbsent(r.key, () => FocusNode()),
                onFocus: () => _selectCat(r.key),
                onTap: () {
                  _selectCat(r.key, immediate: true);
                  _focusGrid();
                },
                onRight: () {
                  _flushCat();
                  _focusGrid();
                },
                onLong: r.cat == null
                    ? null
                    : () => CategoriesView(kind: kind)._menu(context, r.cat!),
              );
            },
          ),
        ),
      ],
    );
  }

  // ---- sağ: afiş ızgarası -----------------------------------------------------------
  Widget _gridPane(List<Channel> items) {
    if (items.isEmpty) {
      return Center(
          child: Text(
              (app.softLoading || app.loading)
                  ? 'Liste yükleniyor…'
                  : 'İçerik bulunamadı',
              style: const TextStyle(color: Colors.white54)));
    }
    final contMode = _sel == '__cont';
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final cols = math.min(8, math.max(3, (w / 150).floor()));
      const gap = 12.0;
      final cellW = (w - 8 - gap * (cols - 1)) / cols;
      final aspect = cellW / (cellW * 1.5 + 44);
      return GridView.builder(
        key: ValueKey('grid$_sel'),
        addAutomaticKeepAlives: false,
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: aspect,
          crossAxisSpacing: gap,
          mainAxisSpacing: 12,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final c = items[i];
          return PosterCard(
            key: ValueKey(c.url),
            item: c,
            cacheWidth: 300,
            progress: contMode ? app.progressFrac(c.url) : null,
            focusNode: i == 0 ? _gridFirst : null,
            onKey: (i % cols == 0) ? _gridLeft : null,
            onFocus: () => _onItemFocus(c),
            onTap: () {
              if (contMode) {
                openChannel(context, [c], 0);
              } else {
                _select(c);
              }
            },
          );
        },
      );
    });
  }
}

// Sol listedeki kategori satırı.
class _CatTile extends StatefulWidget {
  final _CatRow row;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onFocus;
  final VoidCallback onTap;
  final VoidCallback onRight;
  final VoidCallback? onLong;
  const _CatTile({
    super.key,
    required this.row,
    required this.selected,
    required this.focusNode,
    required this.onFocus,
    required this.onTap,
    required this.onRight,
    this.onLong,
  });
  @override
  State<_CatTile> createState() => _CatTileState();
}

class _CatTileState extends State<_CatTile> {
  bool _f = false;

  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: LongSelect(
        onTap: widget.onTap,
        onLong: widget.onLong,
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, e) {
            if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.arrowRight) {
              widget.onRight();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: sel ? kSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: _f ? kAccent : Colors.transparent, width: 2.5),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                focusNode: widget.focusNode,
                borderRadius: BorderRadius.circular(18),
                onFocusChange: (v) {
                  setState(() => _f = v);
                  if (v) widget.onFocus();
                },
                onTap: widget.onTap,
                onLongPress: widget.onLong,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(widget.row.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: sel ? kAccent : Colors.white)),
                      ),
                      const SizedBox(width: 6),
                      Text(kfmt(widget.row.count),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white38)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Üstteki büyük afiş + bilgi paneli. locked = tıklandı: afiş sabit, aksiyon düğmeleri görünür.
class _SplitHero extends StatefulWidget {
  final Channel item;
  final bool locked;
  const _SplitHero({super.key, required this.item, required this.locked});
  @override
  State<_SplitHero> createState() => _SplitHeroState();
}

class _SplitHeroState extends State<_SplitHero> {
  CmMeta? _m;
  final FocusNode _playNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _m = cmCached(widget.item);
    cmFull(widget.item).then((m) {
      if (mounted && m != null) setState(() => _m = m);
    });
    if (widget.locked) {
      // Aksiyon paneli açılınca odak "Oynat" düğmesine geçer.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _playNode.context != null) _playNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _playNode.dispose();
    super.dispose();
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text('$k: $v',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Colors.white70)),
      );

  Widget _actions(BuildContext context, Channel it, CmMeta? cm) {
    final isSeries = it.kind == Kind.series;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final resume = !isSeries && app.resumeOf(it.url) != null;
        return _dChips([
          _DChip(
            label: isSeries ? 'Bölümler' : (resume ? 'Devam et' : 'Oynat'),
            icon: isSeries
                ? Icons.video_library_outlined
                : (resume ? Icons.play_circle_outline : Icons.play_arrow),
            primary: true,
            focusNode: _playNode,
            onTap: () {
              if (isSeries) {
                openItem(context, [it], 0);
              } else {
                openChannel(context, [it], 0);
              }
            },
          ),
          _trailerChip({'youtube_trailer': cm?.trailer ?? ''}, it),
          _myListBtn(it),
          _favChip(it),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final m = _m;
    final isSeries = it.kind == Kind.series;
    final posterUrl = (m != null && m.poster.isNotEmpty)
        ? cmPoster(m.poster, 'large')
        : it.logo;
    final bg = m?.background ?? '';
    final rate = (m != null && m.rating > 0) ? m.rating : ratingCached(it);
    final sp = _splitTitle(it.name);
    final baseTitle = sp[0].isNotEmpty ? sp[0] : it.name;
    final year = (m != null && m.year.isNotEmpty) ? m.year : sp[1];
    final title = year.isEmpty ? baseTitle : '$baseTitle ($year)';
    final panel = _panelCache[_ageKey(it)] ?? <String, dynamic>{};
    final plot = (m != null && m.desc.isNotEmpty)
        ? m.desc
        : _ms(panel, ['plot', 'description']);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF101018)),
          if (bg.startsWith('http'))
            Opacity(
              opacity: 0.35,
              child: Image.network(bg,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 900,
                  errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xF00B0B10), Color(0x990B0B10)],
              ),
            ),
          ),
          LayoutBuilder(builder: (context, box) {
            final ph = math.max(100.0, box.maxHeight - 20);
            final pw = ph * 2 / 3;
            return Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: pw,
                    height: ph,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: widget.locked ? kAccent : Colors.white24,
                            width: widget.locked ? 3 : 1),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: posterImg(posterUrl, cacheWidth: 480),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRect(
                            child: SingleChildScrollView(
                              physics: const NeverScrollableScrollPhysics(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 6),
                                  _dMeta(
                                    isSeries ? 'Dizi' : 'Film',
                                    '',
                                    _fmtDur(m?.runtimeMinutes ?? ''),
                                    _fmtRate(
                                        rate > 0 ? rate.toStringAsFixed(1) : ''),
                                  ),
                                  _genreLine(m == null ? '' : m.genres.join(', ')),
                                  if (m != null && m.cast.isNotEmpty)
                                    _kv('Oyuncular', m.cast.take(5).join(', ')),
                                  if (m != null && m.director.isNotEmpty)
                                    _kv('Yönetmen', m.director.join(', ')),
                                  if (plot.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(plot,
                                          maxLines: widget.locked ? 3 : 5,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 13.5,
                                              height: 1.35,
                                              color: Colors.white70)),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (widget.locked)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: _actions(context, it, m),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
