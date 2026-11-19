import 'dart:io';
part of 'main.dart';

const kBg1 = Color(0xFF000000);
const kBg2 = Color(0xFF000000);
const kCard = Color(0xFF14141A);
const kAccent = Color(0xFF6C63FF);
const kBorder = Color(0x22FFFFFF);
const kFocus = Color(0x33FFFFFF);

const gLive = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF00D0A8), Color(0xFF0A8FD6)],
);
const gMovie = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFF6B6B), Color(0xFFFF9966)],
);
const gSeries = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF6B7CFF), Color(0xFFA77BFF)],
);
const gBanner = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFF1E5BFF), Color(0xFF00A8E8)],
);

const kSortOpts = {'default': 'Varsayılan', 'az': 'A → Z', 'za': 'Z → A'};
const kItemSortOpts = {
  'default': 'Varsayılan',
  'rating': 'En iyi puan',
  'new': 'Yeni eklenen'
};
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

enum Kind { live, movie, series }

String kindName(Kind k) =>
    k == Kind.live ? 'Canlı TV' : (k == Kind.movie ? 'Filmler' : 'Diziler');

class Channel {
  final String name;
  final String url;
  final String? logo;
  final String group;
  final Kind kind;
  final String id;
  final double rating;
  final int added;
  Channel(this.name, this.url, this.logo, this.group, this.kind,
      {this.id = '', this.rating = 0, this.added = 0});
}

class CatInfo {
  final String name;
  final int count;
  const CatInfo(this.name, this.count);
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

// ---- M3U / düz listede bölüm bölüm gelen dizileri tek dizide topla ----
// "Dizi Adı S01 E01" biçimindeki isimleri yakalar (E yerine B de olur).
final _epRe =
    RegExp(r'^(.*?)[\s._\-]*[Ss](\d{1,3})[\s._\-]*[EeBb](\d{1,4})(?![0-9])');

class EpInfo {
  final int season;
  final int episode;
  final String title;
  const EpInfo(this.season, this.episode, this.title);
}

EpInfo? parseEpisodeName(String name) {
  final m = _epRe.firstMatch(name);
  if (m == null) return null;
  final rest = name.substring(m.end).replaceFirst(RegExp(r'^[\s._\-:|•]+'), '');
  return EpInfo(int.parse(m.group(2)!), int.parse(m.group(3)!), rest.trim());
}

class GroupedList {
  final List<Channel> list;
  final Map<String, List<Channel>> eps;
  GroupedList(this.list, this.eps);
}

GroupedList groupSeriesEpisodes(List<Channel> src) {
  final out = <Channel>[];
  final eps = <String, List<Channel>>{};
  final slot = <String, int>{};
  final logo = <String, String?>{};
  final added = <String, int>{};
  final names = <String, String>{};
  final groups = <String, String>{};
  for (final c in src) {
    if (c.kind != Kind.series ||
        c.url.startsWith('series://') ||
        c.url.startsWith('mseries://')) {
      out.add(c);
      continue;
    }
    final m = _epRe.firstMatch(c.name);
    final show = m?.group(1)?.trim() ?? '';
    if (m == null || show.isEmpty) {
      out.add(c);
      continue;
    }
    final key = 'mseries://${c.group}|${show.toLowerCase()}';
    if (!slot.containsKey(key)) {
      slot[key] = out.length;
      out.add(c); // yer tutucu, aşağıda dizi kartıyla değişir
      names[key] = show;
      groups[key] = c.group;
      logo[key] = c.logo;
      added[key] = c.added;
      eps[key] = <Channel>[];
    }
    eps[key]!.add(c);
    logo[key] ??= c.logo;
    if (c.added > added[key]!) added[key] = c.added;
  }
  for (final e in slot.entries) {
    final k = e.key;
    eps[k]!.sort((a, b) {
      final x = parseEpisodeName(a.name), y = parseEpisodeName(b.name);
      final s = (x?.season ?? 0).compareTo(y?.season ?? 0);
      return s != 0 ? s : (x?.episode ?? 0).compareTo(y?.episode ?? 0);
    });
    out[e.value] = Channel(names[k]!, k, logo[k], groups[k]!, Kind.series,
        id: k, added: added[k]!);
  }
  return GroupedList(out, eps);
}

List<Channel> parseBytes(Uint8List bytes) {
  return parseM3u(utf8.decode(bytes, allowMalformed: true));
}

// Liste önbelleği (ayrı isolate'ta çalışır)
Uint8List encodeChannelsBytes(List<Channel> l) {
  final s = jsonEncode([
    for (final c in l)
      [c.name, c.url, c.logo ?? '', c.group, c.kind.index, c.id, c.rating, c.added]
  ]);
  return Uint8List.fromList(utf8.encode(s));
}

List<Channel> decodeChannelsBytes(Uint8List b) {
  final j = jsonDecode(utf8.decode(b)) as List;
  final out = <Channel>[];
  for (final e in j) {
    final l = e as List;
    final logo = '${l[2]}';
    out.add(Channel(
      '${l[0]}',
      '${l[1]}',
      logo.isEmpty ? null : logo,
      '${l[3]}',
      Kind.values[(l[4] as num).toInt()],
      id: '${l[5]}',
      rating: (l[6] as num).toDouble(),
      added: (l[7] as num).toInt(),
    ));
  }
  return out;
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
  String profileId;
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
    this.profileId = '',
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
        'profile': profileId,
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
        profileId: (j['profile'] ?? '') as String,
      );
}

