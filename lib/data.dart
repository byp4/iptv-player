part of 'main.dart';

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
