part of 'main.dart';

// =============================================================================
// Film / Dizi ekranı (TV ve yatay telefon düzeni)  —  TiviMate düzeni
//
//  1) KATEGORİ modu (menüler görünür)
//     ┌──────┬──────────────┬──────────────────────────────┐
//     │ Menü │ Kategoriler  │ Seçili kategorinin afişleri   │  (en yukarıdan başlar)
//     └──────┴──────────────┴──────────────────────────────┘
//     Kategoriye OK / Sağ → İÇERİK moduna geçer.
//
//  2) İÇERİK modu (menü, üst bar ve kategori listesi gizli)
//     ┌──────────────────────────────────────────────────────┐
//     │ Odaktaki filmin büyük arka planı + ad, puan, tür,    │
//     │ oyuncular, yönetmen, açıklama                        │
//     │ [afiş][afiş][afiş][afiş] ...  (aşağı kaydırılır)      │
//     └──────────────────────────────────────────────────────┘
//     Afişe OK → Oynat / Fragman / Listem / Detay düğmeleri.
//     Geri: önce düğmeleri kapatır, sonra kategori moduna döner (menüler geri gelir).
//
// Bilgi kaynağı: TMDB (Türkçe, anahtar girildiyse) > panel > Cinemeta (cinemeta.dart).
// =============================================================================

// Geri tuşu: açık aksiyon paneli varsa önce onu kapatır (Shell çağırır).
bool Function()? splitBack;

// Dikey telefon: eski kategori listesi; yatay / TV: yeni bölünmüş ekran.
// Menü / içerik geçiş süresi (yan menü de aynısını kullanır).
const kBrowseAnim = Duration(milliseconds: 320);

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

