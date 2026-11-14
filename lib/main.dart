import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kBg1 = Color(0xFF0B0B1A);
const kBg2 = Color(0xFF1B1238);
const kCard = Color(0xFF1E1B3A);
const kAccent = Color(0xFF6C63FF);
const kBorder = Color(0x22FFFFFF);
const kFocus = Color(0x33FFFFFF);

// ---------------------------------------------------------------- MODELLER

enum Kind { live, movie, series }

class Channel {
  final String name;
  final String url;
  final String? logo;
  final String group;
  final Kind kind;
  Channel(this.name, this.url, this.logo, this.group, this.kind);
}

Kind detectKind(String url) {
  final u = url.toLowerCase();
  if (u.contains('/series/')) return Kind.series;
  if (u.contains('/movie/')) return Kind.movie;
  final path = u.split('?').first;
  if (path.endsWith('.mp4') || path.endsWith('.mkv') || path.endsWith('.avi')) {
    return Kind.movie;
  }
  return Kind.live;
}

String? _attr(String line, String key) {
  final m = RegExp('$key="([^"]*)"').firstMatch(line);
  final v = m?.group(1);
  return (v == null || v.isEmpty) ? null : v;
}

List<Channel> parseM3u(String text) {
  final result = <Channel>[];
  String? name;
  String? logo;
  String group = '';
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final q = line.lastIndexOf('"');
      final comma = line.indexOf(',', q < 0 ? 0 : q);
      name = comma >= 0 ? line.substring(comma + 1).trim() : 'Kanal';
      if (name.isEmpty) name = 'Kanal';
      logo = _attr(line, 'tvg-logo');
      group = _attr(line, 'group-title') ?? '';
    } else if (!line.startsWith('#')) {
      if (name != null) {
        result.add(Channel(name, line, logo, group, detectKind(line)));
        name = null;
        logo = null;
        group = '';
      }
    }
  }
  return result;
}

List<Channel> parseBytes(Uint8List bytes) {
  return parseM3u(utf8.decode(bytes, allowMalformed: true));
}

class Account {
  final String id;
  String name;
  String type; // 'm3u' veya 'xtream'
  String url;
  String server;
  String user;
  String pass;
  Account({
    required this.id,
    required this.name,
    required this.type,
    this.url = '',
    this.server = '',
    this.user = '',
    this.pass = '',
  });

  String get playlistUrl {
    if (type == 'xtream') {
      var s = server.trim();
      if (!s.startsWith('http')) s = 'http://$s';
      while (s.endsWith('/')) {
        s = s.substring(0, s.length - 1);
      }
      return '$s/get.php?username=${Uri.encodeComponent(user.trim())}'
          '&password=${Uri.encodeComponent(pass.trim())}'
          '&type=m3u_plus&output=ts';
    }
    return url.trim();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'url': url,
        'server': server,
        'user': user,
        'pass': pass,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        url: (j['url'] ?? '') as String,
        server: (j['server'] ?? '') as String,
        user: (j['user'] ?? '') as String,
        pass: (j['pass'] ?? '') as String,
      );
}

// ------------------------------------------------------------- UYGULAMA DURUMU

class AppState extends ChangeNotifier {
  List<Account> accounts = [];
  String? activeId;
  List<Channel> channels = [];
  Set<String> favorites = {};
  bool loading = false;
  String? error;
  bool ready = false;

  Account? get active {
    for (final a in accounts) {
      if (a.id == activeId) return a;
    }
    return null;
  }

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('accounts');
    if (raw != null) {
      accounts = (jsonDecode(raw) as List)
          .map((e) => Account.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    activeId = p.getString('active');
    if (active == null && accounts.isNotEmpty) activeId = accounts.first.id;
    ready = true;
    notifyListeners();
    if (active != null) await load();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'accounts', jsonEncode(accounts.map((a) => a.toJson()).toList()));
    if (activeId != null) {
      await p.setString('active', activeId!);
    } else {
      await p.remove('active');
    }
  }

