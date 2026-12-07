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

  // Cam temada: ana sayfa ve ayarlar açık cam; koyu ekranlar (canlı rehber, film, dizi,
  // listem) beyaz yazıları okunur kalsın diye koyu cam adada gösterilir.
  Widget _wrap(String id, Widget w) {
    if (!isGlass) return w;
    return (id == 'home' || id == 'settings')
        ? GlassScope(child: w)
        : GlassIsland(child: w);
  }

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
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => PopScope(
      canPop: _tab == 0 && !app.loading,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Yükleme ekranı açıkken Geri = iptal.
        if (app.loading) {
          app.cancelLoad();
          return;
        }
        setState(() => _tab = 0);
      },
      child: Bg(
        glass: true,
        scope: false, // açık kapsam parça parça verilir (başlık, menü, ana sayfa, ayarlar)
        child: Scaffold(
          backgroundColor: (isNeon || isGlass) ? Colors.transparent : Colors.black,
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
                              child: _wrap(
                                  id,
                                  guide
                                      ? const LiveGuideView(key: ValueKey('liveguide'))
                                      : body),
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
                        ? kAccent
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(tabs[i].icon,
                          size: 26,
                          color: i == index ? kOnAccent : Colors.white60),
                      const SizedBox(height: 2),
                      Text(tabs[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  i == index ? FontWeight.bold : FontWeight.w500,
                              color: i == index ? kOnAccent : Colors.white60)),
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
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      if (mounted && n.minute != _now.minute) setState(() => _now = n);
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
          color: const Color(0xFFE6E6EA),
          shadows: glassOn(context)
              ? null
              : const [Shadow(blurRadius: 4, color: Colors.black87)]),
    );
  }
}

String _accTypeName(Account a) =>
    a.type == 'xtream' ? 'Xtream' : (a.type == 'stalker' ? 'Stalker' : 'M3U');

// Görünmez yardımcı: menü/sayfa açıkken bağlantı sayılarını 10 sn'de bir yeniler.
class _ConnPoller extends StatefulWidget {
  const _ConnPoller();
  @override
  State<_ConnPoller> createState() => _ConnPollerState();
}

class _ConnPollerState extends State<_ConnPoller> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    app.pollConnections(all: true);
    _t = Timer.periodic(
        const Duration(seconds: 10), (_) => app.pollConnections(all: true));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