class _SplitBrowseViewState extends State<SplitBrowseView> with SingleTickerProviderStateMixin {
  // Geçişte yerleşim bir kez kurulur; yalnızca hazır katmanlar kaydırılır (zayıf TV).
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: kBrowseAnim);
  late final Animation<double> _curve =
      CurvedAnimation(parent: _anim, curve: Curves.easeInOutCubic);
  double _railW = 0; // yan menünün genişliği
  // Filmler/Diziler: "Son Eklenenler" ile açılır. Canlı TV'de "Tümü" kalır.
  late String _sel = widget.kind == Kind.live ? '__all' : '__new';
  String? _pendingCat;
  Timer? _catT;
  Timer? _hoverT;
  // Ayrı bildirici: afiş değişince ızgara değil, yalnızca üstteki bilgi alanı yenilenir.
  final ValueNotifier<Channel?> _hover = ValueNotifier<Channel?>(null);
  Channel? _selected;
  // Odaktaki afişin sırası (0'dan); sayaç için. Yalnızca sayaç yenilenir.
  final ValueNotifier<int> _pos = ValueNotifier<int>(0);
  FocusNode? _selNode;
  FocusNode _gridFirst = FocusNode();
  bool _full = false; // içerik modu: menüler gizli
  final ScrollController _gridCtl = ScrollController();
  int _cols = 6;
  double _rowExtent = 300;
  final Map<String, FocusNode> _catNodes = {};
  final ScrollController _catCtl = ScrollController();
  double _catExtent = 0; // bir kategori satırının yüksekliği (alt boşluk dahil)

  String _ck = '';
  List<Channel> _cl = const [];

  @override
  void initState() {
    super.initState();
    splitBack = _onBack;
    _cmLoad();
    Future.microtask(() => browseFull.value = false);
  }

  @override
  void dispose() {
    _catT?.cancel();
    _hoverT?.cancel();
    if (splitBack == _onBack) splitBack = null;
    Future.microtask(() => browseFull.value = false);
    _gridFirst.dispose();
    _gridCtl.dispose();
    _catCtl.dispose();
    _hover.dispose();
    _pos.dispose();
    for (final n in _catNodes.values) {
      n.dispose();
    }
    _anim.dispose();
    super.dispose();
  }

  // ---- durum ------------------------------------------------------------------
  void _enterFull() {
    _flushCat();
    if (_full) return;
    _pos.value = 0;
    setState(() {
      _full = true;
      _selected = null;
      _hover.value = null;
    });
    browseFull.value = true;
    _anim.forward();
    // Kategori bu çağrıda değiştiyse güncel liste bir sonraki karede hazır olur.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _full) _warm(_cl);
    });
    _focusGrid();
  }

  void _exitFull() {
    if (!_full) return;
    // Önizleme ilk satırdan görünsün.
    if (_gridCtl.hasClients) _gridCtl.jumpTo(0);
    setState(() {
      _full = false;
      _selected = null;
      _hover.value = null;
    });
    browseFull.value = false;
    _anim.reverse();
    // Menüler geri geldi: odak seçili kategoriye döner.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final t = _catNodes[_sel];
      if (mounted && t != null && t.context != null) t.requestFocus();
    });
  }

  bool _onBack() {
    if (_selected == null) {
      if (_full) {
        _exitFull();
        return true;
      }
      return false;
    }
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
      if (mounted) _hover.value = null;
      return;
    }
    // Hızlı gezinirken her afişte istek atılmasın.
    _hoverT = Timer(const Duration(milliseconds: 150), () {
      if (mounted) _hover.value = c;
    });
  }

  void _select(Channel c) {
    _selNode = FocusManager.instance.primaryFocus;
    _hoverT?.cancel();
    setState(() {
      _selected = c;
      _hover.value = c;
    });
  }

  // Odaklanan satırı tam olarak üste hizalar: üstteki satırların adları hero'ya taşmaz.
  void _snapRow(int i) {
    if (!_full) return;
    final row = i ~/ _cols;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_gridCtl.hasClients) return;
      final max = _gridCtl.position.maxScrollExtent;
      final to = (row * _rowExtent).clamp(0.0, max).toDouble();
      if ((_gridCtl.offset - to).abs() > 1) {
        _gridCtl.jumpTo(to); // kaydırma animasyonu yok
      }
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
    _pos.value = 0;
    setState(() {
      _sel = key;
      _hover.value = null;
      _selected = null;
      _gridFirst = FocusNode(); // yeni ızgara, yeni ilk-öğe düğümü
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  // Kategoriye odak gelince 300 ms beklemeyle seçilir (TiviMate gibi): hızlı gezinirken
  // aradaki kategorilerin ızgarası hiç kurulmaz; ızgara ad + gri kutularla anında gelir,
  // afişler sonradan yüklenir.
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
    _catT = Timer(const Duration(milliseconds: 300), () {
      final p = _pendingCat;
      if (p != null) _applySel(p);
    });
  }

  void _flushCat() {
    _catT?.cancel();
    final p = _pendingCat;
    if (p != null) _applySel(p);
  }

  // ---- kategori listesinde yukarı / aşağı ------------------------------------------
  // Tuşa basılı tutulunca varsayılan odak gezintisi, henüz kurulmamış (ekran dışı) alttaki
  // satırı bulamayıp odağı sağdaki afişlere atıyordu ve liste aşağı kaymıyordu. Burada
  // sıradaki satır doğrudan listeden seçilir, gerekirse kaydırılıp kurulur; odak listede kalır.
  KeyEventResult _catKey(KeyEvent e, List<_CatRow> rows) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final down = e.logicalKey == LogicalKeyboardKey.arrowDown;
    final up = e.logicalKey == LogicalKeyboardKey.arrowUp;
    if (!down && !up) return KeyEventResult.ignored;
    var cur = -1;
    for (var i = 0; i < rows.length; i++) {
      if (_catNodes[rows[i].key]?.hasPrimaryFocus ?? false) {
        cur = i;
        break;
      }
    }
    if (cur < 0) return KeyEventResult.ignored;
    final next = cur + (down ? 1 : -1);
    if (next < 0) {
      // En üstte: tek basışta başlığa/aramaya çıkılır; basılı tutmak odağı listeden atmaz.
      return e is KeyDownEvent ? KeyEventResult.ignored : KeyEventResult.handled;
    }
    if (next >= rows.length) return KeyEventResult.handled; // en altta yerinde kal
    _focusCat(rows, cur, next, down);
    return KeyEventResult.handled;
  }

  void _focusCat(List<_CatRow> rows, int cur, int next, bool down) {
    final h = _catNodes[rows[cur].key]?.context?.size?.height;
    if (h != null && h > 0) _catExtent = h + 4; // satırın altında 4 px boşluk var
    final n = _catNodes.putIfAbsent(rows[next].key, () => FocusNode());
    final policy = down
        ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
        : ScrollPositionAlignmentPolicy.keepVisibleAtStart;
    final ctx = n.context;
    if (ctx != null) {
      n.requestFocus();
      Scrollable.ensureVisible(ctx,
          duration: Duration.zero, alignmentPolicy: policy);
      return;
    }
    // Satır henüz kurulmadı: tahmini konuma atla, kurulunca odakla.
    if (!_catCtl.hasClients || _catExtent <= 0) return;
    final pos = _catCtl.position;
    final to = (next * _catExtent - pos.viewportDimension / 2)
        .clamp(0.0, pos.maxScrollExtent)
        .toDouble();
    _catCtl.jumpTo(to);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = n.context;
      if (!mounted || c == null) return;
      n.requestFocus();
      Scrollable.ensureVisible(c, duration: Duration.zero, alignmentPolicy: policy);
    });
  }

  void _focusGrid() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _gridFirst.context != null) _gridFirst.requestFocus();
    });
  }

  KeyEventResult _gridLeft(FocusNode n, KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (_full) {
        _exitFull();
        return KeyEventResult.handled;
      }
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
    final List<Channel> l;
    if (_sel == '__cont') {
      l = cont;
    } else if (_sel == '__new') {
      l = app.newest(widget.kind);
    } else {
      l = app.sortedGroup(widget.kind, _sel == '__all' ? null : _sel, sort);
    }
    _ck = key;
    _cl = l;
    // Sol listede gezerken (önizleme) ağ isteği yok; ön yükleme yalnızca tam ekranda.
    if (_full) _warm(l);
    return l;
  }

  // Tam ekran ızgara için afiş indirme + Cinemeta puan sorguları (önizlemede çalışmaz).
  void _warm(List<Channel> l) {
    prefetchPosters(l);
    // Puan sorguları afişlerin indirilmesiyle yarışmasın: biraz sonra başlar.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _full && identical(_cl, l)) prefetchRatings(l, count: 24);
    });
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
        // Seçili kategori gizlendi / devam listesi boşaldı ise "Tümü"ne dön.
        final dflt = widget.kind == Kind.live ? '__all' : '__new';
        if (_sel == '__cont' && cont.isEmpty) _sel = dflt;
        if (_sel != '__cont' &&
            _sel != '__all' &&
            _sel != '__new' &&
            !cats.any((c) => c.name == _sel)) {
          _sel = dflt;
        }
        // Son Eklenenler boşsa (hepsi gizli kategorilerdeyse) ilk kategoriye geç.
        if (_sel == '__new' &&
            app.newest(widget.kind).isEmpty &&
            cats.isNotEmpty) {
          _sel = cats.first.name;
        }
        final items = _items(cont);
        return LayoutBuilder(builder: (context, box) {
          // Ölçüler ekrandan alınır: menü kayarken genişlik değişse de ızgara yeniden
          // dizilmez, yalnızca kayar (zayıf TV'de akıcı geçiş için).
          final mq = MediaQuery.of(context);
          final pad = mq.padding;
          final screenW = mq.size.width;
          final leftW = (screenW * 0.24).clamp(180.0, 280.0).toDouble();
          final topH = (box.maxHeight * 0.50).clamp(170.0, 340.0).toDouble();
          final gridW = screenW - 32 - pad.left - pad.right;
          // Izgaranın sağdaki boşluğa taşan kısmı: noktalar ekranın en sağında durur.
          final edge = 16 + pad.right;
          final grid = Padding(
            padding: const EdgeInsets.only(left: 16),
            child: _gridPane(items, full: _full, edge: edge),
          );
          if (!_full) _railW = math.max(0.0, screenW - box.maxWidth);
          final dist = leftW + _railW;
          // Yerleşim son konumdadır; bu değer eski konumdan oraya kaydırır.
          double dx() => _full ? (1 - _curve.value) * dist : -_curve.value * dist;
          final base = _full ? 0.0 : leftW;
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              // Üstte odaktaki (kategoride: ilk) filmin görseli ve bilgisi.
              RepaintBoundary(
                child: ValueListenableBuilder<Channel?>(
                  valueListenable: _hover,
                  builder: (context, hover, _) {
                    final shown = _selected ??
                        hover ??
                        (items.isNotEmpty ? items.first : null);
                    if (shown == null) return const SizedBox.expand();
                    return _HeroLayer(
                      item: shown,
                      locked: _selected != null,
                      showActions: _full,
                      anim: _curve,
                      dx: dx,
                      left: base,
                      textW: (screenW - leftW) * 0.68,
                      topH: topH,
                      pad: pad,
                    );
                  },
                ),
              ),
              Positioned(
                left: base + pad.left,
                top: topH + pad.top,
                bottom: 8 + pad.bottom,
                width: gridW + 16 + edge,
                child: _Slide(anim: _curve, dx: dx, child: grid),
              ),
              // Sayaç: afişlerin sağ üstünde "kaçıncı | toplam".
              if (_full && items.isNotEmpty)
                Positioned(
                  right: 20 + pad.right,
                  top: topH + pad.top - 24,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<int>(
                      valueListenable: _pos,
                      builder: (context, i, _) => Text(
                        '${math.min(i + 1, items.length)} | ${items.length}',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            shadows: [Shadow(blurRadius: 6, color: Colors.black)]),
                      ),
                    ),
                  ),
                ),
              // Kategoriler: içerik moduna geçince sola kayarak gizlenir.
              Positioned(
                left: 12 + pad.left,
                top: 6 + pad.top,
                bottom: 8 + pad.bottom,
                width: leftW - 12,
                child: ExcludeFocus(
                  excluding: _full,
                  child: AnimatedBuilder(
                    animation: _curve,
                    child: RepaintBoundary(child: _catPane(cats, cont, total)),
                    builder: (context, child) => Offstage(
                      offstage: _full && _anim.isCompleted,
                      child: Transform.translate(
                        // Girişte menü hemen gizlendiği için railW kadar sağdan başlar.
                        offset: Offset(
                            (_full ? _railW : 0) -
                                (leftW + 12 + pad.left + _railW) * _curve.value,
                            0),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        });
      },
    );
  }

  // ---- sol: kategoriler -----------------------------------------------------------
  Widget _catPane(List<CatInfo> cats, List<Channel> cont, int total) {
    final rows = <_CatRow>[
      if (cont.isNotEmpty) _CatRow('__cont', 'Kaldığın Yerden Devam Et', cont.length),
      if (widget.kind == Kind.live)
        _CatRow('__all', 'Tümü', total)
      else if (app.newest(widget.kind).isNotEmpty)
        _CatRow('__new', 'Son Eklenenler', app.newest(widget.kind).length),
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
                PopupMenuItem(value: 'hide', child: Row(children: [Icon(Icons.visibility_outlined, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Kategorileri gizle / göster')])),
                PopupMenuItem(value: 'sort', child: Row(children: [Icon(Icons.format_list_numbered, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Kategori sıralaması')])),
                PopupMenuItem(value: 'isort', child: Row(children: [Icon(Icons.sort, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Afişleri sırala')])),
                PopupMenuItem(value: 'reload', child: Row(children: [Icon(Icons.refresh, size: 20, color: Colors.white70), SizedBox(width: 12), Text('Listeyi yenile')])),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (node, e) => _catKey(e, rows),
            child: ScrollConfiguration(
            // Kategorilerin yanında kaydırma noktaları gösterilmez.
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: ListView.builder(
            controller: _catCtl,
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
                  _enterFull();
                },
                onRight: () {
                  _flushCat();
                  _enterFull();
                },
                onLong: r.cat == null
                    ? null
                    : () => CategoriesView(kind: kind)._menu(context, r.cat!),
              );
            },
          ),
          ),
          ),
        ),
      ],
    );
  }

  // ---- sağ: afiş ızgarası -----------------------------------------------------------
  Widget _gridPane(List<Channel> items,
      {required bool full, required double edge}) {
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
      final w = box.maxWidth - edge; // afiş hesabı boşluk hariç
      const gap = 12.0;
      // İçerik modunda bilgi alanı büyük: sütun sayısı, afiş tam sığacak şekilde seçilir.
      // İki modda aynı dizilim: geçişte afişler yeniden boyutlanmaz.
      final cols = ((w - 8 + gap) / (math.max(60.0, (box.maxHeight - 8) / 1.5) + gap))
              .ceil()
              .clamp(6, 10)
              .toInt();
      final cellW = (w - 8 - gap * (cols - 1)) / cols;
      final aspect = cellW / (cellW * 1.5 + 44);
      _cols = cols;
      _rowExtent = cellW * 1.5 + 44 + 12;
      final grid = GridView.builder(
        key: ValueKey('grid$_sel'),
        controller: _gridCtl,
        addAutomaticKeepAlives: false,
        cacheExtent: 400, // sonraki satırların afişleri önceden yüklensin
        padding: EdgeInsets.fromLTRB(4, 4, 4 + edge, 16),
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
            fetchMeta: full, // önizlemede Cinemeta araması yok (yalnızca önbellek)
            progress: contMode ? app.progressFrac(c.url) : null,
            focusNode: i == 0 ? _gridFirst : null,
            onKey: (i % cols == 0) ? _gridLeft : null,
            onFocus: () {
              _pos.value = i;
              _onItemFocus(c);
              _snapRow(i);
            },
            onTap: () {
              _pos.value = i; // dokunmatik ekranda odak olayı gelmeyebilir
              if (!full) {
                // Kategori modunda afişe dokunmak içerik moduna geçirir.
                _enterFull();
                _pos.value = i; // _enterFull sayacı sıfırlar
                if (contMode) {
                  openChannel(context, [c], 0);
                } else {
                  _select(c);
                }
                return;
              }
              if (contMode) {
                openChannel(context, [c], 0);
              } else {
                _select(c);
              }
            },
          );
        },
      );
      // Kategori modunda afişler yalnızca önizleme: odak kategori listesinde kalır.
      return ClipRect(child: ExcludeFocus(excluding: !full, child: grid));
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
          child: CatExpand(
        focused: _f,
        label: widget.row.label,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        reserved: 75,
        radius: 18,
        child: Container(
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
      ),
    );
  }
}

// İçerik modunun arka planı: odaktaki filmin büyük görseli + bilgi.
// locked = afişe basıldı: aksiyon düğmeleri (Oynat / Fragman / Listem / Detay) görünür.
class _HeroLayer extends StatefulWidget {
  final Channel item;
  final bool locked;
  final double topH;
  final EdgeInsets pad;
  final bool showActions;
  final Animation<double> anim;
  final double Function() dx;
  final double left; // kategori menüsünün kapladığı pay
  final double textW; // sabit: kayarken yazı yeniden sarılmaz
  const _HeroLayer(
      {required this.item,
      required this.locked,
      required this.topH,
      required this.showActions,
      required this.anim,
      required this.dx,
      required this.left,
      required this.textW,
      this.pad = EdgeInsets.zero});
  @override
  State<_HeroLayer> createState() => _HeroLayerState();
}

class _HeroLayerState extends State<_HeroLayer> {
  CmMeta? _m;
  // Arka plan görseli: yenisi belli olana kadar öncekisi ekranda kalır.
  String _bg = '';
  Timer? _bgT;
  final FocusNode _playNode = FocusNode();

  void _focusPlay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _playNode.context != null) _playNode.requestFocus();
    });
  }

  @override
  void initState() {
    super.initState();
    _loadMeta();
    if (widget.locked) _focusPlay();
  }

  // Büyük görsel tek kaynaktan: panelde varsa o, yoksa son (kesin) sonuç.
  // Ara sonuçların görseli kullanılmaz; böylece aynı filmde görsel iki kez değişmez.
  String _panelBg = '';

  String _panelBackdrop(Map<String, dynamic> p) =>
      _panelAsMeta(p)?.background ?? '';

  void _loadMeta() {
    final it = widget.item;
    _m = cmCached(it);
    _panelBg = _panelBackdrop(_panelCache[_itemKey(it)] ?? <String, dynamic>{});
    final done = _cmFullCache['${_metaKey(it)}|${isEn ? 'en' : 'tr'}'];
    final ready = _panelBg.isNotEmpty ? _panelBg : (done?.background ?? '');
    // Görsel çok gecikirse başka içeriğin görseli ekranda kalmasın.
    _bgT?.cancel();
    if (ready.startsWith('http')) {
      _bg = ready;
    } else {
      _bgT = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _bg = '');
      });
    }
    bool same() => mounted && widget.item.url == it.url;

    if (_panelBg.isEmpty) {
      _panelInfo(it, high: true).then((p) {
        final b = _panelBackdrop(p);
        if (!same() || b.isEmpty) return;
        _bgT?.cancel();
        setState(() => _bg = _panelBg = b);
      }, onError: (_) {});
    }

    // Geç gelen yanıt başka bir afişin üstüne yazılmasın.
    void show(CmMeta m) {
      if (same()) {
        setState(() => _m = m);
        cmArrived.value = ''; // aynı adres tekrar gelse de haber verilsin
        cmArrived.value = it.url;
      }
    }

    cmFull(it, partial: show).then((m) {
      if (m != null) show(m);
      if (!same() || _panelBg.isNotEmpty) return;
      _bgT?.cancel();
      final b = m?.background ?? '';
      setState(() => _bg = b.startsWith('http') ? b : '');
    });
  }

  @override
  void didUpdateWidget(covariant _HeroLayer old) {
    super.didUpdateWidget(old);
    if (widget.item.url != old.item.url) _loadMeta();
    if (widget.locked && !old.locked) _focusPlay();
  }

  @override
  void dispose() {
    _bgT?.cancel();
    _playNode.dispose();
    super.dispose();
  }

  Widget _actions(BuildContext context, Channel it, CmMeta? cm) {
    final isSeries = it.kind == Kind.series;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final resume = !isSeries && app.resumeOf(it.url) != null;
        return _dRow([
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
          _DChip(
            label: 'Detay',
            icon: Icons.info_outline,
            onTap: () => openItem(context, [it], 0),
          ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final m = _m;
    final isSeries = it.kind == Kind.series;
    final bg = _bg;
    final rate = (m != null && m.rating > 0) ? m.rating : ratingCached(it);
    final sp = _splitTitle(it.name);
    final baseTitle = sp[0].isNotEmpty ? sp[0] : it.name;
    final year = (m != null && m.year.isNotEmpty) ? m.year : sp[1];
    final title = year.isEmpty ? baseTitle : '$baseTitle ($year)';
    final panel = _panelCache[_itemKey(it)] ?? <String, dynamic>{};
    final plot = (m != null && m.desc.isNotEmpty)
        ? m.desc
        : _ms(panel, ['plot', 'description']);
    final u = (MediaQuery.of(context).size.width / 960).clamp(0.85, 1.5).toDouble();

    return Stack(
      fit: StackFit.expand,
      children: [
        // Zemin saydam (tema arka planı görünür); görsel yalnızca üst sağda (tam ekran katman yok).
        // Her zaman ağaçta kalır: eski görselden yenisine yumuşak geçilebilsin.
        Positioned(
          top: 0,
          right: 0,
          height: widget.topH + widget.pad.top,
          width: MediaQuery.of(context).size.width * 0.5,
          child: RepaintBoundary(child: _HeroBg(url: bg)),
        ),
        Align(
          alignment: Alignment.topLeft,
          child: _Slide(anim: widget.anim, dx: widget.dx, child: SizedBox(
            height: widget.topH + widget.pad.top,
            width: widget.left + widget.pad.left + widget.textW + 32,
            child: Padding(
                padding: EdgeInsets.fromLTRB(24 + widget.pad.left + widget.left,
                    14 * u + widget.pad.top, 8, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 26 * u,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            shadows: const [
                              Shadow(blurRadius: 8, color: Colors.black87)
                            ])),
                    SizedBox(height: 4 * u),
                    _dMeta(
                      isSeries ? 'Dizi' : 'Film',
                      '',
                      _fmtDur(m?.runtimeMinutes ?? ''),
                      _fmtRate(rate > 0 ? rate.toStringAsFixed(1) : ''),
                    ),
                    _genreLine(m == null ? '' : m.genres.join(', ')),
                    if (m != null && m.cast.isNotEmpty)
                      Text('${tr('Oyuncular')}: ${m.cast.take(5).join(', ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12 * u, color: Colors.white70)),
                    if (m != null && m.director.isNotEmpty)
                      Text('${tr('Yönetmen')}: ${m.director.join(', ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12 * u, color: Colors.white70)),
                    // Açıklama kalan yüksekliğe göre: yarım satır kesilmez.
                    Expanded(
                      child: LayoutBuilder(builder: (context, c) {
                        final fs = 12.5 * u;
                        final line =
                            MediaQuery.textScalerOf(context).scale(fs) * 1.3;
                        final lines = ((c.maxHeight - 6) / line).floor();
                        if (plot.isEmpty || lines < 1) {
                          return const SizedBox();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(plot,
                              maxLines: lines,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: fs,
                                  height: 1.3,
                                  color: Colors.white,
                                  shadows: const [
                                    Shadow(
                                        blurRadius: 6, color: Colors.black87)
                                  ])),
                        );
                      }),
                    ),
                    // Düğmelere altta yer ayrılır.
                    if (widget.showActions) const SizedBox(height: 64),
                  ],
                ),
              ),
          ),
        )),
        // Tüm düğmeler her zaman görünür (dar ekranda birlikte küçülür).
        if (widget.showActions)
          Positioned(
            top: widget.topH + widget.pad.top - 64,
            left: 24 + widget.pad.left + widget.left,
            right: 16 + widget.pad.right,
            height: 60,
            child: _Slide(
              anim: widget.anim,
              dx: widget.dx,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: _actions(context, it, m),
              ),
            ),
          ),
      ],
    );
  }
}

