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
        _Tab('home', 'Ana Sayfa', Icons.home_rounded),
        if (!app.b('hide_live')) _Tab('live', 'Canlı TV', Icons.live_tv_rounded),
        if (!app.b('hide_movie')) _Tab('movie', 'Filmler', Icons.movie_rounded),
        if (!app.b('hide_series'))
          _Tab('series', 'Diziler', Icons.video_library_rounded),
        _Tab('settings', 'Ayarlar', Icons.settings),
      ];

  Widget _body(String id, List<_Tab> tabs) {
    switch (id) {
      case 'live':
        return ChannelsView(
            key: const ValueKey('live'), title: 'Canlı TV', kind: Kind.live);
      case 'movie':
        return ChannelsView(
            key: const ValueKey('movie'), title: 'Filmler', kind: Kind.movie);
      case 'series':
        return ChannelsView(
            key: const ValueKey('series'), title: 'Diziler', kind: Kind.series);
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
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: ListenableBuilder(
              listenable: app,
              builder: (context, _) {
                final tabs = _tabs();
                if (_tab >= tabs.length) _tab = 0;
                final body = _body(tabs[_tab].id, tabs);
                return LayoutBuilder(builder: (context, box) {
                  if (isWide(box.maxWidth)) {
                    return Row(
                      children: [
                        NavigationRail(
                          backgroundColor: Colors.transparent,
                          selectedIndex: _tab,
                          onDestinationSelected: (i) =>
                              setState(() => _tab = i),
                          labelType: NavigationRailLabelType.selected,
                          indicatorColor: kAccent,
                          selectedIconTheme:
                              const IconThemeData(color: Colors.white),
                          unselectedIconTheme:
                              const IconThemeData(color: Colors.white60),
                          destinations: [
                            for (final t in tabs)
                              NavigationRailDestination(
                                icon: Icon(t.icon),
                                label: Text(t.label),
                              ),
                          ],
                        ),
                        Expanded(child: body),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Expanded(child: body),
                      NavigationBar(
                        backgroundColor: const Color(0xFF14122B),
                        indicatorColor: kAccent,
                        selectedIndex: _tab,
                        onDestinationSelected: (i) => setState(() => _tab = i),
                        destinations: [
                          for (final t in tabs)
                            NavigationDestination(
                                icon: Icon(t.icon), label: t.label),
                        ],
                      ),
                    ],
                  );
                });
              },
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------- ANA SAYFA

class HomeView extends StatefulWidget {
  final void Function(String id) go;
  const HomeView({super.key, required this.go});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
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

  String get _time =>
      '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';

  void _push(Widget p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));

  Widget _header() {
    final name = app.active?.name ?? 'Hesap';
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: gSeries,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.play_arrow_rounded,
              color: Colors.white, size: 30),
        ),
        const SizedBox(width: 10),
        const Flexible(
          child: Text('IPTV Player',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ),
        const Spacer(),
        if (!app.b('hide_clock'))
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(_time,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        FocusCard(
          onTap: () => showAccountSheet(context),
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.circle, size: 10, color: Colors.lightBlueAccent),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(name,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const Icon(Icons.keyboard_arrow_down, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tileContent(IconData icon, String title, String sub,
      {bool big = false}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: big ? 72 : 52,
            height: big ? 72 : 52,
            decoration: BoxDecoration(
              color: const Color(0x33FFFFFF),
              borderRadius: BorderRadius.circular(big ? 22 : 16),
            ),
            child: Icon(icon, color: Colors.white, size: big ? 38 : 28),
          ),
          SizedBox(height: big ? 14 : 8),
          Text(title,
              style: TextStyle(
                  fontSize: big ? 24 : 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          Text(sub,
              style: const TextStyle(fontSize: 13, color: Color(0xCCFFFFFF))),
        ],
      ),
    );
  }

  FocusTile _tile(String id, {bool big = false, bool af = false}) {
    IconData icon;
    String title;
    Gradient g;
    Kind k;
    if (id == 'live') {
      icon = Icons.live_tv_rounded;
      title = 'Canlı TV';
      g = gLive;
      k = Kind.live;
    } else if (id == 'movie') {
      icon = Icons.movie_rounded;
      title = 'Filmler';
      g = gMovie;
      k = Kind.movie;
    } else {
      icon = Icons.video_library_rounded;
      title = 'Diziler';
      g = gSeries;
      k = Kind.series;
    }
    final n = app.loading ? '…' : '${app.count(k)} öğe';
    return FocusTile(
      gradient: g,
      autofocus: af,
      onTap: () => widget.go(id),
      child: _tileContent(icon, title, n, big: big),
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
        radius: 18,
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _info(String k, String v, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Text('$k: ',
              style: const TextStyle(color: Colors.white60, fontSize: 15)),
          Flexible(
            child: Text(v,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _empty() {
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
            onPressed: () => _push(const AccountEditPage()),
            icon: const Icon(Icons.add),
            label: const Text('Hesap ekle'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!app.ready) return const Center(child: CircularProgressIndicator());
    if (app.accounts.isEmpty) return _empty();
    return LayoutBuilder(builder: (context, box) {
      final wide = isWide(box.maxWidth);
      final h = wide ? 230.0 : 310.0;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _header(),
              const SizedBox(height: 14),
              FocusCard(
                onTap: () => _push(const SearchPage()),
                radius: 28,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: const Row(
                  children: [
                    Icon(Icons.search, color: Colors.white60),
                    SizedBox(width: 10),
                    Text('Ara…', style: TextStyle(color: Colors.white60)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _tiles(h),
              const SizedBox(height: 14),
              FocusTile(
                gradient: gBanner,
                radius: 20,
                onTap: () => _push(
                    const ChannelsPage(title: 'Son izlenenler', special: 'recent')),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Row(
                    children: [
                      Icon(Icons.history, color: Colors.white, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Son izlenenler',
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white)),
                            Text('Kaldığın yerden devam et',
                                style: TextStyle(
                                    fontSize: 13, color: Color(0xCCFFFFFF))),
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
                  _mini(Icons.refresh_rounded, const Color(0xFF2ECC71),
                      const Color(0x332ECC71), 'Yenile', () => app.load()),
                  const SizedBox(width: 12),
                  _mini(
                      Icons.favorite_rounded,
                      const Color(0xFFFF5F6D),
                      const Color(0x33FF5F6D),
                      'Favoriler',
                      () => _push(const ChannelsPage(
                          title: 'Favoriler', special: 'fav'))),
                ],
              ),
              const SizedBox(height: 14),
              if (app.loading) const LinearProgressIndicator(),
              if (app.expiry != null) _info('Bitiş', app.expiry!),
              _info('Liste', app.active?.name ?? '-'),
              if (app.error != null)
                _info('Hata', app.error!, color: Colors.redAccent),
            ],
          ),
        ),
      );
    });
  }
}
