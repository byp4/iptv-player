part of 'main.dart';

class _Tab {
  final String id;
  final String label;
  final IconData icon;
  _Tab(this.id, this.label, this.icon);
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  List<_Tab> _tabs() => [
        _Tab('home', 'Ana Sayfa', Icons.home_outlined),
        if (!app.b('hide_live')) _Tab('live', 'Canlı TV', Icons.live_tv_outlined),
        if (!app.b('hide_movie')) _Tab('movie', 'Filmler', Icons.movie_creation_outlined),
        if (!app.b('hide_series'))
          _Tab('series', 'Diziler', Icons.play_circle_outline),
        _Tab('mylist', 'Listem', Icons.bookmarks_outlined),
        _Tab('settings', 'Ayarlar', Icons.settings_outlined),
      ];

  Widget _body(String id, List<_Tab> tabs) {
    switch (id) {
      case 'live':
        return const CategoriesView(key: ValueKey('live'), kind: Kind.live);
      case 'movie':
        return const CategoriesView(key: ValueKey('movie'), kind: Kind.movie);
      case 'series':
        return const CategoriesView(key: ValueKey('series'), kind: Kind.series);
      case 'mylist':
        return const MyListView(key: ValueKey('mylist'));
      case 'settings':
        return const SettingsView(key: ValueKey('settings'));
      default:
        return HomeView(
          key: const ValueKey('home'),
          go: (target) {
            final i = tabs.indexWhere((t) => t.id == target);
            if (i >= 0) setState(() => _tab = i);
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Bg(
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: ListenableBuilder(
              listenable: app,
              builder: (context, _) {
                final tabs = _tabs();
                if (_tab >= tabs.length) _tab = 0;
                final id = tabs[_tab].id;
                final body = _body(id, tabs);
                return Stack(
                  children: [
                    ExcludeFocus(
                      excluding: app.loading,
                      child: LayoutBuilder(builder: (context, box) {
                        // Telefon yatayken de TV düzeni (kenar menüsü + rehber).
                        final side =
                            isWide(box.maxWidth) || box.maxWidth > box.maxHeight;
                        final guide = id == 'live' && side;
                        final content = Column(
                          children: [
                            if (id != 'settings' && !guide) const AppHeader(),
                            Expanded(
                              child: guide
                                  ? const LiveGuideView(key: ValueKey('liveguide'))
                                  : body,
                            ),
                          ],
                        );
                        if (side) {
                          return Row(
                            children: [
                              SideMenu(
                                tabs: tabs,
                                index: _tab,
                                onTap: (i) => setState(() => _tab = i),
                              ),
                              Expanded(child: content),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            Expanded(child: content),
                            PillNav(
                              tabs: tabs,
                              index: _tab,
                              onTap: (i) => setState(() => _tab = i),
                            ),
                          ],
                        );
                      }),
                    ),
                    if (app.loading) const Positioned.fill(child: LoadingView()),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class PillNav extends StatelessWidget {
  final List<_Tab> tabs;
  final int index;
  final ValueChanged<int> onTap;
  const PillNav(
      {super.key, required this.tabs, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(34),
      ),
      child: Row(
        children: [
          for (int i = 0; i < tabs.length; i++)
            Expanded(
              flex: i == index ? 3 : 2,
              child: InkWell(
                borderRadius: BorderRadius.circular(28),
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: i == index
                        ? const Color(0xFF1B7BFF)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tabs[i].icon,
                          size: 26,
                          color: i == index ? Colors.white : Colors.white60),
                      const SizedBox(height: 2),
                      Text(tabs[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  i == index ? FontWeight.bold : FontWeight.w500,
                              color: i == index ? Colors.white : Colors.white60)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  final double size;
  const _Clock({this.size = 16});
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _t;
  DateTime _now = DateTime.now();
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}',
      style: TextStyle(
          fontSize: widget.size,
          fontWeight: FontWeight.w600,
          color: const Color(0xFFE6E6EA)),
    );
  }
}

String _accTypeName(Account a) =>
    a.type == 'xtream' ? 'Xtream' : (a.type == 'stalker' ? 'Stalker' : 'M3U');

// Liste menüsü: her listenin sağında son kullanma tarihi görünür.
void showAccountsMenu(BuildContext context) {
  app.refreshExpiries();
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF111114),
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (_, __) => ListView(
          shrinkWrap: true,
          children: [
            for (final a in app.accounts)
              ListTile(
                leading: Icon(
                  a.id == app.activeId
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: a.id == app.activeId ? kAccent : null,
                ),
                title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_accTypeName(a)),
                trailing: app.expiryOf(a).isEmpty
                    ? null
                    : Text(app.expiryOf(a),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(a);
                },
              ),
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: const Text('QR ile liste yükle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const QrUploadPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Oynatma listesi ekle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountEditPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('Oynatma listesini yönet'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountsPage()));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// Kullanıcı menüsü: diğer kullanıcılara geç ya da yeni kullanıcı oluştur.
void showProfileMenu(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF111114),
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (_, __) => ListView(
          shrinkWrap: true,
          children: [
            for (final p in app.profiles)
              ListTile(
                leading: avatarView(p.avatar, 40, name: p.name),
                title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: p.id == app.profileId
                    ? const Icon(Icons.check_circle, color: kAccent)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (p.id != app.profileId) app.selectProfile(p);
                },
              ),
            ListTile(
              leading: const Icon(Icons.person_add),
              title: const Text('Kullanıcı oluştur'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ProfileEditPage()));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

// Ekran genişliğine göre ölçek (telefon ≈ 1, TV daha büyük).
double homeScale(double w) => (w / 720).clamp(0.9, 1.7).toDouble();

// ------------------------------------------------------------- ÜST BAŞLIK

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});
  @override
  Widget build(BuildContext context) {
    // const olarak oluşturulduğu için kendi başına dinler: isim/avatar güncel kalır.
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final u = homeScale(MediaQuery.of(context).size.width);
    return Padding(
      padding: EdgeInsets.fromLTRB(10 * u, 8 * u, 18 * u, 10 * u),
      child: Row(
        children: [
          ClipOval(
            child: SizedBox(
                width: 46 * u, height: 46 * u, child: appLogo(46 * u)),
          ),
          SizedBox(width: 12 * u),
          Flexible(
            child: Text('Akıncılar IPTV',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 24 * u,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFEDEDF0))),
          ),
          SizedBox(width: 12 * u),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12 * u, vertical: 5 * u),
            decoration: BoxDecoration(
              color: const Color(0xFFD4A82E),
              borderRadius: BorderRadius.circular(9 * u),
            ),
            child: Text('PRO',
                style: TextStyle(
                    color: const Color(0xDD2A220B),
                    fontWeight: FontWeight.w800,
                    fontSize: 14 * u,
                    letterSpacing: 2)),
          ),
          const Spacer(),
          if (!app.b('hide_clock'))
            Padding(
              padding: EdgeInsets.only(right: 14 * u),
              child: _Clock(size: 20 * u),
            ),
          FocusCard(
            onTap: () => showAccountsMenu(context),
            radius: 24 * u,
            padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 9 * u),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 11 * u, color: const Color(0xFF2B8CFF)),
                SizedBox(width: 8 * u),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 90 * u),
                  child: Text(app.active?.name ?? 'Liste',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18 * u)),
                ),
                Icon(Icons.keyboard_arrow_down, size: 20 * u),
              ],
            ),
          ),
          SizedBox(width: 10 * u),
          FocusCard(
            onTap: () => showProfileMenu(context),
            radius: 18 * u,
            padding: EdgeInsets.all(4 * u),
            child: avatarView(app.profile?.avatar ?? -1, 38 * u,
                name: app.profile?.name ?? ''),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ SOL KENAR MENÜSÜ

class SideMenu extends StatelessWidget {
  final List<_Tab> tabs;
  final int index;
  final ValueChanged<int> onTap;
  const SideMenu(
      {super.key, required this.tabs, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final u = homeScale(MediaQuery.of(context).size.width);
    return SizedBox(
      width: 92 * u,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(6 * u, 12 * u, 6 * u, 12 * u),
        child: Column(
          children: [
            for (int i = 0; i < tabs.length; i++)
              _SideItem(
                tab: tabs[i],
                selected: i == index,
                u: u,
                onTap: () => onTap(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _SideItem extends StatefulWidget {
  final _Tab tab;
  final bool selected;
  final double u;
  final VoidCallback onTap;
  const _SideItem(
      {required this.tab,
      required this.selected,
      required this.u,
      required this.onTap});
  @override
  State<_SideItem> createState() => _SideItemState();
}

class _SideItemState extends State<_SideItem> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    return Padding(
      padding: EdgeInsets.only(bottom: 8 * u),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16 * u),
          border: Border.all(
              color: _f ? Colors.white : Colors.transparent, width: 2),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16 * u),
            onFocusChange: (v) => setState(() => _f = v),
            onTap: widget.onTap,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 10 * u, horizontal: 2 * u),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.tab.icon,
                      size: 30 * u, color: const Color(0xFFE6E6EA)),
                  if (widget.selected) ...[
                    SizedBox(height: 4 * u),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.tab.label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 14 * u,
                              fontWeight: FontWeight.w600,
                              color: Colors.white)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ANA SAYFA

// Film/dizi kartlarının arka planı: listedeki ilk afişler (önbellekli).
final Map<String, List<Object>> _posterCache = {};

List<String> homePosters(Kind k, {int max = 6}) {
  final len = app.channels.length;
  final key = '${k.name}$max';
  final c = _posterCache[key];
  if (c != null && c[0] == len) return c[1] as List<String>;
  final out = <String>[];
  for (final ch in app.channels) {
    if (ch.kind != k) continue;
    final l = ch.logo;
    if (l == null || !l.startsWith('http') || out.contains(l)) continue;
    out.add(l);
    if (out.length >= max) break;
  }
  _posterCache[key] = [len, out];
  return out;
}

class _HomeTile extends StatefulWidget {
  final double u;
  final bool big;
  final bool autofocus;
  final IconData icon;
  final Color iconColor;
  final String label;
  final Widget background;
  final int dim; // 0-255, arka plan karartma
  final VoidCallback onTap;
  const _HomeTile({
    required this.u,
    required this.big,
    required this.autofocus,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.background,
    required this.dim,
    required this.onTap,
  });
  @override
  State<_HomeTile> createState() => _HomeTileState();
}

class _HomeTileState extends State<_HomeTile> {
  bool _f = false;

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final big = widget.big;
    final iconBox = Container(
      width: (big ? 76 : 68) * u,
      height: (big ? 76 : 68) * u,
      decoration: BoxDecoration(
        color: const Color(0xE60E1520),
        borderRadius: BorderRadius.circular(22 * u),
        border: Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Icon(widget.icon,
          color: widget.iconColor, size: (big ? 40 : 36) * u),
    );
    final label = Text(widget.label,
        maxLines: 1,
        style: TextStyle(
            fontSize: (big ? 38 : 26) * u,
            fontWeight: big ? FontWeight.w700 : FontWeight.w800,
            color: big ? const Color(0xFFDCDCE0) : Colors.white));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26 * u),
        border: Border.all(
          color: _f ? Colors.white : const Color(0x559AA7B5),
          width: _f ? 3 : 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23 * u),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.background,
                  Container(color: Color.fromARGB(widget.dim, 0, 0, 0)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00000000), Color(0xAA000000)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (big) ...[
              Center(child: iconBox),
              Align(alignment: const Alignment(0, 0.56), child: label),
            ] else
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      iconBox,
                      SizedBox(height: 12 * u),
                      label,
                    ],
                  ),
                ),
              ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  autofocus: widget.autofocus,
                  onFocusChange: (v) => setState(() => _f = v),
                  onTap: widget.onTap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeView extends StatefulWidget {
  final void Function(String id) go;
  const HomeView({super.key, required this.go});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  // Kart görselleri, liste yüklemesi bitip ekran sakinleşene kadar (~0,7 sn)
  // çizilmez/indirilmez: açılıştaki kasmayı önler. Bir kez açılınca açık kalır.
  static bool _ever = false; // başka sekmeden dönünce yeniden bekletme
  bool _artOn = _ever;
  Timer? _artTimer;
  final Map<String, Widget> _art = {};

  @override
  void dispose() {
    _artTimer?.cancel();
    super.dispose();
  }

  // Aynı widget örneği yeniden kullanılır: liste her bildirimde ağaç yeniden
  // kurulsa bile görsel katmanlar baştan oluşturulmaz.
  Widget _artFor(String id) {
    if (!_artOn) return const ColoredBox(color: Color(0xFF0B1220));
    final Kind k = id == 'live'
        ? Kind.live
        : (id == 'movie' ? Kind.movie : Kind.series);
    final urls = homePosters(k, max: id == 'live' ? 12 : 6);
    final key = '$id|${urls.length}|${urls.isEmpty ? '' : urls.first}';
    final cached = _art[key];
    if (cached != null) return cached;
    final Widget w = id == 'live'
        ? LiveArt(urls: urls)
        : PosterArt(movie: id == 'movie', urls: urls);
    _art.removeWhere((kk, _) => kk.startsWith('$id|'));
    _art[key] = w;
    return w;
  }

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Widget _tile(String id, double u, {bool big = false, bool af = false}) {
    final Kind k = id == 'live'
        ? Kind.live
        : (id == 'movie' ? Kind.movie : Kind.series);
    return _HomeTile(
      u: u,
      big: big,
      autofocus: af,
      icon: id == 'live'
          ? Icons.live_tv_outlined
          : (id == 'movie'
              ? Icons.movie_creation_outlined
              : Icons.layers_outlined),
      iconColor:
          id == 'live' ? const Color(0xFF3D8BFF) : const Color(0xFF9FB6BC),
      label: kindName(k),
      background: _artFor(id),
      dim: id == 'live' ? 0x40 : 0x77,
      onTap: () => widget.go(id),
    );
  }

  Widget _tiles(double u) {
    final vis = <String>[
      if (!app.b('hide_live')) 'live',
      if (!app.b('hide_movie')) 'movie',
      if (!app.b('hide_series')) 'series',
    ];
    if (vis.isEmpty) return const SizedBox.shrink();
    final gap = 18 * u;
    if (vis.length == 3) {
      return Row(
        children: [
          Expanded(flex: 52, child: _tile('live', u, big: true, af: true)),
          SizedBox(width: gap),
          Expanded(
            flex: 48,
            child: Column(
              children: [
                Expanded(child: _tile('movie', u)),
                SizedBox(height: gap),
                Expanded(child: _tile('series', u)),
              ],
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        for (int i = 0; i < vis.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < vis.length - 1 ? gap : 0),
              child: _tile(vis[i], u, big: true, af: i == 0),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!app.ready) return const Center(child: CircularProgressIndicator());
    if (!_artOn && _artTimer == null && !app.loading && !app.softLoading) {
      _artTimer = Timer(const Duration(milliseconds: 700), () {
        _ever = true;
        if (mounted) setState(() => _artOn = true);
      });
    } else if (!_artOn && (app.loading || app.softLoading)) {
      _artTimer?.cancel();
      _artTimer = null;
    }
    if (app.accounts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.live_tv, size: 72, color: kAccent),
            const SizedBox(height: 16),
            const Text('Henüz hesap yok', style: TextStyle(fontSize: 20)),
            const SizedBox(height: 16),
            FilledButton.icon(
              autofocus: true,
              onPressed: () => _push(context, const AccountEditPage()),
              icon: const Icon(Icons.add),
              label: const Text('Oynatma listesi ekle'),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final u = homeScale(box.maxWidth);
      return Padding(
        padding: EdgeInsets.fromLTRB(8 * u, 4 * u, 18 * u, 16 * u),
        child: Column(
          children: [
            Expanded(child: _tiles(u)),
            if (app.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Hata: ${app.error}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
      );
    });
  }
}
