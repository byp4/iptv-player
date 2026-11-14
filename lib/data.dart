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
const kSubSizeOpts = {
  'small': 'Küçük',
  'medium': 'Orta',
  'large': 'Büyük',
  'xlarge': 'Çok büyük'
};
const kSubColorOpts = {
  'white': 'Beyaz',
  'yellow': 'Sarı',
  'green': 'Yeşil',
  'cyan': 'Camgöbeği'
};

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

String genMac() {
  final r = math.Random.secure();
  String h(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
  return [0x02, for (int i = 0; i < 5; i++) r.nextInt(256)].map(h).join(':');
}

class Account {
  final String id;
  String name;
  String type; // 'm3u', 'xtream' veya 'stalker'
  String url;
  String server;
  String user;
  String pass;
  String portal;
  String mac;
  Account({
    required this.id,
    required this.name,
    required this.type,
    this.url = '',
    this.server = '',
    this.user = '',
    this.pass = '',
    this.portal = '',
    this.mac = '',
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
        'portal': portal,
        'mac': mac,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: j['type'] as String,
        url: (j['url'] ?? '') as String,
        server: (j['server'] ?? '') as String,
        user: (j['user'] ?? '') as String,
        pass: (j['pass'] ?? '') as String,
        portal: (j['portal'] ?? '') as String,
        mac: (j['mac'] ?? '') as String,
      );
}

// ------------------------------------------------------------- UYGULAMA DURUMU

const _scopedKeys = [
  'fav_',
  'hid_live_',
  'hid_movie_',
  'hid_series_',
  'lock_',
  'rec_'
];

class AppState extends ChangeNotifier {
  List<Account> accounts = [];
  String? activeId;
  List<Profile> profiles = [];
  String? profileId;
  String? lastProfileId;
  String deviceMac = '';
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

  bool groupHidden(Channel c) {
    final g = groupOf(c);
    if (hiddenOf(c.kind).contains(g)) return true;
    return b('hide_global') && g.toLowerCase().contains('global');
  }

  Account? get active {
    for (final a in accounts) {
      if (a.id == activeId) return a;
    }
    return null;
  }

  Profile? get profile {
    for (final p in profiles) {
      if (p.id == profileId) return p;
    }
    return null;
  }

  String _sc(Account a) => '${profileId ?? 'x'}_${a.id}';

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
    final pr = p.getString('profiles');
    if (pr != null) {
      profiles = (jsonDecode(pr) as List)
          .map((e) => Profile.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    lastProfileId = p.getString('last_profile');
    activeId = p.getString('active');
    if (active == null && accounts.isNotEmpty) activeId = accounts.first.id;
    var mac = p.getString('device_mac');
    if (mac == null || mac.isEmpty) {
      mac = genMac();
      await p.setString('device_mac', mac);
    }
    deviceMac = mac;
    ready = true;
    notifyListeners();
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

  Future<void> _saveProfiles() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'profiles', jsonEncode(profiles.map((e) => e.toJson()).toList()));
  }

  Future<void> _saveList(String key, Iterable<String> v) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(key, v.toList());
  }

  // ---- profiller

  Future<Profile> addProfile(String name, int avatar) async {
    final pr = Profile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      avatar: avatar,
    );
    profiles.add(pr);
    await _saveProfiles();
    notifyListeners();
    return pr;
  }

  Future<void> updateProfile(Profile pr, String name, int avatar) async {
    pr.name = name;
    pr.avatar = avatar;
    await _saveProfiles();
    notifyListeners();
  }

  Future<void> deleteProfile(Profile pr) async {
    final p = await SharedPreferences.getInstance();
    for (final a in accounts) {
      for (final k in _scopedKeys) {
        await p.remove('$k${pr.id}_${a.id}');
      }
    }
    profiles.removeWhere((x) => x.id == pr.id);
    if (profileId == pr.id) {
      profileId = null;
      channels = [];
    }
    if (lastProfileId == pr.id) {
      lastProfileId = null;
      await p.remove('last_profile');
    }
    await _saveProfiles();
    notifyListeners();
  }

  Future<void> selectProfile(Profile pr) async {
    profileId = pr.id;
    lastProfileId = pr.id;
    channels = [];
    favorites = {};
    hiddenLive = {};
    hiddenMovie = {};
    hiddenSeries = {};
    locked = {};
    recent = [];
    unlocked.clear();
    final p = await SharedPreferences.getInstance();
    await p.setString('last_profile', pr.id);
    notifyListeners();
    await load();
  }

  void logoutProfile() {
    profileId = null;
    channels = [];
    notifyListeners();
  }

  Future<void> wipeAll() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    await p.setString('device_mac', deviceMac);
    accounts = [];
    activeId = null;
    profiles = [];
    profileId = null;
    lastProfileId = null;
    channels = [];
    favorites = {};
    hiddenLive = {};
    hiddenMovie = {};
    hiddenSeries = {};
    locked = {};
    recent = [];
    unlocked.clear();
    _s = {};
    expiry = null;
    error = null;
    loading = false;
    notifyListeners();
  }

  // ---- liste yükleme

  Future<void> load() async {
    final a = active;
    if (a == null) return;
    loading = true;
    error = null;
    expiry = null;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      final sc = _sc(a);
      favorites = (p.getStringList('fav_$sc') ?? []).toSet();
      hiddenLive = (p.getStringList('hid_live_$sc') ?? []).toSet();
      hiddenMovie = (p.getStringList('hid_movie_$sc') ?? []).toSet();
      hiddenSeries = (p.getStringList('hid_series_$sc') ?? []).toSet();
      locked = (p.getStringList('lock_$sc') ?? []).toSet();
      recent = p.getStringList('rec_$sc') ?? [];
      List<Channel> list;
      if (a.type == 'stalker') {
        list = await StalkerClient(a.portal, a.mac).loadChannels();
      } else {
        final res = await http.get(Uri.parse(a.playlistUrl),
            headers: {'User-Agent': 'Mozilla/5.0'}).timeout(
          const Duration(seconds: 180),
        );
        if (res.statusCode != 200) {
          throw Exception('Sunucu hatası: ${res.statusCode}');
        }
        list = await compute(parseBytes, res.bodyBytes);
      }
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

  // ---- hesaplar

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
    for (final pr in profiles) {
      for (final k in _scopedKeys) {
        await p.remove('$k${pr.id}_${a.id}');
      }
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

  // ---- favoriler, gizleme, geçmiş

  bool isFav(String url) => favorites.contains(url);

  Future<void> toggleFav(String url) async {
    if (!favorites.remove(url)) favorites.add(url);
    notifyListeners();
    final a = active;
    if (a == null) return;
    await _saveList('fav_${_sc(a)}', favorites);
  }

  Future<void> setHidden(Kind k, Set<String> v) async {
    final a = active;
    if (a == null) return;
    hiddenOf(k)
      ..clear()
      ..addAll(v);
    notifyListeners();
    await _saveList('hid_${k.name}_${_sc(a)}', v);
  }

  Future<void> setLocked(Set<String> v) async {
    final a = active;
    if (a == null) return;
    locked
      ..clear()
      ..addAll(v);
    notifyListeners();
    await _saveList('lock_${_sc(a)}', v);
  }

  void addRecent(String url) {
    recent.remove(url);
    recent.insert(0, url);
    if (recent.length > 60) recent = recent.sublist(0, 60);
    final a = active;
    if (a != null) _saveList('rec_${_sc(a)}', recent);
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
    if (a != null) await _saveList('rec_${_sc(a)}', recent);
  }

  int count(Kind k) =>
      channels.where((c) => c.kind == k && !groupHidden(c)).length;
}

final app = AppState();

bool isWide(double w) {
  final d = app.s('device', 'auto');
  if (d == 'tv') return true;
  if (d == 'phone') return false;
  return w >= 800;
}
