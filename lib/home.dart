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
        if (!app.b('hide_movie')) _Tab('movie', 'Filmler', Icons.movie_outlined),
        if (!app.b('hide_series'))
          _Tab('series', 'Diziler', Icons.play_circle_outline),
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
                              NavigationRail(
                                backgroundColor: Colors.transparent,
                                selectedIndex: _tab,
                                onDestinationSelected: (i) =>
                                    setState(() => _tab = i),
                                labelType: NavigationRailLabelType.selected,
                                indicatorColor: const Color(0xFF1B7BFF),
                                selectedIconTheme:
                                    const IconThemeData(color: Colors.white),
                                unselectedIconTheme:
                                    const IconThemeData(color: Colors.white60),
                                destinations: [
                                  for (final t in tabs)
                                    NavigationRailDestination(
                                        icon: Icon(t.icon),
                                        label: Text(t.label)),
                                ],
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
  const _Clock();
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
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
      child: Row(
        children: [
          appLogo(50),
          const SizedBox(width: 12),
          const Flexible(
            child: Text('Akıncılar IPTV',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          const ProBadge(),
          const Spacer(),
          if (!app.b('hide_clock'))
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: _Clock(),
            ),
          FocusCard(
            onTap: () => showAccountsMenu(context),
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.circle, size: 10, color: Colors.lightBlueAccent),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 90),
                  child: Text(app.active?.name ?? 'Liste',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.keyboard_arrow_down, size: 18),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FocusCard(
            onTap: () => showProfileMenu(context),
            radius: 20,
            padding: const EdgeInsets.all(5),
            child: avatarView(app.profile?.avatar ?? -1, 30,
                name: app.profile?.name ?? ''),
          ),
        ],
      ),
    );
  }
}

class HomeView extends StatelessWidget {
  final void Function(String id) go;
  const HomeView({super.key, required this.go});

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  // İçerik, kutuya sığmazsa küçülür (TV'de taşmayı önler).
  Widget _tileContent(IconData icon, String title, String sub,
      {bool big = false}) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: big ? 84 : 58,
                height: big ? 84 : 58,
                decoration: BoxDecoration(
                  color: const Color(0x33FFFFFF),
                  borderRadius: BorderRadius.circular(big ? 26 : 18),
                ),
                child: Icon(icon, color: Colors.white, size: big ? 44 : 30),
              ),
              SizedBox(height: big ? 16 : 10),
              Text(title,
                  style: TextStyle(
                      fontSize: big ? 28 : 21,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
              const SizedBox(height: 2),
              Text(sub,
                  style: const TextStyle(
                      fontSize: 15, color: Color(0xCCFFFFFF))),
            ],
          ),
        ),
      ),
    );
  }

  FocusTile _tile(String id, {bool big = false, bool af = false}) {
    IconData icon;
    Gradient g;
    Kind k;
    if (id == 'live') {
      icon = Icons.live_tv_outlined;
      g = gLive;
      k = Kind.live;
    } else if (id == 'movie') {
      icon = Icons.movie_outlined;
      g = gMovie;
      k = Kind.movie;
    } else {
      icon = Icons.layers_outlined;
      g = gSeries;
      k = Kind.series;
    }
    final busy = app.loading || app.softLoading;
    final n = busy ? '…' : '${kfmt(app.count(k))} öğe';
    return FocusTile(
      gradient: g,
      autofocus: af,
      onTap: () => go(id),
      child: _tileContent(icon, kindName(k), n, big: big),
    );
  }

  Widget _tiles(double h) {
    final vis = <String>[
      if (!app.b('hide_live')) 'live',
      if (!app.b('hide_movie')) 'movie',
      if (!app.b('hide_series')) 'series',
    ];
    if (vis.isEmpty) return const SizedBox.shrink();
    if (vis.length == 3) {
      return SizedBox(
        height: h,
        child: Row(
          children: [
            Expanded(child: _tile('live', big: true, af: true)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: _tile('movie')),
                  const SizedBox(height: 12),
                  Expanded(child: _tile('series')),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: h * 0.6,
      child: Row(
        children: [
          for (int i = 0; i < vis.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < vis.length - 1 ? 12 : 0),
                child: _tile(vis[i], big: true, af: i == 0),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mini(IconData icon, Color color, Color bg, String label,
      VoidCallback onTap) {
    return Expanded(
      child: FocusCard(
        onTap: onTap,
        radius: 22,
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(height: 10),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!app.ready) return const Center(child: CircularProgressIndicator());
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
      final wide = isWide(box.maxWidth);
      final h = wide ? 270.0 : 340.0;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            children: [
              _tiles(h),
              const SizedBox(height: 14),
              FocusTile(
                gradient: gBanner,
                radius: 24,
                onTap: () => showAiSheet(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  child: Row(
                    children: [
                      Icon(Icons.search, color: Colors.white, size: 30),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Yapay Zeka Arama',
                                style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                            SizedBox(height: 2),
                            Text('Yayın, Film & Dizi ara',
                                style: TextStyle(
                                    fontSize: 16, color: Color(0xCCFFFFFF))),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.white),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _mini(Icons.history, const Color(0xFF3D8BFF),
                      const Color(0x333D8BFF), 'Son İzlenenler',
                      () => _push(context,
                          const ChannelsPage(title: 'Son izlenenler', special: 'recent'))),
                  const SizedBox(width: 10),
                  _mini(Icons.sync, const Color(0xFF2ECC71),
                      const Color(0x332ECC71), 'Listeyi Yenile',
                      () => app.load()),
                  const SizedBox(width: 10),
                  _mini(Icons.favorite_border, const Color(0xFFFF4D6D),
                      const Color(0x33FF4D6D), 'Favoriler',
                      () => _push(context,
                          const ChannelsPage(title: 'Favoriler', special: 'fav'))),
                ],
              ),
              if (app.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text('Hata: ${app.error}',
                      style: const TextStyle(color: Colors.redAccent)),
                ),
            ],
          ),
        ),
      );
    });
  }
}