const _scopedKeys = [
  'fav_',
  'hid_live_',
  'hid_movie_',
  'hid_series_',
  'lock_',
  'rec_'
];


String? extractM3uExpiry(String textOrUrl) {
  final patterns = [
    RegExp(r'(?:exp(?:iry)?|valid[_-]?until|end[_-]?date|bitti|son[_-]?tarih)[\s:="]+(\d{4}-\d{2}-\d{2}|\d{2}[./-]\d{2}[./-]\d{4}|\d{10,13})', caseSensitive: false),
    RegExp(r'#EXT-X-EXPIRY:([^\r\n]+)', caseSensitive: false),
  ];
  for (final re in patterns) {
    final m = re.firstMatch(textOrUrl);
    if (m != null && m.group(1) != null) {
      final raw = m.group(1)!.trim();
      final dt = int.tryParse(raw);
      if (dt != null) {
        final ms = dt > 100000000000 ? dt : dt * 1000;
        final d = DateTime.fromMillisecondsSinceEpoch(ms);
        if (d.year >= 2000 && d.year < 2200) {
          return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
        }
      }
      final mIso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
      if (mIso != null) {
        return '${mIso.group(3)}.${mIso.group(2)}.${mIso.group(1)}';
      }
      final mEur = RegExp(r'^(\d{2})[./-](\d{2})[./-](\d{4})').firstMatch(raw);
      if (mEur != null) {
        return '${mEur.group(1)}.${mEur.group(2)}.${mEur.group(3)}';
      }
    }
  }
  return null;
}

class AccountCheckResult {
  final bool ok;
  final String message;
  final String? expiry;
  const AccountCheckResult({required this.ok, required this.message, this.expiry});
}

