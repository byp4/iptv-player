import 'dart:async';
import 'dart:convert';
import 'package:android_intent_plus/android_intent.dart';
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

const gLive = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF14C8A8), Color(0xFF0A8FD6)],
);
const gMovie = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFF5F6D), Color(0xFFFF9966)],
);
const gSeries = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF5B6CFF), Color(0xFFA77BFF)],
);
const gBanner = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFF1E5BFF), Color(0xFF00B7FF)],
);

const kSortOpts = {'default': 'Varsayılan', 'az': 'A → Z', 'za': 'Z → A'};
const kDeviceOpts = {
  'auto': 'Otomatik',
  'phone': 'Telefon',
  'tv': 'TV / geniş ekran'
};
const kFormatOpts = {'ts': 'TS (varsayılan)', 'm3u8': 'M3U8 (HLS)'};
const kExtOpts = {
  'internal': 'Dahili oynatıcı',
  'vlc': 'VLC',
  'mx': 'MX Player',
  'chooser': 'Sistem seçici',
};
const kSubSizeOpts = {'small': 'Küçük', 'medium': 'Orta', 'large': 'Büyük'};
const kSubColorOpts = {'white': 'Beyaz', 'yellow': 'Sarı'};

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

String groupOf(Channel c) => c.group.isEmpty ? 'Diğer' : c.group;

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

List<String> sortStrings(List<String> l, String mode) {
  if (mode == 'default') return l;
  final r = [...l]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return mode == 'za' ? r.reversed.toList() : r;
}