// Liste menüsü: her listenin sağında bağlantı sayısı ve son kullanma tarihi görünür.
void showAccountsMenu(BuildContext context) {
  app.refreshExpiries();
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.black,
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (_, __) => ListView(
          shrinkWrap: true,
          children: [
            const _ConnPoller(),
            for (final a in app.accounts)
              ListTile(
              focusColor: const Color(0x66FFC107),
                leading: Icon(
                  a.id == app.activeId
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: a.id == app.activeId ? kAccent : null,
                ),
                title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_accTypeName(a)),
                trailing: (app.expiryOf(a).isEmpty && app.connOf(a).isEmpty)
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (app.connOf(a).isNotEmpty) ...[
                            const Icon(Icons.people_alt_outlined,
                                size: 18, color: Colors.white60),
                            const SizedBox(width: 5),
                            Text('Bağlantı: ${app.connOf(a)}',
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.white60)),
                          ],
                          if (app.connOf(a).isNotEmpty &&
                              app.expiryOf(a).isNotEmpty)
                            const SizedBox(width: 14),
                          if (app.expiryOf(a).isNotEmpty) ...[
                            const Icon(Icons.event_available,
                                size: 18, color: Color(0xFFFFC107)),
                            const SizedBox(width: 5),
                            Text(app.expiryOf(a),
                                style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ],
                      ),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(a);
                },
              ),
            ListTile(
              focusColor: const Color(0x66FFC107),
              leading: const Icon(Icons.qr_code_2),
              title: const Text('QR ile liste yükle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const QrUploadPage()));
              },
            ),
            ListTile(
              focusColor: const Color(0x66FFC107),
              leading: const Icon(Icons.add),
              title: const Text('Oynatma listesi ekle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountEditPage()));
              },
            ),
            ListTile(
              focusColor: const Color(0x66FFC107),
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
    backgroundColor: kSheet,
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (_, __) => ListView(
          shrinkWrap: true,
          children: [
            for (final p in app.profiles)
              // Kalem, ListTile'ın trailing'inde olunca satırın İÇİNDE kaldığı için
              // kumandanın yön tuşları ona ulaşamıyordu. Satırı yan yana iki ayrı
              // odak noktasına böldük: [profil seç] ve [kalem]. Sağ tuş kaleme geçer.
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      focusColor: const Color(0x66FFC107),
                      leading: avatarView(p.avatar, 40, name: p.name),
                      title: Text(p.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (p.id != app.profileId) app.selectProfile(p);
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Profili düzenle',
                    icon: const Icon(Icons.edit, color: Colors.white70),
                    focusColor: const Color(0x66FFC107),
                    highlightColor: const Color(0x66FFC107),
                    padding: const EdgeInsets.all(12),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ProfileEditPage(edit: p)));
                    },
                  ),
                  SizedBox(
                    width: 48,
                    child: p.id == app.profileId
                        ? Icon(Icons.check_circle, color: kAccent)
                        : null,
                  ),
                ],
              ),
            ListTile(
              focusColor: const Color(0x66FFC107),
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

const _hdrNavy = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF1A1D52), Color(0xFF0E1038)],
);
const _hdrEdge = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8B7BFF), Color(0xFF3B82F6)],
);

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});
  @override
  Widget build(BuildContext context) {
    // const olarak oluşturulduğu için kendi başına dinler: isim/avatar güncel kalır.
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => isNeon
          ? _buildNeon(context)
          : (isGlass ? _buildGlass(context) : _buildClassic(context)),
    );
  }

  Widget _buildGlass(BuildContext context) {
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    final bh = 40 * u;
    return GlassScope(
      child: Padding(
        padding: EdgeInsets.fromLTRB(10 * u, 6 * u, 14 * u, 6 * u),
        child: Row(
          children: [
            const Spacer(),
            if (!app.b('hide_clock'))
              Padding(
                padding: EdgeInsets.only(right: 12 * u),
                child: _Clock(size: 17 * u),
              ),
            SizedBox(
              height: bh,
              child: GlassChip(
                onTap: () => showAccountsMenu(context),
                radius: bh / 2,
                padding: EdgeInsets.symmetric(horizontal: 14 * u),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 10 * u, color: kGlassInk),
                      SizedBox(width: 7 * u),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 80 * u),
                        child: Text(app.active?.name ?? 'Liste',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 15 * u)),
                      ),
                      Icon(Icons.keyboard_arrow_down, size: 18 * u),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: 8 * u),
            SizedBox(
              width: bh,
              height: bh,
              child: GlassChip(
                onTap: () => showProfileMenu(context),
                radius: 14 * u,
                padding: EdgeInsets.all(3 * u),
                child: Center(
                  child: avatarView(app.profile?.avatar ?? -1, 28 * u,
                      name: app.profile?.name ?? ''),
                ),
              ),
            ),
            SizedBox(width: 8 * u),
            SizedBox(
              width: bh,
              height: bh,
              child: GlassChip(
                onTap: () => showAiSheet(context),
                radius: 14 * u,
                padding: EdgeInsets.all(3 * u),
                child: Center(
                  child: Icon(Icons.auto_awesome, size: 22 * u, color: kGlassInk),
                ),
              ),
            ),
            SizedBox(width: 8 * u),
            ListenableBuilder(
              listenable: lic,
              builder: (context, _) {
                final pro = lic.premium;
                // Premium: mavi cam, Deneme: sarı (3 gün ve altında kırmızı).
                final low = !pro && lic.trialDaysLeft <= 3;
                final Gradient fill = pro
                    ? kGlassBlue
                    : (low
                        ? const LinearGradient(
                            colors: [Color(0xFFFF6B6B), Color(0xFFE5484D)])
                        : const LinearGradient(
                            colors: [Color(0xFFFFD54F), Color(0xFFFFC107)]));
                final fg = (pro || low) ? Colors.white : const Color(0xFF1A1400);
                return SizedBox(
                  height: bh,
                  child: GlassChip(
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const PremiumScreen())),
                    radius: bh / 2,
                    fill: fill,
                    padding: EdgeInsets.symmetric(horizontal: 18 * u),
                    child: Center(
                      child: OnAccent(
                        child: Text(pro ? 'PREMIUM' : 'DENEME ${lic.trialDaysLeft} GÜN',
                            style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w800,
                                fontSize: 14 * u,
                                letterSpacing: pro ? 1.5 : 0.5)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNeon(BuildContext context) {
    // Telefona tam sığsın diye bir boy küçük ölçek
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    final bh = 40 * u; // liste hapı, Premium rozeti ve avatar aynı yükseklikte
    return Padding(
      padding: EdgeInsets.fromLTRB(10 * u, 6 * u, 14 * u, 6 * u),
      child: Row(
        children: [
          const Spacer(),
          if (!app.b('hide_clock'))
            Padding(
              padding: EdgeInsets.only(right: 12 * u),
              child: _Clock(size: 17 * u),
            ),
          SizedBox(
            height: bh,
            child: NeonButton(
              onTap: () => showAccountsMenu(context),
              radius: bh / 2,
              fill: _hdrNavy,
              border: const Color(0xFF6D5BFF),
              padding: EdgeInsets.symmetric(horizontal: 14 * u),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9 * u,
                      height: 9 * u,
                      decoration: const BoxDecoration(
                          color: Color(0xFFDCE3FF), shape: BoxShape.circle),
                    ),
                    SizedBox(width: 8 * u),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 80 * u),
                      child: Text(app.active?.name ?? 'Liste',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15 * u, fontWeight: FontWeight.w600)),
                    ),
                    SizedBox(width: 4 * u),
                    Icon(Icons.keyboard_arrow_down, size: 18 * u),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: 10 * u),
          SizedBox(
            width: bh,
            height: bh,
            child: NeonButton(
              onTap: () => showProfileMenu(context),
              radius: 14 * u,
              fill: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFF3D77), Color(0xFFC2185B)],
              ),
              border: const Color(0xFFFF8FB3),
              padding: EdgeInsets.all(3 * u),
              child: Center(
                child: avatarView(app.profile?.avatar ?? -1, 28 * u,
                    name: app.profile?.name ?? ''),
              ),
            ),
          ),
          SizedBox(width: 10 * u),
          SizedBox(
            width: bh,
            height: bh,
            child: NeonButton(
              onTap: () => showAiSheet(context),
              radius: 14 * u,
              fill: _hdrNavy,
              border: const Color(0xFFA78BFA),
              padding: EdgeInsets.all(3 * u),
              child: Center(
                child: Icon(Icons.auto_awesome,
                    size: 22 * u, color: Colors.white),
              ),
            ),
          ),
          SizedBox(width: 10 * u),
          ListenableBuilder(
            listenable: lic,
            builder: (context, _) {
              final pro = lic.premium;
              // Deneme: sarı (3 gün ve altında kırmızı), Premium: yeşil.
              final low = !pro && lic.trialDaysLeft <= 3;
              final List<Color> cols = pro
                  ? const [Color(0xFF34D399), Color(0xFF16A34A)]
                  : (low
                      ? const [Color(0xFFFF6B6B), Color(0xFFE5484D)]
                      : const [Color(0xFFFFE27A), Color(0xFFFFB300)]);
              final fg = pro || low ? Colors.white : const Color(0xFF2A1B00);
              return SizedBox(
                height: bh,
                child: NeonButton(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PremiumScreen())),
                  radius: bh * 0.42,
                  fill: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: cols,
                  ),
                  border: cols.first,
                  padding: EdgeInsets.symmetric(horizontal: 18 * u),
                  child: Center(
                    child: Text(pro ? 'PREMIUM' : 'DENEME ${lic.trialDaysLeft} GÜN',
                        style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w800,
                            fontSize: 15 * u,
                            letterSpacing: pro ? 1.5 : 0.4)),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildClassic(BuildContext context) {
    // Telefona tam sığsın diye bir boy küçük ölçek
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    final bh = 40 * u; // liste hapı, Premium rozeti ve avatar aynı yükseklikte
    return Padding(
      padding: EdgeInsets.fromLTRB(10 * u, 6 * u, 14 * u, 6 * u),
      child: Row(
        children: [
          const Spacer(),
          if (!app.b('hide_clock'))
            Padding(
              padding: EdgeInsets.only(right: 12 * u),
              child: _Clock(size: 17 * u),
            ),
          SizedBox(
            height: bh,
            child: FocusCard(
              onTap: () => showAccountsMenu(context),
              radius: bh / 2,
              padding: EdgeInsets.symmetric(horizontal: 12 * u),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle,
                        size: 10 * u, color: kAccent),
                    SizedBox(width: 7 * u),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 80 * u),
                      child: Text(app.active?.name ?? 'Liste',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15 * u)),
                    ),
                    Icon(Icons.keyboard_arrow_down, size: 18 * u),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: 8 * u),
          SizedBox(
            width: bh,
            height: bh,
            child: FocusCard(
              onTap: () => showProfileMenu(context),
              radius: 14 * u,
              padding: EdgeInsets.all(3 * u),
              child: Center(
                child: avatarView(app.profile?.avatar ?? -1, 28 * u,
                    name: app.profile?.name ?? ''),
              ),
            ),
          ),
          SizedBox(width: 8 * u),
          SizedBox(
            width: bh,
            height: bh,
            child: FocusCard(
              onTap: () => showAiSheet(context),
              radius: 14 * u,
              padding: EdgeInsets.all(3 * u),
              child: Center(
                child: Icon(Icons.auto_awesome,
                    size: 22 * u, color: kAccent),
              ),
            ),
          ),
          SizedBox(width: 8 * u),
          ListenableBuilder(
            listenable: lic,
            builder: (context, _) {
              final pro = lic.premium;
              // Deneme: sarı (3 gün ve altında kırmızı), Premium: yeşil.
              final low = !pro && lic.trialDaysLeft <= 3;
              final bg = pro
                  ? const Color(0xFF22A559)
                  : (low ? const Color(0xFFE5484D) : const Color(0xFFFFC107));
              final fg = pro
                  ? Colors.white
                  : (low ? Colors.white : const Color(0xFF1A1400));
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14 * u),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PremiumScreen())),
                  child: Container(
                    height: bh,
                    padding: EdgeInsets.symmetric(horizontal: 14 * u),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14 * u),
                    ),
                    child: Text(pro ? 'PREMIUM' : 'DENEME ${lic.trialDaysLeft} GÜN',
                        style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w800,
                            fontSize: 14 * u,
                            letterSpacing: pro ? 1.5 : 0.5)),
                  ),
                ),
              );
            },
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

  // Cam tema: tasarım görselindeki gibi yüksek, yarı saydam cam kapsül; tüm öğeler etiketli,
  // seçili olan mavi degrade kare.
  Widget _glass(BuildContext context, double u) {
    return GlassScope(
      child: Container(
        width: 96 * u,
        margin: EdgeInsets.fromLTRB(8 * u, 4 * u, 4 * u, 12 * u),
        padding: EdgeInsets.symmetric(horizontal: 6 * u, vertical: 8 * u),
        decoration: BoxDecoration(
          gradient: glassFill(a: 185, b: 110),
          borderRadius: BorderRadius.circular(34 * u),
          border: Border.all(color: Colors.white.withAlpha(215), width: 1.5),
          boxShadow: const [
            BoxShadow(
                color: Color(0x2A5B6BA8), blurRadius: 22, offset: Offset(0, 8)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: _SideItem(
                  tab: tabs[i],
                  selected: i == index,
                  u: u,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    if (isGlass) return _glass(context, u);
    return Container(
      width: 72 * u,
      decoration: isNeon
          ? const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0x40000014), Color(0x00000014)],
              ),
              border: Border(right: BorderSide(color: Color(0x1F6D7CFF))),
            )
          : null,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(4 * u, 8 * u, 4 * u, 8 * u),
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
  Widget _buildGlass(double u) {
    final sel = widget.selected;
    final label = Text(widget.tab.label,
        maxLines: 1,
        style: TextStyle(
            fontSize: 12 * u,
            fontWeight: sel ? FontWeight.w700 : FontWeight.w600,
            color: Colors.white)); // açık bölgede koyu mürekkebe eşlenir
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3 * u),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          gradient: sel ? kGlassBlue : null,
          borderRadius: BorderRadius.circular(22 * u),
          border: Border.all(
              color: _f ? (sel ? Colors.white : kGlassBlue2) : Colors.transparent,
              width: 2.4),
          boxShadow: sel
              ? const [
                  BoxShadow(
                      color: Color(0x662F6BFF),
                      blurRadius: 16,
                      offset: Offset(0, 5))
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22 * u),
            focusColor: Colors.transparent,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onFocusChange: (v) => setState(() => _f = v),
            onTap: widget.onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4 * u, vertical: 4 * u),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.tab.icon,
                          size: 26 * u,
                          color: sel ? Colors.white : kGlassInk.withAlpha(225)),
                      SizedBox(height: 4 * u),
                      sel ? OnAccent(child: label) : label,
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

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    if (isGlass) return _buildGlass(u);
    return Padding(
      padding: EdgeInsets.only(bottom: 4 * u),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16 * u),
          color: (isNeon && widget.selected) ? const Color(0x223B82F6) : null,
          border: Border.all(
              color: _f ? kAccent : Colors.transparent, width: 2),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16 * u),
            onFocusChange: (v) => setState(() => _f = v),
            onTap: widget.onTap,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 7 * u, horizontal: 2 * u),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.tab.icon,
                      size: 26 * u, color: const Color(0xFFE6E6EA)),
                  if (widget.selected) ...[
                    SizedBox(height: 4 * u),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.tab.label,
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 12 * u,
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
  Widget _artFor(String id) => StaticArt(id == 'live'
      ? 'assets/Gen/home_live.jpg'
      : (id == 'movie'
          ? 'assets/Gen/home_movies.jpg'
          : 'assets/Gen/home_series.jpg'));

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Widget _tile(String id, double u,
      {bool big = false, bool af = false, bool wide = false}) {
    final Kind k = id == 'live'
        ? Kind.live
        : (id == 'movie' ? Kind.movie : Kind.series);
    if (isGlass) {
      return GlassPicTile(
        id: id,
        autofocus: af,
        fit: big ? BoxFit.cover : BoxFit.cover,
        onTap: () => widget.go(id),
      );
    }
    if (!isNeon) {
      return _HomeTile(
        u: u,
        big: big,
        autofocus: af,
        icon: id == 'live'
            ? Icons.live_tv_outlined
            : (id == 'movie'
                ? Icons.movie_creation_outlined
                : Icons.layers_outlined),
        iconColor: kAccent,
        label: kindName(k),
        background: _artFor(id),
        dim: id == 'live' ? 0x70 : 0x66,
        onTap: () => widget.go(id),
      );
    }
    return NeonPicTile(
      id: id,
      wide: wide,
      autofocus: af,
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
    if (vis.length == 3 && isGlass) {
      // Cam düzen (tasarım görseliyle aynı): solda uzun Canlı TV, sağda Filmler ve Diziler.
      // Kart görselleri tasarımdan kesildiği için oranları korunur (en fazla %12 esner).
      return LayoutBuilder(builder: (context, c) {
        const gw = 1427.0, gh = 706.0;
        const live = [0.0, 0.0, 733.0, 705.0];
        const movie = [765.0, 1.0, 662.0, 331.0];
        const series = [765.0, 375.0, 662.0, 331.0];
        const cap = 1.12;
        var sx = c.maxWidth / gw, sy = c.maxHeight / gh;
        if (sx > sy) {
          sx = math.min(sx, sy * cap);
        } else {
          sy = math.min(sy, sx * cap);
        }
        Widget at(List<double> r, Widget child) => Positioned(
            left: r[0] * sx,
            top: r[1] * sy,
            width: r[2] * sx,
            height: r[3] * sy,
            child: child);
        return Center(
          child: SizedBox(
            width: gw * sx,
            height: gh * sy,
            child: Stack(
              children: [
                at(live, GlassPicTile(id: 'live', autofocus: true, onTap: () => widget.go('live'))),
                at(movie, GlassPicTile(id: 'movie', onTap: () => widget.go('movie'))),
                at(series, GlassPicTile(id: 'series', onTap: () => widget.go('series'))),
              ],
            ),
          ),
        );
      });
    }
    if (vis.length == 3 && isNeon) {
      // Neon düzen (tasarım görseliyle aynı, düz kartlar): solda tek sütun uzun Canlı TV,
      // sağda üstte Filmler, altta Diziler. Görseller bozulmasın diye oranları korunur
      // (en fazla %10 esner), grup ortalanır. Canlı TV ve Diziler altında yansıma vardır.
      return LayoutBuilder(builder: (context, c) {
        // Telefon algısı: ekran yüksekliği küçük (mantıksal 480'in altı) ve geniş oran.
        // TV'ler 540+ mantıksal yüksekliktedir; onlar bu yola girmez.
        final scr = MediaQuery.of(context).size;
        final wide = scr.height < 480 && scr.width / scr.height > 1.9;
        // [sol, üst, genişlik, yükseklik]
        // TV düzeni (DEĞİŞMEDİ):
        const live = [0.0, 0.0, 658.0, 1000.0];
        const movie = [680.0, 0.0, 917.0, 489.0];
        const series = [680.0, 511.0, 917.0, 489.0];
        const liveR = [0.0, 1000.0, 658.0, 60.0];
        const seriesR = [680.0, 1000.0, 917.0, 60.0];
        // Telefon (yatay, çok geniş ekran): pic_*_w görselleri (TV görsellerinin sol/sağ kenardan dengeli uzatılmış hali).
        const liveW = [0.0, 0.0, 765.0, 1000.0];
        const movieW = [787.0, 0.0, 1064.0, 489.0];
        const seriesW = [787.0, 511.0, 1064.0, 489.0];
        const liveRW = [0.0, 1000.0, 765.0, 60.0];
        const seriesRW = [787.0, 1000.0, 1064.0, 60.0];
        final gw = wide ? 1851.0 : 1597.0;
        const gh = 1060.0;
        final cap = wide ? 1.5 : 1.20;
        var sx = c.maxWidth / gw, sy = c.maxHeight / gh;
        if (sx > sy) sx = math.min(sx, sy * cap);
        if (sy > sx) sy = math.min(sy, sx * cap);
        Widget at(List<double> r, Widget child) => Positioned(
            left: r[0] * sx, top: r[1] * sy, width: r[2] * sx, height: r[3] * sy,
            child: child);
        return Center(
          child: SizedBox(
            width: gw * sx,
            height: gh * sy,
            child: Stack(
              children: [
                at(wide ? liveW : live,
                    _tile('live', u, big: true, wide: wide)),
                at(wide ? liveRW : liveR, NeonPicRefl('live', wide: wide)),
                at(wide ? movieW : movie, _tile('movie', u, wide: wide)),
                at(wide ? seriesW : series, _tile('series', u, wide: wide)),
                at(wide ? seriesRW : seriesR,
                    NeonPicRefl('series', wide: wide)),
              ],
            ),
          ),
        );
      });
    }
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
    if (app.accounts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.live_tv, size: 72, color: kAccent),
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