Future<AccountCheckResult> verifyAccountConnectivity(Account a) async {
  try {
    if (a.type == 'm3u') {
      if (a.url.startsWith('file://')) {
        final f = File(a.url.substring(7));
        if (!await f.exists()) {
          return const AccountCheckResult(
            ok: false,
            message: 'Yerel oynatma listesi dosyası bulunamadı. Lütfen dosyayı kontrol edin.',
          );
        }
        final txt = await f.readAsString();
        if (!txt.contains('#EXTINF') && !txt.contains('http')) {
          return const AccountCheckResult(
            ok: false,
            message: 'Seçilen dosya geçerli bir M3U oynatma listesi içermiyor.',
          );
        }
        return AccountCheckResult(
          ok: true,
          message: 'Yerel M3U listesi doğrulandı.',
          expiry: extractM3uExpiry(txt),
        );
      }
      final uri = Uri.tryParse(a.playlistUrl);
      if (uri == null || uri.host.isEmpty) {
        return const AccountCheckResult(
          ok: false,
          message: 'Geçersiz M3U bağlantısı. Lütfen adres (URL) alanını kontrol edin.',
        );
      }
      try {
        final addrs = await InternetAddress.lookup(uri.host).timeout(const Duration(seconds: 10));
        if (addrs.isEmpty) {
          return const AccountCheckResult(
            ok: false,
            message: 'Sunucu adresi (DNS) çözümlenemedi. Bağlantıyı veya DNS ayarını kontrol edin.',
          );
        }
      } on SocketException {
        return const AccountCheckResult(
          ok: false,
          message: 'DNS veya ağ bağlantısı kurulamadı. Sunucu adresini ve internet bağlantınızı kontrol edin.',
        );
      }
      final res = await http.get(uri, headers: {'User-Agent': 'Mozilla/5.0'}).timeout(const Duration(seconds: 20));
      if (res.statusCode == 401 || res.statusCode == 403) {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucuya erişildi ancak kullanıcı adı, şifre veya erişim izni reddedildi.',
        );
      }
      if (res.statusCode == 404) {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucu yanıt verdi fakat oynatma listesi bulunamadı (404). Bağlantıyı kontrol edin.',
        );
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return AccountCheckResult(
          ok: false,
          message: 'Sunucu hata döndürdü (Kod: ${res.statusCode}). Lütfen bilgileri kontrol edin.',
        );
      }
      final body = utf8.decode(res.bodyBytes, allowMalformed: true);
      final lower = body.toLowerCase();
      if (lower.contains('invalid credentials') ||
          lower.contains('auth failed') ||
          lower.contains('invalid username') ||
          lower.contains('wrong password') ||
          lower.contains('kullanıcı') && lower.contains('hatalı')) {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucu aktif ancak kullanıcı adı veya şifre hatalı görünüyor.',
        );
      }
      if (!body.contains('#EXTINF') && !body.contains('http') && !lower.contains('extm3u')) {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucudan geçerli bir M3U yayın listesi alınamadı.',
        );
      }
      return AccountCheckResult(
        ok: true,
        message: 'M3U listesi aktif ve erişilebilir.',
        expiry: extractM3uExpiry(body) ?? extractM3uExpiry(a.playlistUrl),
      );
    }

    if (a.type == 'xtream') {
      final uri = Uri.tryParse(a.baseUrl);
      if (uri == null || uri.host.isEmpty) {
        return const AccountCheckResult(
          ok: false,
          message: 'Geçersiz Xtream sunucu adresi.',
        );
      }
      try {
        final addrs = await InternetAddress.lookup(uri.host).timeout(const Duration(seconds: 10));
        if (addrs.isEmpty) {
          return const AccountCheckResult(
            ok: false,
            message: 'Xtream sunucu adresi (DNS) çözümlenemedi.',
          );
        }
      } on SocketException {
        return const AccountCheckResult(
          ok: false,
          message: 'DNS veya ağ hatası nedeniyle Xtream sunucusuna bağlanılamadı.',
        );
      }
      final apiUrl =
          '${a.baseUrl}/player_api.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
      final res = await http.get(Uri.parse(apiUrl)).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        return AccountCheckResult(
          ok: false,
          message: 'Xtream sunucusu yanıt vermedi (Kod: ${res.statusCode}).',
        );
      }
      final decoded = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (decoded is! Map) {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucudan beklenen hesap bilgisi alınamadı.',
        );
      }
      final authVal = '${decoded['user_info']?['auth'] ?? ''}';
      final statusVal = '${decoded['user_info']?['status'] ?? ''}';
      if (authVal == '0' || statusVal.toLowerCase() == 'disabled' || statusVal.toLowerCase() == 'invalid') {
        return const AccountCheckResult(
          ok: false,
          message: 'Sunucu aktif ancak kullanıcı adı veya şifre hatalı ya da hesap pasif.',
        );
      }
      final expRaw = '${decoded['user_info']?['exp_date'] ?? ''}';
      String? expFmt;
      final sec = int.tryParse(expRaw);
      if (sec != null && sec > 0) {
        final d = DateTime.fromMillisecondsSinceEpoch(sec * 1000);
        expFmt = '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
      } else if (expRaw.isNotEmpty && expRaw != 'null') {
        expFmt = 'Sınırsız';
      }
      return AccountCheckResult(
        ok: true,
        message: 'Xtream hesabı doğrulandı ve aktif.',
        expiry: expFmt,
      );
    }

    if (a.type == 'stalker') {
      final client = StalkerClient(a.portal, a.mac);
      final list = await client.loadChannels();
      if (list.isEmpty) {
        return const AccountCheckResult(
          ok: false,
          message: 'Stalker portalına erişildi ancak bu MAC adresi için aktif kanal bulunamadı.',
        );
      }
      String? expFmt;
      for (final raw in await client.expiryCandidates()) {
        if (raw.trim().isNotEmpty) {
          expFmt = raw.trim();
          break;
        }
      }
      return AccountCheckResult(
        ok: true,
        message: 'Stalker MAC hesabı aktif ve doğrulandı.',
        expiry: expFmt,
      );
    }

    return const AccountCheckResult(ok: false, message: 'Desteklenmeyen hesap türü.');
  } on SocketException {
    return const AccountCheckResult(
      ok: false,
      message: 'DNS veya ağ bağlantısı sağlanamadı. Lütfen adres ve internet bağlantınızı kontrol edin.',
    );
  } on TimeoutException {
    return const AccountCheckResult(
      ok: false,
      message: 'Sunucu yanıt süresi doldu. Bağlantıyı kontrol edip tekrar deneyin.',
    );
  } catch (e) {
    return AccountCheckResult(
      ok: false,
      message: 'Bağlantı kontrolü başarısız: ${e.toString()}',
    );
  }
}