List<Channel> sortChannels(List<Channel> l, String mode) {
  if (mode == 'default') return l;
  final r = [...l]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return mode == 'za' ? r.reversed.toList() : r;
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

  String get baseUrl {
    var s = server.trim();
    if (!s.startsWith('http')) s = 'http://$s';
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  String get playlistUrl {
    if (type == 'xtream') {
      return '$baseUrl/get.php?username=${Uri.encodeComponent(user.trim())}'
          '&password=${Uri.encodeComponent(pass.trim())}'
          '&type=m3u_plus&output=${app.s('live_format', 'ts')}';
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
  Set<String> hiddenLive = {};
  Set<String> hiddenMovie = {};
  Set<String> hiddenSeries = {};
  Set<String> locked = {};
  final Set<String> unlocked = {};
  List<String> recent = [];
  String? expiry;
  bool loading = false;
  String? error;
  bool ready = false;
  Map<String, String> _s = {};

  String s(String k, [String d = '']) => _s[k] ?? d;
  bool b(String k) => _s[k] == '1';
  String get pin => s('pin');

  Future<void> setS(String k, String v) async {
    _s[k] = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('s_$k', v);
  }

  Future<void> setB(String k, bool v) => setS(k, v ? '1' : '0');

  Set<String> hiddenOf(Kind k) => k == Kind.live
      ? hiddenLive
      : (k == Kind.movie ? hiddenMovie : hiddenSeries);

  Account? get active {
    for (final a in accounts) {
      if (a.id == activeId) return a;
    }
    return null;
  }

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _s = {
      for (final k in p.getKeys())
        if (k.startsWith('s_')) k.substring(2): p.getString(k) ?? ''
    };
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

  Future<void> _saveList(String key, Iterable<String> v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, v.toList());
  }

  Future<void> load() async {
    final a = active;
    if (a == null) return;
    loading = true;
    error = null;
    expiry = null;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      favorites = (p.getStringList('fav_${a.id}') ?? []).toSet();
      hiddenLive = (p.getStringList('hid_live_${a.id}') ?? []).toSet();
      hiddenMovie = (p.getStringList('hid_movie_${a.id}') ?? []).toSet();
      hiddenSeries = (p.getStringList('hid_series_${a.id}') ?? []).toSet();
      locked = (p.getStringList('lock_${a.id}') ?? []).toSet();
      recent = p.getStringList('rec_${a.id}') ?? [];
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
      _loadInfo(a);
    } catch (e) {
      if (activeId != a.id) return;
      channels = [];
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  Future<void> _loadInfo(Account a) async {
    if (a.type != 'xtream') return;
    try {
      final res = await http
          .get(Uri.parse(
              '${a.baseUrl}/player_api.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}'))
          .timeout(const Duration(seconds: 15));
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['user_info'] is Map) {
        final e = (j['user_info'] as Map)['exp_date'];
        if (e == null) {
          expiry = 'Sınırsız';
        } else {
          final sec = int.tryParse(e.toString());
          if (sec != null) {
            expiry = _fmt(DateTime.fromMillisecondsSinceEpoch(sec * 1000));
          }
        }
        if (activeId == a.id) notifyListeners();
      }
    } catch (_) {}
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
    unlocked.clear();
    await _save();
    await load();
  }

  Future<void> remove(Account a) async {
    accounts.removeWhere((x) => x.id == a.id);
    final p = await SharedPreferences.getInstance();
    for (final k in [
      'fav_',
      'hid_live_',
      'hid_movie_',
      'hid_series_',
      'lock_',
      'rec_'
    ]) {
      await p.remove('$k${a.id}');
    }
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
    await _saveList('fav_${a.id}', favorites);
  }

  Future<void> setHidden(Kind k, Set<String> v) async {
    final a = active;
    if (a == null) return;
    hiddenOf(k)
      ..clear()
      ..addAll(v);
    notifyListeners();
    await _saveList('hid_${k.name}_${a.id}', v);
  }

  Future<void> setLocked(Set<String> v) async {
    final a = active;
    if (a == null) return;
    locked
      ..clear()
      ..addAll(v);
    notifyListeners();
    await _saveList('lock_${a.id}', v);
  }

  void addRecent(String url) {
    recent.remove(url);
    recent.insert(0, url);
    if (recent.length > 60) recent = recent.sublist(0, 60);
    final a = active;
    if (a != null) _saveList('rec_${a.id}', recent);
    scheduleMicrotask(notifyListeners);
  }

  Future<void> clearRecent(Kind? k) async {
    if (k == null) {
      recent = [];
    } else {
      final urls = <String>{};
      for (final c in channels) {
        if (c.kind == k) urls.add(c.url);
      }
      recent = recent.where((u) => !urls.contains(u)).toList();
    }
    notifyListeners();
    final a = active;
    if (a != null) await _saveList('rec_${a.id}', recent);
  }

  int count(Kind k) {
    final hid = hiddenOf(k);
    return channels.where((c) => c.kind == k && !hid.contains(groupOf(c))).length;
  }
}

final app = AppState();

bool isWide(double w) {
  final d = app.s('device', 'auto');
  if (d == 'tv') return true;
  if (d == 'phone') return false;
  return w >= 800;
}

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
      home: const Shell(),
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

class FocusTile extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Gradient gradient;
  final bool autofocus;
  final double radius;
  const FocusTile({
    super.key,
    required this.child,
    required this.onTap,
    required this.gradient,
    this.autofocus = false,
    this.radius = 24,
  });
  @override
  State<FocusTile> createState() => _FocusTileState();
}

class _FocusTileState extends State<FocusTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _f ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 150),
      child: Container(
        decoration: BoxDecoration(
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
              color: _f ? Colors.white : Colors.transparent, width: 3),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            borderRadius: BorderRadius.circular(widget.radius),
            onFocusChange: (v) => setState(() => _f = v),
            onTap: widget.onTap,
            child: widget.child,
          ),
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

// ------------------------------------------------------------- PIN VE DIYALOGLAR

Future<bool> askPin(BuildContext context, {String title = 'PIN gir'}) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 6,
        decoration: const InputDecoration(counterText: ''),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text == app.pin),
            child: const Text('Tamam')),
      ],
    ),
  );
  if (ok == false && ctrl.text.isNotEmpty && ctrl.text != app.pin) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Yanlış PIN')));
    }
  }
  return ok == true;
}