  Future<void> load() async {
    final a = active;
    if (a == null) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      favorites = (p.getStringList('fav_${a.id}') ?? []).toSet();
      final res = await http.get(Uri.parse(a.playlistUrl),
          headers: {'User-Agent': 'Mozilla/5.0'}).timeout(
        const Duration(seconds: 180),
      );
      if (res.statusCode != 200) {
        throw Exception('Sunucu hatası: ${res.statusCode}');
      }
      final list = await compute(parseBytes, res.bodyBytes);
      if (activeId != a.id) return;
      if (list.isEmpty) throw Exception('Listede kanal bulunamadı');
      channels = list;
    } catch (e) {
      if (activeId != a.id) return;
      channels = [];
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> addOrUpdate(Account a) async {
    final i = accounts.indexWhere((x) => x.id == a.id);
    if (i >= 0) {
      accounts[i] = a;
    } else {
      accounts.add(a);
    }
    activeId = a.id;
    channels = [];
    await _save();
    await load();
  }

  Future<void> switchTo(Account a) async {
    activeId = a.id;
    channels = [];
    await _save();
    await load();
  }

  Future<void> remove(Account a) async {
    accounts.removeWhere((x) => x.id == a.id);
    final p = await SharedPreferences.getInstance();
    await p.remove('fav_${a.id}');
    if (activeId == a.id) {
      activeId = accounts.isEmpty ? null : accounts.first.id;
      channels = [];
      favorites = {};
    }
    await _save();
    notifyListeners();
    if (active != null && channels.isEmpty) await load();
  }

  bool isFav(String url) => favorites.contains(url);

  Future<void> toggleFav(String url) async {
    if (!favorites.remove(url)) favorites.add(url);
    notifyListeners();
    final a = active;
    if (a == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setStringList('fav_${a.id}', favorites.toList());
  }

  int count(Kind k) => channels.where((c) => c.kind == k).length;
}

final app = AppState();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  app.init();
  runApp(const IptvApp());
}

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IPTV Player',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: const ColorScheme.dark(primary: kAccent, secondary: kAccent),
      ),
      home: const HomePage(),
    );
  }
}

// ------------------------------------------------------------ ORTAK BILESENLER

class Bg extends StatelessWidget {
  final Widget child;
  const Bg({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kBg1, kBg2],
        ),
      ),
      child: child,
    );
  }
}

class FocusCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool autofocus;
  final double radius;
  final EdgeInsets padding;
  const FocusCard({
    super.key,
    required this.child,
    required this.onTap,
    this.autofocus = false,
    this.radius = 20,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _f ? const Color(0xFF2B2656) : kCard,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: _f ? kAccent : kBorder, width: _f ? 3 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(widget.radius),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}

Widget logoBox(String? logo, double size) {
  return SizedBox(
    width: size,
    height: size,
    child: logo == null
        ? const Icon(Icons.tv)
        : Image.network(
            logo,
            fit: BoxFit.contain,
            cacheWidth: 96,
            errorBuilder: (_, __, ___) => const Icon(Icons.tv),
          ),
  );
}

PreferredSizeWidget transparentBar(String title) {
  return AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    title: Text(title),
  );
}