// Çocuğu yeniden kurmadan / boyamadan yatay kaydırır.
class _Slide extends StatelessWidget {
  final Animation<double> anim;
  final double Function() dx;
  final Widget child;
  const _Slide({required this.anim, required this.dx, required this.child});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: anim,
        child: RepaintBoundary(child: child),
        builder: (context, child) =>
            Transform.translate(offset: Offset(dx(), 0), child: child),
      );
}

// Büyük görsel: yenisi belleğe indikten SONRA eskisinin üstünde yavaşça belirir.
// Zayıf TV için: tek maske, Image.opacity (ek katman yok), en çok iki görsel.
class _HeroBg extends StatefulWidget {
  final String url; // boş: görsel yumuşakça kaybolur
  const _HeroBg({required this.url});
  @override
  State<_HeroBg> createState() => _HeroBgState();
}

class _HeroBgState extends State<_HeroBg> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 350));
  late final Animation<double> _fade =
      CurvedAnimation(parent: _c, curve: Curves.easeInOut);
  String _cur = '';
  String _prev = '';

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (!mounted) return;
      if (s == AnimationStatus.completed && _prev.isNotEmpty) {
        setState(() => _prev = ''); // alttaki eski görsel artık çizilmez
      } else if (s == AnimationStatus.dismissed && _cur.isNotEmpty) {
        setState(() => _cur = '');
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant _HeroBg old) {
    super.didUpdateWidget(old);
    if (widget.url != old.url) _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  ImageProvider _provider(String url) => ResizeImage(
      DiskImage(url.replaceFirstMapped(
          RegExp(r'(image\.tmdb\.org/t/p/)(original|w1280)/'),
          (m) => '${m[1]}w780/')),
      width: 640);

  Future<void> _load() async {
    if (!mounted) return;
    final want = widget.url;
    var failed = want.isEmpty;
    if (!failed) {
      await precacheImage(_provider(want), context,
          onError: (_, __) => failed = true);
      // Bu arada başka filme geçildiyse eski yanıt yok sayılır.
      if (!mounted || widget.url != want) return;
    }
    if (failed) {
      if (_cur.isEmpty) return;
      setState(() => _prev = '');
      _c.reverse();
    } else if (want == _cur) {
      _c.forward();
    } else {
      setState(() {
        _prev = _cur;
        _cur = want;
      });
      _c.forward(from: 0);
    }
  }

  Widget _img(String url, Animation<double>? opacity) => Image(
      key: ValueKey(url),
      image: _provider(url),
      fit: BoxFit.cover,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      opacity: opacity,
      errorBuilder: (_, __, ___) => const SizedBox());

  @override
  Widget build(BuildContext context) {
    if (_cur.isEmpty) return const SizedBox();
    // Görsel sola doğru saydamlaşır: siyah perde yok.
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        colors: [Color(0x00000000), Color(0xFF000000)],
      ).createShader(r),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_prev.isNotEmpty) _img(_prev, null),
          _img(_cur, _fade),
        ],
      ),
    );
  }
}