Future<String?> newPinDialog(BuildContext context) {
  final a = TextEditingController();
  final b = TextEditingController();
  String? err;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) => AlertDialog(
        title: const Text('Yeni PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: a,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                  labelText: 'PIN (4-6 rakam)', counterText: ''),
            ),
            TextField(
              controller: b,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                  labelText: 'PIN tekrar', counterText: ''),
            ),
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(err!,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (a.text.length < 4) {
                setSt(() => err = 'En az 4 rakam gir');
                return;
              }
              if (a.text != b.text) {
                setSt(() => err = "PIN'ler aynı değil");
                return;
              }
              Navigator.pop(ctx, a.text);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
}

Future<void> chooseOption(BuildContext context, String title, String key,
    Map<String, String> opts, String def,
    {bool reload = false}) async {
  final cur = app.s(key, def);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        for (final e in opts.entries)
          ListTile(
            title: Text(e.value),
            trailing:
                e.key == cur ? const Icon(Icons.check, color: kAccent) : null,
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ],
    ),
  );
  if (v != null && v != cur) {
    await app.setS(key, v);
    if (reload) app.load();
  }
}

Future<void> launchExternal(String url, String which) async {
  String? pkg;
  if (which == 'vlc') pkg = 'org.videolan.vlc';
  if (which == 'mx') pkg = 'com.mxtech.videoplayer.ad';
  try {
    await AndroidIntent(
      action: 'action_view',
      data: Uri.encodeFull(url),
      type: 'video/*',
      package: pkg,
    ).launch();
  } catch (_) {}
}

Future<void> openChannel(BuildContext context, List<Channel> list, int i) async {
  final c = list[i];
  final g = groupOf(c);
  if (app.pin.isNotEmpty && app.locked.contains(g) && !app.unlocked.contains(g)) {
    final ok = await askPin(context);
    if (!ok) return;
    app.unlocked.add(g);
  }
  if (!context.mounted) return;
  final ext = app.s('ext_player', 'internal');
  if (ext != 'internal') {
    app.addRecent(c.url);
    await launchExternal(c.url, ext);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PlayerPage(channels: list, index: i)),
  );
}

Widget channelTile(BuildContext context, List<Channel> list, int i) {
  final c = list[i];
  final fav = app.isFav(c.url);
  final lock = app.pin.isNotEmpty && app.locked.contains(groupOf(c));
  return ListTile(
    focusColor: kFocus,
    leading: logoBox(c.logo, 44),
    title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: c.group.isEmpty
        ? null
        : Text(c.group, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lock) const Icon(Icons.lock, size: 16, color: Colors.white54),
        IconButton(
          icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? Colors.redAccent : null),
          onPressed: () => app.toggleFav(c.url),
        ),
      ],
    ),
    onTap: () => openChannel(context, list, i),
  );
}

void showAccountSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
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
                title: Text(a.name),
                subtitle: Text(a.type == 'xtream' ? 'Xtream' : 'M3U'),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(a);
                },
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Hesap ekle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountEditPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('Hesapları yönet'),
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

// ------------------------------------------------------------------ ANA KABUK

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

// ------------------------------------------------------------------ KANAL LISTESI

class ChannelsPage extends StatelessWidget {
  final String title;
  final Kind? kind;
  final String special;
  const ChannelsPage(
      {super.key, required this.title, this.kind, this.special = ''});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(title),
        body: ChannelsView(
            title: title, kind: kind, special: special, showTitle: false),
      ),
    );
  }
}

class ChannelsView extends StatefulWidget {
  final String title;
  final Kind? kind;
  final String special; // '', 'fav', 'recent'
  final bool showTitle;
  const ChannelsView({
    super.key,
    required this.title,
    this.kind,
    this.special = '',
    this.showTitle = true,
  });
  @override
  State<ChannelsView> createState() => _ChannelsViewState();
}

