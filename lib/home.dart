part of 'main.dart';

class _Tab {
  final String id;
  final String label;
  final IconData icon;
  _Tab(this.id, this.label, this.icon);
}

// Film/Dizi ekranı içerik moduna geçince (kategoriye basılınca) kenar menüsü ve
// üst bar gizlenir; Geri ile tekrar gelir (TiviMate düzeni).
final ValueNotifier<bool> browseFull = ValueNotifier<bool>(false);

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

  // Çocuk profilinde Ayarlar'a girmek ebeveyn PIN'i ister.
  Future<void> _goTab(int i, List<_Tab> tabs) async {
    if (i >= 0 &&
        i < tabs.length &&
        tabs[i].id == 'settings' &&
        app.isKids &&
        app.pin.isNotEmpty) {
      if (!await askPin(context, title: 'Ebeveyn PIN')) return;
    }
    if (mounted) setState(() => _tab = i);
  }

  Widget _body(String id, List<_Tab> tabs) {
    switch (id) {
      case 'live':
        return const CategoriesView(key: ValueKey('live'), kind: Kind.live);
      case 'movie':
        return const SplitBrowseGate(key: ValueKey('movie'), kind: Kind.movie);
      case 'series':
        return const SplitBrowseGate(key: ValueKey('series'), kind: Kind.series);
      case 'mylist':
        return const MyListView(key: ValueKey('mylist'));
      case 'settings':
        return const SettingsView(key: ValueKey('settings'));
      default:
        return HomeView(
          key: const ValueKey('home'),
          go: (target) {
            final i = tabs.indexWhere((t) => t.id == target);
            if (i >= 0) _goTab(i, tabs);
          },
        );
    }
  }

  bool _artBehindStatus(BuildContext context) {
    final tabs = _tabs();
    if (app.loading || _tab >= tabs.length) return false;
    final id = tabs[_tab].id;
    final size = MediaQuery.sizeOf(context);
    final side = isWide(size.width) || size.width > size.height;
    return side && (id == 'movie' || id == 'series');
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
        // Film/dizi ekranında açık aksiyon paneli varsa Geri önce onu kapatır.
        final sb = splitBack;
        if (sb != null && sb()) return;
        setState(() => _tab = 0);
      },
      child: Bg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          // İçerik modunda (film/dizi) görsel durum çubuğunun ve kenarların altına da uzanır.
          // Yükleme ekranı SafeArea'nın dışında: arka planı durum çubuğunun arkasına da uzanır.
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Neon ana ekran zemini (yalnız ana sayfada).
              if (_tab == 0 && isNeon)
                IgnorePointer(
                  child: RawImage(image: homeBg, fit: BoxFit.cover),
                )
              else
                const SizedBox.shrink(),
              ValueListenableBuilder<bool>(
            valueListenable: browseFull,
            builder: (context, edge, child) => SafeArea(
                // Film/Dizi (geniş ekran): görsel durum çubuğunun arkasına da uzanır;
                // saat ve pil simgeleri görselin üstünde kalır.
                top: !edge && !_artBehindStatus(context),
                left: !edge,
                right: !edge,
                bottom: !edge,
                child: child!),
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
                        // Film/Dizi (geniş ekran): üst bar yok, kategoriler en yukarıdan başlar.
                        final browse = side && (id == 'movie' || id == 'series');
                        final content = Column(
                          children: [
                            if (id != 'settings' && !guide && !browse)
                              const AppHeader(),
                            Expanded(
                              child: guide
                                  ? const LiveGuideView(key: ValueKey('liveguide'))
                                  : body,
                            ),
                          ],
                        );
                        if (side) {
                          return ValueListenableBuilder<bool>(
                            valueListenable: browseFull,
                            builder: (context, full, _) => Row(
                              children: [
                                // Kayarak gizlenir / geri gelir.
                                ClipRect(
                                  child: AnimatedAlign(
                                    alignment: Alignment.centerRight,
                                    widthFactor: browse && full ? 0.0 : 1.0,
                                    // Her karede tüm sayfayı yeniden dizdirmemek için anında.
                                    duration: browse
                                        ? Duration.zero
                                        : const Duration(milliseconds: 280),
                                    curve: Curves.easeOutCubic,
                                    child: ExcludeFocus(
                                      excluding: browse && full,
                                      // Menü durum çubuğunun altında kalsın.
                                      child: SafeArea(
                                        left: false,
                                        right: false,
                                        bottom: false,
                                        child: SideMenu(
                                          tabs: tabs,
                                          index: _tab,
                                          onTap: (i) => _goTab(i, tabs),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(child: content),
                              ],
                            ),
                          );
                        }
                        return Column(
                          children: [
                            Expanded(child: content),
                            PillNav(
                              tabs: tabs,
                              index: _tab,
                              onTap: (i) => _goTab(i, tabs),
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                );
              },
            ),
          ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: app,
                  builder: (context, _) => app.loading
                      ? const LoadingView()
                      : const SizedBox.shrink(),
                ),
              ),
            ],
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
          shadows: const [Shadow(blurRadius: 4, color: Colors.black87)]),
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
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (ctx) => BlackGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([app, app.connTick]),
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
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                      alignment: Alignment.centerLeft, child: AccBadge(a.type)),
                ),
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
    ),
  );
}