class AppState extends ChangeNotifier {
  List<Account> allAccounts = [];
  String? activeId;
  List<Profile> profiles = [];
  String? profileId;
  String? lastProfileId;
  String deviceMac = '';
  List<Channel> channels = [];
  Map<String, List<Channel>> mSeriesEps = {};

  Future<List<Channel>> _grouped(List<Channel> raw) async {
    final g = await compute(groupSeriesEpisodes, raw);
    mSeriesEps = g.eps;
    return g.list;
  }
  Set<String> favorites = {};
  Set<String> hiddenLive = {};
  Set<String> hiddenMovie = {};
  Set<String> hiddenSeries = {};
  Set<String> locked = {};
  final Set<String> unlocked = {};
  List<String> recent = [];
  String? expiry;
  final Map<String, String> expiries = {};
  final Map<String, String> expiryDebug = {}; // Stalker tanı bilgisi
  bool loading = false;
  bool softLoading = false;
  String? error;
  bool ready = false;
  double progress = 0;
  String progressLabel = '';
  int rev = 0;
  final Map<Kind, String> stage = {
    Kind.live: 'wait',
    Kind.movie: 'wait',
    Kind.series: 'wait'
  };
  final Map<Kind, int> stageCount = {
    Kind.live: 0,
    Kind.movie: 0,
    Kind.series: 0
  };
  int _token = 0;
  final Map<String, Object> _cache = {};
  Map<String, String> _s = {};

  // Geçerli profile ait listeler
  List<Account> get accounts {
    final pid = profileId ?? '';
    return allAccounts.where((a) => a.profileId == pid).toList();
  }

  String expiryOf(Account a) => expiries[a.id] ?? '';

  String s(String k, [String d = '']) => _s[k] ?? d;
  bool b(String k) => _s[k] == '1';
  String get pin => s('pin');

  void _invalidate() {
    _cache.clear();
    rev++;
  }

  T _memo<T extends Object>(String key, T Function() f) {
    final c = _cache[key];
    if (c != null) return c as T;
    final v = f();
    _cache[key] = v;
    return v;
  }