class _ChannelsViewState extends State<ChannelsView> {
  String _q = '';
  String? _group;

  List<Channel> _base() {
    if (widget.special == 'fav') {
      return app.channels.where((c) => app.isFav(c.url)).toList();
    }
    if (widget.special == 'recent') {
      final idx = {
        for (int i = 0; i < app.recent.length; i++) app.recent[i]: i
      };
      final l = app.channels.where((c) => idx.containsKey(c.url)).toList();
      l.sort((a, b) => idx[a.url]!.compareTo(idx[b.url]!));
      return l;
    }
    final hid = app.hiddenOf(widget.kind!);
    return app.channels
        .where((c) => c.kind == widget.kind && !hid.contains(groupOf(c)))
        .toList();
  }

  Widget _groupList(List<String> groups, {bool pop = false}) {
    final items = ['Tümü', ...groups];
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final sel = (i == 0 && _group == null) || (i > 0 && items[i] == _group);
        final lock =
            i > 0 && app.pin.isNotEmpty && app.locked.contains(items[i]);
        return ListTile(
          selected: sel,
          selectedColor: Colors.white,
          selectedTileColor: const Color(0x556C63FF),
          focusColor: kFocus,
          title: Text(items[i], maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: lock ? const Icon(Icons.lock, size: 16) : null,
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
      builder: (_) =>
          SizedBox(height: 420, child: _groupList(groups, pop: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final isKind = widget.special.isEmpty;
        final base = _base();
        var groups = <String>[];
        if (isKind) {
          final seen = <String>{};
          for (final c in base) {
            if (seen.add(groupOf(c))) groups.add(groupOf(c));
          }
          groups = sortStrings(
              groups, app.s('cat_sort_${widget.kind!.name}', 'default'));
          if (_group != null && !seen.contains(_group)) _group = null;
        }
        final q = _q.toLowerCase();
        var list = base.where((c) {
          if (_group != null && groupOf(c) != _group) return false;
          return q.isEmpty || c.name.toLowerCase().contains(q);
        }).toList();
        if (widget.special == 'fav') {
          list = sortChannels(list, app.s('fav_sort', 'default'));
        } else if (widget.kind == Kind.live) {
          list = sortChannels(list, app.s('chan_sort', 'default'));
        }

        return LayoutBuilder(builder: (context, box) {
          final wide = isWide(box.maxWidth) && isKind;
          final right = Column(
            children: [
              if (widget.showTitle)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(widget.title,
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold)),
                  ),
                ),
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
                    if (!wide && isKind)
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
                          widget.special == 'fav'
                              ? 'Henüz favori yok'
                              : (widget.special == 'recent'
                                  ? 'Henüz izlenen yok'
                                  : 'İçerik bulunamadı'),
                          style: const TextStyle(color: Colors.white60),
                        ),
                      )
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, i) =>
                            channelTile(context, list, i),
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
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Kanal, film veya dizi ara',
              border: InputBorder.none,
            ),
          ),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            if (_q.length < 2) {
              return const Center(
                  child: Text('En az 2 harf yaz',
                      style: TextStyle(color: Colors.white60)));
            }
            final list = app.channels
                .where((c) => c.name.toLowerCase().contains(_q))
                .take(300)
                .toList();
            if (list.isEmpty) {
              return const Center(
                  child:
                      Text('Sonuç yok', style: TextStyle(color: Colors.white60)));
            }
            return ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) => channelTile(context, list, i),
            );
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
        appBar: transparentBar(
            widget.edit == null ? 'Hesap ekle' : 'Hesabı düzenle'),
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
                  _field(_url, 'M3U liste adresi (URL)',
                      type: TextInputType.url)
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

class _SItem {
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;
  _SItem(this.icon, this.title, this.value, this.onTap);
}

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Future<void> _confirmClear(
      BuildContext context, String title, Kind? k) async {
    final ok = await showDialog