// --------------------------------------------------------------------- ANA EKRAN

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Timer? _t;
  DateTime _now = DateTime.now();
  static const _months = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz',
    'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
  ];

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
  String get _date => '${_now.day} ${_months[_now.month - 1]} ${_now.year}';

  void _go(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _open(String title, Kind? k) => _go(ChannelsPage(title: title, kind: k));

  Widget _topBar(bool narrow) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: kAccent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.live_tv, color: Colors.white),
        ),
        const SizedBox(width: 12),
        const Flexible(
          child: Text(
            'IPTV Player',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        if (!narrow) ...[
          const SizedBox(width: 16),
          Container(width: 1, height: 36, color: kBorder),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_time,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
              Text(_date,
                  style: const TextStyle(fontSize: 12, color: Colors.white60)),
            ],
          ),
        ],
        const Spacer(),
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Listeyi yenile',
          onPressed: app.active == null ? null : () => app.load(),
        ),
        IconButton(
          icon: const Icon(Icons.person),
          tooltip: 'Hesaplar',
          onPressed: () => _go(const AccountsPage()),
        ),
      ],
    );
  }

  Widget _bigCard(IconData icon, String title, String sub, VoidCallback onTap,
      {bool compact = false, bool autofocus = false}) {
    return FocusCard(
      autofocus: autofocus,
      onTap: onTap,
      padding: const EdgeInsets.all(8),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 34 : 56, color: kAccent),
            SizedBox(height: compact ? 8 : 12),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: compact ? 14 : 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(sub,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: compact ? 11 : 13, color: Colors.white60)),
          ],
        ),
      ),
    );
  }

  Widget _sideBtn(IconData icon, String label, VoidCallback onTap) {
    return FocusCard(
      onTap: onTap,
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        ],
      ),
    );
  }

  Widget _status() {
    String t;
    Color c = Colors.white60;
    if (app.loading) {
      t = 'Liste yükleniyor…';
    } else if (app.error != null) {
      t = 'Hata: ${app.error}';
      c = Colors.redAccent;
    } else {
      t = 'Aktif hesap: ${app.active?.name ?? '-'}';
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(t, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: c)),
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
            onPressed: () => _go(const AccountEditPage()),
            icon: const Icon(Icons.add),
            label: const Text('Hesap ekle'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ListenableBuilder(
              listenable: app,
              builder: (context, _) {
                return LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth >= 800;
                  if (!app.ready) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (app.accounts.isEmpty) {
                    return Column(children: [
                      _topBar(!wide),
                      Expanded(child: _empty()),
                    ]);
                  }
                  String n(Kind k, String unit) => app.loading
                      ? '…'
                      : '${app.count(k)} $unit';
                  final compact = !wide;
                  final cards = [
                    _bigCard(Icons.live_tv, 'Canlı TV', n(Kind.live, 'kanal'),
                        () => _open('Canlı TV', Kind.live),
                        compact: compact, autofocus: true),
                    _bigCard(Icons.movie, 'Filmler', n(Kind.movie, 'film'),
                        () => _open('Filmler', Kind.movie),
                        compact: compact),
                    _bigCard(Icons.video_library, 'Diziler',
                        n(Kind.series, 'içerik'),
                        () => _open('Diziler', Kind.series),
                        compact: compact),
                  ];
                  final side = [
                    _sideBtn(Icons.playlist_play, 'Hesaplar',
                        () => _go(const AccountsPage())),
                    _sideBtn(Icons.favorite, 'Favoriler',
                        () => _open('Favoriler', null)),
                    _sideBtn(Icons.settings, 'Ayarlar',
                        () => _go(const SettingsPage())),
                  ];
                  if (wide) {
                    final h = math.max(
                        140.0, math.min(320.0, box.maxHeight - 150));
                    return Column(
                      children: [
                        _topBar(false),
                        Expanded(
                          child: Center(
                            child: SizedBox(
                              height: h,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (int i = 0; i < cards.length; i++)
                                          Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.only(
                                                  right: i < cards.length - 1
                                                      ? 16
                                                      : 0),
                                              child: cards[i],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  SizedBox(
                                    width: 260,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (final s in side)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 12),
                                            child: s,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _status(),
                      ],
                    );
                  }
                  return ListView(
                    children: [
                      _topBar(true),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 140,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (int i = 0; i < cards.length; i++)
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                      right: i < cards.length - 1 ? 10 : 0),
                                  child: cards[i],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final s in side)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: s,
                        ),
                      _status(),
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

// ------------------------------------------------------------------ KANAL LISTESI

class ChannelsPage extends StatefulWidget {
  final String title;
  final Kind? kind; // null = favoriler
  const ChannelsPage({super.key, required this.title, this.kind});
  @override
  State<ChannelsPage> createState() => _ChannelsPageState();
}

class _ChannelsPageState extends State<ChannelsPage> {
  String _q = '';
  String? _group;

  String _g(Channel c) => c.group.isEmpty ? 'Diğer' : c.group;

  Widget _groupList(List<String> groups, {bool pop = false}) {
    final items = ['Tümü', ...groups];
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final sel = (i == 0 && _group == null) || (i > 0 && items[i] == _group);
        return ListTile(
          selected: sel,
          selectedColor: Colors.white,
          selectedTileColor: const Color(0x556C63FF),
          focusColor: kFocus,
          title: Text(items[i], maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () {
            setState(() => _group = i == 0 ? null : items[i]);
            if (pop) Navigator.pop(context);
          },
        );
      },
    );
  }

  void _pickGroup(List<String> groups) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SizedBox(height: 420, child: _groupList(groups, pop: true)),
    );
  }

  Widget _tile(List<Channel> list, int i) {
    final c = list[i];
    final fav = app.isFav(c.url);
    return ListTile(
      focusColor: kFocus,
      leading: logoBox(c.logo, 44),
      title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: c.group.isEmpty
          ? null
          : Text(c.group, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
            color: fav ? Colors.redAccent : null),
        onPressed: () => app.toggleFav(c.url),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerPage(channels: list, index: i),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(widget.title),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final base = app.channels
                .where((c) => widget.kind == null
                    ? app.isFav(c.url)
                    : c.kind == widget.kind)
                .toList();
            final groups = <String>[];
            final seen = <String>{};
            for (final c in base) {
              if (seen.add(_g(c))) groups.add(_g(c));
            }
            if (_group != null && !seen.contains(_group)) _group = null;
            final q = _q.toLowerCase();
            final list = base.where((c) {
              if (_group != null && _g(c) != _group) return false;
              return q.isEmpty || c.name.toLowerCase().contains(q);
            }).toList();

            return LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 800;
              final right = Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (v) => setState(() => _q = v),
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Ara',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        if (!wide)
                          IconButton(
                            icon: const Icon(Icons.filter_list),
                            tooltip: 'Kategori',
                            onPressed: () => _pickGroup(groups),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: list.isEmpty
                        ? Center(
                            child: Text(
                              widget.kind == null
                                  ? 'Henüz favori yok'
                                  : 'İçerik bulunamadı',
                              style: const TextStyle(color: Colors.white60),
                            ),
                          )
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (context, i) => _tile(list, i),
                          ),
                  ),
                ],
              );
              if (wide) {
                return Row(
                  children: [
                    SizedBox(width: 280, child: _groupList(groups)),
                    Expanded(child: right),
                  ],
                );
              }
              return right;
            });
          },
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------ HESAPLAR