  Future<void> setS(String k, String v) async {
    _s[k] = v;
    if (k == 'lang') langTick.value++;
    if (k.startsWith('cat_sort') || k == 'hide_global') _invalidate();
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
    final pid = profileId ?? '';
    for (final a in allAccounts) {
      if (a.id == activeId && a.profileId == pid) return a;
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

  // ---- önbellekli görünümler

  List<Channel> itemsOf(Kind k) => _memo(
      'items_${k.name}',
      () => channels.where((c) => c.kind == k && !groupHidden(c)).toList());

  int count(Kind k) => itemsOf(k).length;

  List<CatInfo> categories(Kind k) => _memo('cats_${k.name}', () {
        final m = <String, int>{};
        for (final c in itemsOf(k)) {
          final g = groupOf(c);
          m[g] = (m[g] ?? 0) + 1;
        }
        final names =
            sortStrings(m.keys.toList(), s('cat_sort_${k.name}', 'default'));
        return [for (final n in names) CatInfo(n, m[n]!)];
      });

  List<Channel> inGroup(Kind k, String? g) => g == null
      ? itemsOf(k)
      : _memo('grp_${k.name}_$g',
          () => itemsOf(k).where((c) => groupOf(c) == g).toList());

  List<Channel> trend(Kind k) => _memo('trend_${k.name}', () {
        final l = [...itemsOf(k)];
        if (l.isEmpty) return <Channel>[];
        l.sort((a, b) => b.added.compareTo(a.added));
        final recentItems = l.take(400).toList();
        recentItems.sort((a, b) => b.rating.compareTo(a.rating));
        return recentItems.take(15).where((c) => c.logo != null).toList();
      });

  // ---- başlatma

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _s = {
      for (final k in p.getKeys())
        if (k.startsWith('s_')) k.substring(2): p.getString(k) ?? ''
    };
    langTick.value++;
    final raw = p.getString('accounts');
    if (raw != null) {
      allAccounts = (jsonDecode(raw) as List)
          .map((e) => Account.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    for (final a in allAccounts) {
      final e = p.getString('exp_${a.id}');
      if (e != null &&
          (e == 'Sınırsız' || RegExp(r'^\d{2}\.\d{2}\.\d{4}$').hasMatch(e))) {
        expiries[a.id] = e;
      }
    }
    final pr = p.getString('profiles');
    if (pr != null) {
      profiles = (jsonDecode(pr) as List)
          .map((e) => Profile.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    lastProfileId = p.getString('last_profile');
    var mac = p.getString('device_mac');
    if (mac == null || mac.isEmpty) {
      mac = genMac();
      await p.setString('device_mac', mac);
    }
    deviceMac = mac;
    ready = true;
    notifyListeners();
  }

  Future<void> _saveAccounts() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'accounts', jsonEncode(allAccounts.map((a) => a.toJson()).toList()));
  }

  Future<void> _save() async {
    await _saveAccounts();
    final pid = profileId;
    if (pid == null) return;
    final p = await SharedPreferences.getInstance();
    if (activeId != null) {
      await p.setString('active_$pid', activeId!);
    } else {
      await p.remove('active_$pid');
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

  // ---- dosya ve önbellek

  Future<void> _deleteFileOf(Account a) async {
    if (a.url.startsWith('file://')) {
      try {
        await File(a.url.substring(7)).delete();
      } catch (_) {}
    }
  }

  Future<Directory> _hiddenPlaylistDir() async {
    final d = await getApplicationSupportDirectory();
    final dir = Directory('${d.path}/.hidden_playlists');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _cacheFile(Account a) async {
    final dir = await _hiddenPlaylistDir();
    return File('${dir.path}/playlist_${a.id}.bin');
  }

  Future<File> _rawPlaylistFile(Account a) async {
    final dir = await _hiddenPlaylistDir();
    return File('${dir.path}/raw_${a.id}.m3u');
  }

  Future<void> _writeCache(Account a, List<Channel> list) async {
    try {
      final bytes = await compute(encodeChannelsBytes, list);
      final f = await _cacheFile(a);
      await f.writeAsBytes(bytes);
      final p = await SharedPreferences.getInstance();
      await p.setInt('ct_${a.id}', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _deleteCache(Account a) async {
    try {
      final f = await _cacheFile(a);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final p = await SharedPreferences.getInstance();
    await p.remove('ct_${a.id}');
    await p.remove('exp_${a.id}');
    expiries.remove(a.id);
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
    final mine = allAccounts.where((a) => a.profileId == pr.id).toList();
    for (final a in mine) {
      for (final k in _scopedKeys) {
        await p.remove('$k${pr.id}_${a.id}');
      }
      await _deleteFileOf(a);
      await _deleteCache(a);
    }
    allAccounts.removeWhere((a) => a.profileId == pr.id);
    await p.remove('active_${pr.id}');
    if (profileId == pr.id) {
      profileId = null;
      activeId = null;
      channels = [];
      _invalidate();
    }
    profiles.removeWhere((x) => x.id == pr.id);
    if (lastProfileId == pr.id) {
      lastProfileId = null;
      await p.remove('last_profile');
    }
    await _saveAccounts();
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
    _invalidate();
    final p = await SharedPreferences.getInstance();
    // Profil öncesi eklenen listeleri ilk giren profil sahiplenir.
    var claimed = false;
    for (final a in allAccounts) {
      if (a.profileId.isEmpty) {
        a.profileId = pr.id;
        claimed = true;
      }
    }
    if (claimed) await _saveAccounts();
    activeId = p.getString('active_${pr.id}');
    if (activeId == null || !accounts.any((a) => a.id == activeId)) {
      final legacy = p.getString('active');
      if (legacy != null && accounts.any((a) => a.id == legacy)) {
        activeId = legacy;
      } else {
        activeId = accounts.isEmpty ? null : accounts.first.id;
      }
    }
    await p.setString('last_profile', pr.id);
    if (activeId != null) await p.setString('active_${pr.id}', activeId!);
    notifyListeners();
    await loadAuto();
  }

  void logoutProfile() {
    _token++;
    profileId = null;
    activeId = null;
    channels = [];
    loading = false;
    softLoading = false;
    _invalidate();
    notifyListeners();
  }

  Future<void> wipeAll() async {
    final p = await SharedPreferences.getInstance();
    for (final a in allAccounts) {
      await _deleteFileOf(a);
      await _deleteCache(a);
    }
    await p.clear();
    await p.setString('device_mac', deviceMac);
    allAccounts = [];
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
    expiries.clear();
    _s = {};
    expiry = null;
    error = null;
    loading = false;
    softLoading = false;
    _invalidate();
    notifyListeners();
  }

  // ---- liste yükleme

  void cancelLoad() {
    _token++;
    loading = false;
    notifyListeners();
  }

  Future<List<Channel>> _loadM3u(Account a, int my) async {
    stage[Kind.live] = 'run';
    progressLabel = 'Liste okunuyor…';
    progress = 0.1;
    notifyListeners();
    Uint8List bytes;
    final rawFile = await _rawPlaylistFile(a);
    if (a.url.startsWith('file://')) {
      bytes = await File(a.url.substring(7)).readAsBytes();
      await rawFile.writeAsBytes(bytes, flush: true);
    } else if (await rawFile.exists() && s('refresh', 'daily') == 'manual') {
      bytes = await rawFile.readAsBytes();
    } else {
      try {
        final res = await http.get(Uri.parse(a.playlistUrl),
            headers: {'User-Agent': 'Mozilla/5.0'}).timeout(
          const Duration(seconds: 180),
        );
        if (res.statusCode != 200) {
          throw Exception('Sunucu hatası (Kod: ${res.statusCode}). Bağlantı veya kullanıcı bilgilerini kontrol edin.');
        }
        bytes = res.bodyBytes;
        await rawFile.writeAsBytes(bytes, flush: true);
      } on SocketException {
        if (await rawFile.exists()) {
          bytes = await rawFile.readAsBytes();
          error = 'DNS veya ağ bağlantısı kurulamadı; gizli dizindeki kayıtlı liste açıldı.';
        } else {
          throw Exception('DNS veya ağ bağlantısı sağlanamadı. Lütfen adres ve internet bağlantınızı kontrol edin.');
        }
      }
    }
    if (my != _token) return [];
    progressLabel = 'Liste işleniyor…';
    progress = 0.6;
    notifyListeners();
    final rawText = utf8.decode(bytes, allowMalformed: true);
    final exp = extractM3uExpiry(rawText) ?? extractM3uExpiry(a.playlistUrl);
    if (exp != null && exp.isNotEmpty) {
      await _setExpiry(a, exp);
    }
    if (s('epg_url').trim().isEmpty) {
      final autoXml = resolveAutoXmltvUrl(a, m3uContent: rawText);
      if (autoXml != null && autoXml.isNotEmpty) {
        await setS('epg_url', autoXml);
      }
    }
    final list = await compute(parseM3u, rawText);
    for (final k in Kind.values) {
      stageCount[k] = list.where((c) => c.kind == k).length;
      stage[k] = 'done';
    }
    progress = 1;
    return list;
  }

  Future<List<Channel>> _loadXtream(Account a, int my) async {
    final api = XtreamApi(a);
    final out = <Channel>[];
    var okAny = false;
    Object? firstErr;
    const steps = [Kind.live, Kind.movie, Kind.series];
    for (int i = 0; i < 3; i++) {
      final k = steps[i];
      stage[k] = 'run';
      progressLabel = '${kindName(k)} yükleniyor…';
      progress = i / 3;
      notifyListeners();
      try {
        final list = await api.fetch(k, s('live_format', 'ts'), (f) {
          progress = (i + f) / 3;
          notifyListeners();
        });
        if (my != _token) return [];
        out.addAll(list);
        stageCount[k] = list.length;
        okAny = okAny || list.isNotEmpty;
      } catch (e) {
        firstErr ??= e;
      }
      stage[k] = 'done';
      progress = (i + 1) / 3;
      notifyListeners();
    }
    if (!okAny) throw firstErr ?? Exception('Listede içerik bulunamadı');
    return out;
  }

  Future<void> _loadScoped(Account a) async {
    final p = await SharedPreferences.getInstance();
    final sc = _sc(a);
    favorites = (p.getStringList('fav_$sc') ?? []).toSet();
    hiddenLive = (p.getStringList('hid_live_$sc') ?? []).toSet();
    hiddenMovie = (p.getStringList('hid_movie_$sc') ?? []).toSet();
    hiddenSeries = (p.getStringList('hid_series_$sc') ?? []).toSet();
    locked = (p.getStringList('lock_$sc') ?? []).toSet();
    recent = p.getStringList('rec_$sc') ?? [];
  }

  int? _ttlMs() {
    switch (s('refresh', 'daily')) {
      case 'open':
        return 0;
      case 'weekly':
        return 7 * 24 * 3600 * 1000;
      case 'manual':
        return null;
      default:
        return 24 * 3600 * 1000;
    }
  }

  // Açılışta: önbellek geçerliyse oradan yükler, değilse sunucudan.
  Future<void> loadAuto() async {
    final a = active;
    if (a == null) return;
    if (a.type == 'stalker') {
      await load();
      return;
    }
    final f = await _cacheFile(a);
    final rawFile = await _rawPlaylistFile(a);
    final hasCache = await f.exists();
    final hasRaw = await rawFile.exists();
    if (!hasCache && !hasRaw) {
      await load();
      return;
    }
    final my = ++_token;
    softLoading = true;
    error = null;
    notifyListeners();
    try {
      await _loadScoped(a);
      List<Channel> list;
      if (await f.exists()) {
        final bytes = await f.readAsBytes();
        list = await compute(decodeChannelsBytes, bytes);
      } else {
        final rawBytes = await rawFile.readAsBytes();
        final rawText = utf8.decode(rawBytes, allowMalformed: true);
        list = await compute(parseM3u, rawText);
        if (list.isNotEmpty) {
          await _writeCache(a, list);
        }
      }
      if (my != _token) return;
      if (list.isEmpty) throw Exception('boş');
      final grouped = await _grouped(list);
      if (my != _token) return;
      channels = grouped;
      _invalidate();
    } catch (_) {
      softLoading = false;
      if (my == _token) await load();
      return;
    }
    softLoading = false;
    notifyListeners();
    _loadInfo(a);
  }

  // Elle / zorla yenileme
  Future<void> load() async {
    final a = active;
    if (a == null) return;
    final my = ++_token;
    loading = true;
    softLoading = false;
    error = null;
    expiry = null;
    progress = 0.02;
    progressLabel = 'Hazırlanıyor…';
    for (final k in Kind.values) {
      stage[k] = 'wait';
      stageCount[k] = 0;
    }
    notifyListeners();
    try {
      await _loadScoped(a);
      List<Channel> list;
      if (a.type == 'stalker') {
        stage[Kind.live] = 'run';
        progressLabel = 'Portala bağlanılıyor…';
        progress = 0.3;
        notifyListeners();
        list = await StalkerClient(a.portal, a.mac).loadChannels();
        for (final k in Kind.values) {
          stageCount[k] = list.where((c) => c.kind == k).length;
          stage[k] = 'done';
        }
      } else if (a.type == 'xtream') {
        try {
          list = await _loadXtream(a, my);
        } catch (_) {
          if (my != _token) return;
          list = await _loadM3u(a, my);
        }
      } else {
        list = await _loadM3u(a, my);
      }
      if (my != _token) return;
      if (list.isEmpty) throw Exception('Listede içerik bulunamadı');
      final grouped = await _grouped(list);
      if (my != _token) return;
      channels = grouped;
      _invalidate();
      progress = 1;
      _loadInfo(a);
      if (a.type != 'stalker') _writeCache(a, list);
    } catch (e) {
      if (my != _token) return;
      error = e.toString();
    }
    if (my == _token) {
      loading = false;
      notifyListeners();
    }
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  // Farklı biçimlerdeki bitiş tarihini gg.aa.yyyy yapar.
  // Geçersiz / sahte değerlerde (0000-00-00, yıl < 2000) null döner.
  String? _formatExpiry(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return null;
    if (t.toLowerCase().contains('unlimited') || t.contains('Sınırsız')) {
      return 'Sınırsız';
    }
    String? ok(DateTime d) => d.year >= 2000 && d.year < 2200 ? _fmt(d) : null;
    final n = int.tryParse(t);
    if (n != null) {
      if (n < 100000) return null;
      final ms = n > 100000000000 ? n : n * 1000;
      return ok(DateTime.fromMillisecondsSinceEpoch(ms));
    }
    // "April 25, 2027, 6:12 pm"
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final m = RegExp(r'([A-Za-z]{3})[A-Za-z]*\.?\s+(\d{1,2}),?\s+(\d{4})')
        .firstMatch(t);
    if (m != null) {
      final mo = months[m.group(1)!.toLowerCase()];
      if (mo != null) {
        return ok(DateTime(int.parse(m.group(3)!), mo, int.parse(m.group(2)!)));
      }
    }
    // "2027-04-25 18:12:00"
    final m3 = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(t);
    if (m3 != null) {
      final y = int.parse(m3.group(1)!);
      final mo = int.parse(m3.group(2)!);
      final d = int.parse(m3.group(3)!);
      if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
      return ok(DateTime(y, mo, d));
    }
    // "25.04.2027" / "25/04/2027"
    final m2 = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})').firstMatch(t);
    if (m2 != null) {
      final mo = int.parse(m2.group(2)!);
      final d = int.parse(m2.group(1)!);
      if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
      return ok(DateTime(int.parse(m2.group(3)!), mo, d));
    }
    return null;
  }

  Future<void> _setExpiry(Account a, String v) async {
    expiries[a.id] = v;
    if (activeId == a.id) expiry = v;
    final p = await SharedPreferences.getInstance();
    await p.setString('exp_${a.id}', v);
    notifyListeners();
  }

  Future<void> _loadInfo(Account a) async {
    if (a.type == 'stalker') {
      try {
        final cur = StalkerProxy.client;
        final c = (cur != null && cur.portal == a.portal && cur.mac == a.mac)
            ? cur
            : StalkerClient(a.portal, a.mac);
        String? found;
        for (final raw in await c.expiryCandidates()) {
          found = _formatExpiry(raw);
          if (found != null) break;
        }
        if (found == null) {
          expiryDebug[a.id] = c.debugInfo;
          notifyListeners();
        } else {
          expiryDebug.remove(a.id);
        }
        if (found != null) {
          await _setExpiry(a, found);
        } else if (expiries.containsKey(a.id)) {
          // Daha önce kaydedilmiş hatalı değer kalmasın.
          expiries.remove(a.id);
          if (activeId == a.id) expiry = null;
          final p = await SharedPreferences.getInstance();
          await p.remove('exp_${a.id}');
          notifyListeners();
        }
      } catch (_) {}
      return;
    }
    if (a.type != 'xtream') return;
    try {
      final res = await http
          .get(Uri.parse(
              '${a.baseUrl}/player_api.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}'))
          .timeout(const Duration(seconds: 15));
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['user_info'] is Map) {
        final e = (j['user_info'] as Map)['exp_date'];
        String v = 'Sınırsız';
        if (e != null) {
          final sec = int.tryParse(e.toString());
          if (sec != null) {
            v = _fmt(DateTime.fromMillisecondsSinceEpoch(sec * 1000));
          }
        }
        await _setExpiry(a, v);
      }
    } catch (_) {}
  }

  /// Menü açılınca tarihi henüz bilinmeyen listelerin bilgisini tazeler.
  /// (Stalker'da yeni oturum açmamak için yalnızca aktif olanı.)
  void refreshExpiries() {
    for (final a in accounts) {
      if (expiryOf(a).isNotEmpty) continue;
      if (a.type == 'xtream' || a.id == activeId) _loadInfo(a);
    }
  }

  // ---- hesaplar

  Future<void> addOrUpdate(Account a) async {
    final i = allAccounts.indexWhere((x) => x.id == a.id);
    if (a.profileId.isEmpty) {
      a.profileId = i >= 0 ? allAccounts[i].profileId : (profileId ?? '');
    }
    if (i >= 0) {
      allAccounts[i] = a;
    } else {
      allAccounts.add(a);
    }
    activeId = a.id;
    channels = [];
    _invalidate();
    await _save();
    await load();
  }

  Future<void> switchTo(Account a) async {
    _token++;
    activeId = a.id;
    channels = [];
    error = null;
    unlocked.clear();
    _invalidate();
    await _save();
    notifyListeners();
    await loadAuto();
  }

  Future<void> remove(Account a) async {
    allAccounts.removeWhere((x) => x.id == a.id);
    final p = await SharedPreferences.getInstance();
    for (final k in _scopedKeys) {
      await p.remove('$k${a.profileId}_${a.id}');
    }
    await _deleteFileOf(a);
    await _deleteCache(a);
    if (activeId == a.id) {
      activeId = accounts.isEmpty ? null : accounts.first.id;
      channels = [];
      favorites = {};
      _invalidate();
    }
    await _save();
    notifyListeners();
    if (active != null && channels.isEmpty) await loadAuto();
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
    _invalidate();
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
}

final app = AppState();

bool isWide(double w) {
  final d = app.s('device', 'auto');
  if (d == 'tv') return true;
  if (d == 'phone') return false;
  return w >= 800;
}