// Kullanıcı menüsü: diğer kullanıcılara geç ya da yeni kullanıcı oluştur.
void showProfileMenu(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (ctx) => BlackGlassSurface(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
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
                      onTap: () async {
                        Navigator.pop(ctx);
                        if (p.id == app.profileId) return;
                        if (p.locked && !await askProfilePin(context, p)) return;
                        app.selectProfile(p);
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
              leading: const Icon(Icons.switch_account),
              title: const Text('Profil değiştir'),
              onTap: () {
                // Menüyü ve üstteki sayfaları kapat, profiller ekranına dön.
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((r) => r.isFirst);
                app.logoutProfile();
              },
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
      builder: (context, _) =>
          isNeon ? _buildNeon(context) : _buildGlass(context),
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
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PremiumGem(size: 20 * u, color: fg),
                        SizedBox(width: 8 * u),
                        Text(pro ? lic.badgeText : 'DENEME ${lic.trialDaysLeft} GÜN',
                        style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w800,
                            fontSize: 15 * u,
                            letterSpacing: pro ? 1.5 : 0.4)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGlass(BuildContext context) {
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    final bh = 40 * u;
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
            child: GlassPill(
              onTap: () => showAccountsMenu(context),
              radius: bh / 2,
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
            child: GlassPill(
              onTap: () => showProfileMenu(context),
              radius: 14 * u,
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
            child: GlassPill(
              onTap: () => showAiSheet(context),
              radius: 14 * u,
              padding: EdgeInsets.all(3 * u),
              child: Center(
                child: Icon(Icons.auto_awesome, size: 22 * u, color: Colors.white),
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
              final bg = pro
                  ? const Color(0xFF22A559)
                  : (low ? const Color(0xFFE5484D) : const Color(0xFFFFC107));
              final fg = (pro || low) ? Colors.white : const Color(0xFF1A1400);
              return SizedBox(
                height: bh,
                child: GlassPill(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PremiumScreen())),
                  radius: bh * 0.42,
                  fill: bg,
                  border: bg,
                  padding: EdgeInsets.symmetric(horizontal: 18 * u),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PremiumGem(size: 20 * u, color: fg),
                        SizedBox(width: 8 * u),
                        Text(pro ? lic.badgeText : 'DENEME ${lic.trialDaysLeft} GÜN',
                        style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w800,
                            fontSize: 15 * u,
                            letterSpacing: pro ? 1.5 : 0.4)),
                      ],
                    ),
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

  @override
  Widget build(BuildContext context) {
    final u = (MediaQuery.of(context).size.width / 900).clamp(0.8, 1.6).toDouble();
    return Container(
      width: 72 * u,
      margin: isBlack ? EdgeInsets.fromLTRB(6 * u, 10 * u, 0, 10 * u) : null,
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
      // Center tüm yüksekliği kaplar: ayırıcı çizgi ekranın en üstünden en altına iner.
      child: Center(
        child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(4 * u, 8 * u, 4 * u, 8 * u),
        child: CustomPaint(
          painter: isBlack ? _RailPainter(u) : null,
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
        )),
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
      padding: EdgeInsets.only(bottom: 4 * u),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16 * u),
          color: widget.selected
              ? isBlack
                  ? const Color(0x26FFFFFF)
                  : (isNeon ? const Color(0x223B82F6) : const Color(0x26FFFFFF))
              : null,
          border: Border.all(
              color: _f
                  ? (isBlack ? Colors.white : kAccent)
                  : Colors.transparent,
              width: 2),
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
                  Icon(
                      isBlack && widget.selected &&
                              (widget.tab.icon == Icons.home_outlined ||
                                  widget.tab.icon == Icons.home)
                          ? Icons.home_rounded
                          : widget.tab.icon,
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

class HomeView extends StatefulWidget {
  final void Function(String id) go;
  const HomeView({super.key, required this.go});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  // Ayarlardan "sayfayı gizle" açıksa menüden kalkar; ana sayfadaki kart ise düzen bozulmasın
  // diye yerinde kalır, kilit simgesi taşır ve açılmaz.
  bool _locked(String id) => app.b('hide_$id');

  void _lockedMsg() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(tr('Bu sayfa gizli. Ayarlar > Arayüz bölümünden açabilirsin.'))));
  }

  // Kartın yalnızca çizilen (opak) yerlerini karartır; yuvarlak köşeler bozulmaz.
  Widget _dim(Widget w) => ColorFiltered(
      colorFilter: ColorFilter.mode(
          Colors.black.withOpacity(0.45), BlendMode.srcATop),
      child: w);

  // Kumandada Canlı TV'den sağa basınca her zaman Filmler'e geçilir.
  final FocusNode _movieBox =
      FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void dispose() {
    _movieBox.dispose();
    super.dispose();
  }

  Widget _tile(String id, double u,
      {bool big = false, bool af = false, bool wide = false}) {
    final w = _tileBody(id, u, big: big, af: af, wide: wide);
    if (id == 'movie') return Focus(focusNode: _movieBox, child: w);
    if (id != 'live') return w;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent ||
            e.logicalKey != LogicalKeyboardKey.arrowRight) {
          return KeyEventResult.ignored;
        }
        for (final n in _movieBox.descendants) {
          if (n.canRequestFocus && !n.skipTraversal) {
            n.requestFocus();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: w,
    );
  }

  Widget _tileBody(String id, double u,
      {bool big = false, bool af = false, bool wide = false}) {
    final Kind k = id == 'live'
        ? Kind.live
        : (id == 'movie' ? Kind.movie : Kind.series);
    final locked = _locked(id);
    final VoidCallback open = locked ? _lockedMsg : () => widget.go(id);
    final Widget tile = isBlack
        ? BlackHomeTile(
            id: id, count: app.count(k), autofocus: af, onTap: open)
        : !isNeon
        ? GlassHomeTile(
            id: id,
            u: u,
            count: app.count(k),
            autofocus: af,
            onTap: open,
          )
        : NeonPicTile(
            id: id,
            wide: wide,
            autofocus: af,
            onTap: open,
          );
    if (!locked) return tile;
    return Stack(
      fit: StackFit.expand,
      children: [
        _dim(tile),
        IgnorePointer(
          child: Center(
            child: Container(
              padding: EdgeInsets.all(18 * u),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withOpacity(0.55),
                border: Border.all(color: Colors.white54, width: 2),
              ),
              child: Icon(Icons.lock_rounded, size: 46 * u, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tiles(double u) {
    // Gizlenen sayfaların kartı da yerinde kalır (kilitli görünür): ana sayfa düzeni bozulmaz.
    const vis = <String>['live', 'movie', 'series'];
    final gap = 18 * u;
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
        // TV düzeni:
        const live = [0.0, 0.0, 765.0, 1000.0];
        const movie = [787.0, 0.0, 1064.0, 489.0];
        const series = [787.0, 511.0, 1064.0, 489.0];
        const liveR = [0.0, 1000.0, 765.0, 60.0];
        const seriesR = [787.0, 1000.0, 1064.0, 60.0];
        // Telefon (yatay, çok geniş ekran): pic_*_w görselleri (TV görsellerinin sol/sağ kenardan dengeli uzatılmış hali).
        const liveW = [0.0, 0.0, 765.0, 1000.0];
        const movieW = [787.0, 0.0, 1064.0, 489.0];
        const seriesW = [787.0, 511.0, 1064.0, 489.0];
        const liveRW = [0.0, 1000.0, 765.0, 60.0];
        const seriesRW = [787.0, 1000.0, 1064.0, 60.0];
        const gw = 1851.0;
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
                    _tile('live', u, big: true, af: true, wide: wide)),
                at(wide ? liveRW : liveR,
                    _locked('live')
                        ? _dim(NeonPicRefl('live', wide: wide))
                        : NeonPicRefl('live', wide: wide)),
                at(wide ? movieW : movie, _tile('movie', u, wide: wide)),
                at(wide ? seriesW : series, _tile('series', u, wide: wide)),
                at(wide ? seriesRW : seriesR,
                    _locked('series')
                        ? _dim(NeonPicRefl('series', wide: wide))
                        : NeonPicRefl('series', wide: wide)),
              ],
            ),
          ),
        );
      });
    }
    if (vis.length == 3) {
      return Row(
        children: [
          Expanded(flex: 40, child: _tile('live', u, big: true, af: true)),
          SizedBox(width: gap),
          Expanded(
            flex: 60,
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
        child: FittedBox(
          fit: BoxFit.scaleDown, // kısa ekranlarda taşmasın
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassTvIcon(
                    size: MediaQuery.of(context).size.height < 480
                        ? 140
                        : 190),
                const SizedBox(height: 8),
                const Text('Henüz hesap yok',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const SizedBox(
                  width: 420,
                  child: Text(
                      'Bu uygulama yalnızca bir medya oynatıcıdır; hiçbir kanal, film, dizi veya yayın içeriği barındırmaz ve sağlamaz. Eklenen listelerin sorumluluğu kullanıcıya aittir.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 10, height: 1.35, color: Colors.white54)),
                ),
                const SizedBox(height: 14),
                GlowPillButton(
                  autofocus: true,
                  onTap: () => _push(context, const AccountEditPage()),
                  label: 'Oynatma Listesi Ekle',
                ),
              ],
            ),
          ),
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