Future<void> confirmDelete(BuildContext context, Account a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hesabı sil'),
      content: Text('"${a.name}" silinsin mi?'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil')),
      ],
    ),
  );
  if (ok == true) await app.remove(a);
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Hesaplar'),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AccountEditPage())),
          icon: const Icon(Icons.add),
          label: const Text('Hesap ekle'),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            if (app.accounts.isEmpty) {
              return const Center(child: Text('Henüz hesap yok'));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                for (final a in app.accounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FocusCard(
                      onTap: () {
                        app.switchTo(a);
                        Navigator.pop(context);
                      },
                      child: Row(
                        children: [
                          Icon(
                            a.id == app.activeId
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: a.id == app.activeId ? kAccent : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.name,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold)),
                                Text(
                                  a.type == 'xtream'
                                      ? 'Xtream • ${a.server}'
                                      : 'M3U • ${a.url}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.white54),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => AccountEditPage(edit: a)),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => confirmDelete(context, a),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class AccountEditPage extends StatefulWidget {
  final Account? edit;
  const AccountEditPage({super.key, this.edit});
  @override
  State<AccountEditPage> createState() => _AccountEditPageState();
}

class _AccountEditPageState extends State<AccountEditPage> {
  late String _type = widget.edit?.type ?? 'm3u';
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  late final _url = TextEditingController(text: widget.edit?.url ?? '');
  late final _server = TextEditingController(text: widget.edit?.server ?? '');
  late final _user = TextEditingController(text: widget.edit?.user ?? '');
  late final _pass = TextEditingController(text: widget.edit?.pass ?? '');
  String? _err;

  void _save() {
    if (_type == 'm3u' && _url.text.trim().isEmpty) {
      setState(() => _err = 'Liste adresini gir');
      return;
    }
    if (_type == 'xtream' &&
        (_server.text.trim().isEmpty ||
            _user.text.trim().isEmpty ||
            _pass.text.trim().isEmpty)) {
      setState(() => _err = 'Sunucu, kullanıcı adı ve şifreyi gir');
      return;
    }
    final name = _name.text.trim();
    final a = Account(
      id: widget.edit?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.isEmpty
          ? (_type == 'xtream' ? _server.text.trim() : 'Listem')
          : name,
      type: _type,
      url: _url.text.trim(),
      server: _server.text.trim(),
      user: _user.text.trim(),
      pass: _pass.text.trim(),
    );
    app.addOrUpdate(a);
    Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String label,
      {bool obscure = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(widget.edit == null ? 'Hesap ekle' : 'Hesabı düzenle'),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'm3u', label: Text('M3U')),
                    ButtonSegment(value: 'xtream', label: Text('Xtream')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 16),
                _field(_name, 'Hesap adı (isteğe bağlı)'),
                if (_type == 'm3u')
                  _field(_url, 'M3U liste adresi (URL)', type: TextInputType.url)
                else ...[
                  _field(_server, 'Sunucu (ör. http://ornek.com:8080)',
                      type: TextInputType.url),
                  _field(_user, 'Kullanıcı adı'),
                  _field(_pass, 'Şifre', obscure: true),
                ],
                if (_err != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_err!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                FilledButton(onPressed: _save, child: const Text('Kaydet')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------ AYARLAR

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Ayarlar'),
        body: ListView(
          children: [
            ListTile(
              focusColor: kFocus,
              leading: const Icon(Icons.refresh),
              title: const Text('Listeyi yenile'),
              onTap: () {
                app.load();
                Navigator.pop(context);
              },
            ),
            ListTile(
              focusColor: kFocus,
              leading: const Icon(Icons.playlist_play),
              title: const Text('Hesapları yönet'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AccountsPage())),
            ),
            ListTile(
              focusColor: kFocus,
              leading: const Icon(Icons.info_outline),
              title: const Text('Hakkında'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'IPTV Player',
                applicationVersion: '0.2',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- OYNATICI

class PlayerPage extends StatefulWidget {
  final List<Channel> channels;
  final int index;
  const PlayerPage({super.key, required this.channels, required this.index});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final Player player = Player();
  late final VideoController controller = VideoController(player);
  late int _index = widget.index;
  bool _showName = true;
  Timer? _timer;

  void _show() {
    _showName = true;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showName = false);
    });
  }

  @override
  void initState() {
    super.initState();
    player.open(Media(widget.channels[_index].url));
    _show();
  }

  @override
  void dispose() {
    _timer?.cancel();
    player.dispose();
    super.dispose();
  }

  void _step(int d) {
    final n = widget.channels.length;
    setState(() {
      _index = (_index + d + n) % n;
      _show();
    });
    player.open(Media(widget.channels[_index].url));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.channelDown) {
      _step(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.channelUp) {
      _step(1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.mediaPlayPause) {
      player.playOrPause();
      setState(_show);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.channels[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Positioned.fill(child: Video(controller: controller)),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      ExcludeFocus(
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          color: Colors.white,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Expanded(
                        child: _showName
                            ? Text(
                                ch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  color: Colors.white,
                                  shadows: [Shadow(blurRadius: 4)],
                                ),
                              )
                            : const SizedBox(),
                      ),
                      ExcludeFocus(
                        child: ListenableBuilder(
                          listenable: app,
                          builder: (context, _) => IconButton(
                            icon: Icon(
                              app.isFav(ch.url)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: app.isFav(ch.url)
                                  ? Colors.redAccent
                                  : Colors.white,
                            ),
                            onPressed: () => app.toggleFav(ch.url),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
