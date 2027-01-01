part of 'main.dart';

const kBg1 = Color(0xFF000000);
const kBg2 = Color(0xFF000000);
const kCard = Color(0xFF14141A);

// ======================================================================
//  TEMA SİSTEMİ
//  Varsayılan: siyah-beyaz (soldaki menüyle aynı). Ayarlar > Arayüz >
//  Tema rengi'nden değiştirilir. Seçim cihazda saklanır.
// ======================================================================
class AppTheme {
  final String id;
  final String name;
  final Color accent;
  final double hue; // yüzey tonu (0-360)
  final double sat; // yüzey doygunluğu (0 = nötr gri)
  const AppTheme(this.id, this.name, this.accent, this.hue, this.sat);
}

const kThemes = <AppTheme>[
  AppTheme('neon', 'Neon', Color(0xFF8E7CFF), 245, 0.55),
  AppTheme('black', 'Siyah', Color(0xFFFFFFFF), 0, 0),
  AppTheme('glass', 'Klasik', Color(0xFF9DB7DE), 215, 0.30),
];

AppTheme _curTheme = kThemes.last; // varsayılan: klasik
final ValueNotifier<int> themeTick = ValueNotifier<int>(0);

AppTheme get curTheme => _curTheme;
Color _tint(double l) =>
    HSLColor.fromAHSL(1, _curTheme.hue, _curTheme.sat, l).toColor();

/// Vurgu rengi (seçili öğe, ilerleme çubuğu, odak çerçevesi...).
Color get kAccent => _curTheme.accent;

/// Vurgu rengi zemin olduğunda üstündeki yazı/ikon rengi.
Color get kOnAccent =>
    _curTheme.accent.computeLuminance() > 0.45 ? Colors.black : Colors.white;

/// Açık zeminli (beyaz) düğmelerde odak çerçevesi için okunur vurgu.
Color get kAccentOnLight =>
    _curTheme.accent.computeLuminance() > 0.6
        ? const Color(0xFF6E6E6E)
        : _curTheme.accent;

/// Vurgunun koyu, düşük doygun hâli (seçili satır / rozet zemini).
Color get kSoft => _tint(0.20);
Color get kSheet => isBlack ? const Color(0xFF09090D) : _tint(0.08);

Future<void> loadSavedTheme() async {
  try {
    final sp = await SharedPreferences.getInstance();
    final id = sp.getString('ui_theme') ?? 'glass';
    // Eski "standart" renk temaları kaldırıldı: neon dışındaki her kayıt klasik temaya gider.
    _curTheme =
        kThemes.firstWhere((t) => t.id == id, orElse: () => kThemes.last);
  } catch (_) {}
}


void _rebuildAll() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

Future<void> setTheme(String id) async {
  _curTheme = kThemes.firstWhere((t) => t.id == id, orElse: () => kThemes.last);
  themeTick.value++;
  // Tema rengini sabit okuyan tüm ekranlar yeniden çizilsin.
  WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ui_theme', id);
  } catch (_) {}
}
const kBorder = Color(0x22FFFFFF);

// Rozet ve aksiyon düğmelerinin tema renkleri (Neon / Siyah / Klasik).
Color get kChipFill => isBlack
    ? kBlackCard
    : (isNeon ? const Color(0xE6151A4E) : const Color(0xE6263247));
Color get kChipLine => isBlack
    ? const Color(0x73FFFFFF)
    : kAccent.withOpacity(isNeon ? 0.75 : 0.55);
Color get kChipIcon => isNeon ? kNeonLilac : kAccent;
const kFocus = Color(0x33FFFFFF);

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

    if (line.startsWith('#EXTM3U')) continue;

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
  int tParse = 0; // önbellek okuma + çözme süresi (ms)
  int tGroup = 0; // dizi gruplama süresi (ms)
  bool fromV3 = false; // önbellek zaten gruplu (v3) biçimindeydi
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
      out.add(c);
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

/// Önbellekten okurken çözme + dizi gruplamayı TEK isolate turunda yapar (eski JSON biçimi).
GroupedList decodeAndGroup(Uint8List b) =>
    groupSeriesEpisodes(decodeChannelsBytes(b));

// Önbellek biçimi v2: satır satır (sekmeyle ayrılmış). Dosya parça parça okunur, tüm liste
// bir kerede bellekte tutulmaz; zayıf cihazlarda (TV kutuları) JSON'a göre çok daha hızlıdır.
String _tsvSafe(String x) => (x.contains('\t') || x.contains('\n') || x.contains('\r'))
    ? x.replaceAll(RegExp(r'[\t\r\n]'), ' ')
    : x;

/// args: [dosya yolu, List<Channel>]. Önce geçici dosyaya yazar, sonra yerine taşır.
Future<void> writeCacheTsv(List<Object?> args) async {
  final path = args[0] as String;
  final list = args[1] as List<Channel>;
  final tmp = File('$path.tmp');
  final sink = tmp.openWrite();
  sink.write('#v2\n');
  final sb = StringBuffer();
  var n = 0;
  for (final c in list) {
    sb
      ..write(_tsvSafe(c.name))
      ..write('\t')
      ..write(_tsvSafe(c.url))
      ..write('\t')
      ..write(_tsvSafe(c.logo ?? ''))
      ..write('\t')
      ..write(_tsvSafe(c.group))
      ..write('\t')
      ..write(c.kind.index)
      ..write('\t')
      ..write(_tsvSafe(c.id))
      ..write('\t')
      ..write(c.rating)
      ..write('\t')
      ..write(c.added)
      ..write('\n');
    if (++n % 2000 == 0) {
      sink.write(sb.toString());
      sb.clear();
    }
  }
  sink.write(sb.toString());
  await sink.flush();
  await sink.close();
  await tmp.rename(path);
}

/// Önbellek v3: GRUPLU liste + dizi bölümleri (9. sütun = dizi anahtarı). Açılışta gruplama gerekmez.
/// args: [dosya yolu, List<Channel> gruplu liste, Map<String,List<Channel>> bölümler]
Future<void> writeCacheV3(List<Object?> args) async {
  final path = args[0] as String;
  final list = args[1] as List<Channel>;
  final eps = args[2] as Map<String, List<Channel>>;
  final tmp = File('$path.tmp');
  final sink = tmp.openWrite();
  sink.write('#v3\n');
  final sb = StringBuffer();
  var n = 0;
  void row(Channel c, String ek) {
    sb
      ..write(_tsvSafe(c.name))
      ..write('\t')
      ..write(_tsvSafe(c.url))
      ..write('\t')
      ..write(_tsvSafe(c.logo ?? ''))
      ..write('\t')
      ..write(_tsvSafe(c.group))
      ..write('\t')
      ..write(c.kind.index)
      ..write('\t')
      ..write(_tsvSafe(c.id))
      ..write('\t')
      ..write(c.rating)
      ..write('\t')
      ..write(c.added)
      ..write('\t')
      ..write(_tsvSafe(ek))
      ..write('\n');
    if (++n % 2000 == 0) {
      sink.write(sb.toString());
      sb.clear();
    }
  }

  for (final c in list) {
    row(c, '');
  }
  for (final e in eps.entries) {
    for (final c in e.value) {
      row(c, e.key);
    }
  }
  sink.write(sb.toString());
  await sink.flush();
  await sink.close();
  await tmp.rename(path);
}

/// Hızlı açılış için YALNIZCA canlı yayınları içeren küçük önbellek (v3 biçimi, bölümsüz).
/// args: [dosya yolu, List<Channel> gruplu liste]
Future<void> writeCacheLive(List<Object?> args) async {
  final path = args[0] as String;
  final list = args[1] as List<Channel>;
  final tmp = File('$path.tmp');
  final sink = tmp.openWrite();
  sink.write('#v3\n');
  final sb = StringBuffer();
  var n = 0;
  for (final c in list) {
    if (c.kind != Kind.live) continue;
    sb
      ..write(_tsvSafe(c.name))
      ..write('\t')
      ..write(_tsvSafe(c.url))
      ..write('\t')
      ..write(_tsvSafe(c.logo ?? ''))
      ..write('\t')
      ..write(_tsvSafe(c.group))
      ..write('\t')
      ..write(c.kind.index)
      ..write('\t')
      ..write(_tsvSafe(c.id))
      ..write('\t')
      ..write(c.rating)
      ..write('\t')
      ..write(c.added)
      ..write('\t')
      ..write('\n');
    if (++n % 2000 == 0) {
      sink.write(sb.toString());
      sb.clear();
    }
  }
  sink.write(sb.toString());
  await sink.flush();
  await sink.close();
  await tmp.rename(path);
}

/// Film VEYA dizi için ayrı önbellek (v3 biçimi). Açılışta her tür kendi dosyasından
/// paralel okunur; film sayfası, dizi/tüm önbellek okunmasını beklemeden açılır.
/// args: [dosya yolu, List<Channel> gruplu liste, Map<String,List<Channel>> bölümler, Kind indeksi]
Future<void> writeCacheKind(List<Object?> args) async {
  final path = args[0] as String;
  final list = args[1] as List<Channel>;
  final eps = args[2] as Map<String, List<Channel>>;
  final kind = Kind.values[args[3] as int];
  final tmp = File('$path.tmp');
  final sink = tmp.openWrite();
  sink.write('#v3\n');
  final sb = StringBuffer();
  var n = 0;
  void row(Channel c, String ek) {
    sb
      ..write(_tsvSafe(c.name))
      ..write('\t')
      ..write(_tsvSafe(c.url))
      ..write('\t')
      ..write(_tsvSafe(c.logo ?? ''))
      ..write('\t')
      ..write(_tsvSafe(c.group))
      ..write('\t')
      ..write(c.kind.index)
      ..write('\t')
      ..write(_tsvSafe(c.id))
      ..write('\t')
      ..write(c.rating)
      ..write('\t')
      ..write(c.added)
      ..write('\t')
      ..write(_tsvSafe(ek))
      ..write('\n');
    if (++n % 2000 == 0) {
      sink.write(sb.toString());
      sb.clear();
    }
  }

  for (final c in list) {
    if (c.kind == kind) row(c, '');
  }
  if (kind == Kind.series) {
    for (final e in eps.entries) {
      for (final c in e.value) {
        row(c, e.key);
      }
    }
  }
  sink.write(sb.toString());
  await sink.flush();
  await sink.close();
  await tmp.rename(path);
}

/// Önbellek dosyasını okur. v3 ise gruplama yapmadan döner; eski biçimler (JSON/v2) okunup gruplanır.
Future<GroupedList> loadCacheAndGroup(String path) async {
  final sw = Stopwatch()..start();
  final f = File(path);
  final raf = await f.open();
  final first = await raf.read(1);
  await raf.close();
  if (first.isNotEmpty && first[0] == 0x5B) {
    // Eski JSON önbelleği
    final g = groupSeriesEpisodes(decodeChannelsBytes(await f.readAsBytes()));
    g.tParse = sw.elapsedMilliseconds;
    return g;
  }
  final out = <Channel>[];
  final eps = <String, List<Channel>>{};
  var header = true;
  var v3 = false;
  // Tüm dosya tek seferde okunur, satırlar indexOf ile bölünür: stream/LineSplitter'a göre
  // zayıf işlemcilerde (TV kutuları) çok daha hızlı.
  final text = await f.readAsString();
  final len = text.length;
  var pos = 0;
  while (pos < len) {
    var nl = text.indexOf('\n', pos);
    if (nl < 0) nl = len;
    final line = text.substring(pos, nl);
    pos = nl + 1;
    if (header) {
      header = false;
      v3 = line.startsWith('#v3');
      continue;
    }
    if (line.isEmpty) continue;
    final p = line.split('\t');
    if (p.length < 8) continue;
    final ch = Channel(
      p[0],
      p[1],
      p[2].isEmpty ? null : p[2],
      p[3],
      Kind.values[int.parse(p[4])],
      id: p[5],
      rating: double.parse(p[6]),
      added: int.parse(p[7]),
    );
    if (v3 && p.length > 8 && p[8].isNotEmpty) {
      (eps[p[8]] ??= <Channel>[]).add(ch);
    } else {
      out.add(ch);
    }
  }
  final tParse = sw.elapsedMilliseconds;
  if (v3) {
    final g = GroupedList(out, eps);
    g.tParse = tParse;
    g.fromV3 = true;
    return g;
  }
  final g = groupSeriesEpisodes(out);
  g.tParse = tParse;
  g.tGroup = sw.elapsedMilliseconds - tParse;
  return g;
}

List<String> sortStrings(List<String> l, String mode) {
  if (mode == 'default') return l;
  final r = [...l]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return mode == 'za' ? r.reversed.toList() : r;
}

// Küçük harfli ad her kanal için bir kez üretilir (her karşılaştırmada değil).
final Expando<String> _lowerNames = Expando<String>();
String _lowerName(Channel c) => _lowerNames[c] ??= c.name.toLowerCase();

List<Channel> sortChannels(List<Channel> l, String mode) {
  if (mode == 'default') return l;
  final r = [...l]..sort((a, b) => _lowerName(a).compareTo(_lowerName(b)));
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
  String type; 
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

  // M3U linki içinden Xtream API adresini oluşturur
  String? get xtreamApiUrl {
    if (type == 'xtream') {
      return '$baseUrl/player_api.php?username=${Uri.encodeComponent(user.trim())}&password=${Uri.encodeComponent(pass.trim())}';
    }
    if (type == 'm3u') {
      try {
        final uri = Uri.parse(url);
        final u = uri.queryParameters['username'];
        final p = uri.queryParameters['password'];
        if (u != null && p != null) {
          final base = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
          return '$base/player_api.php?username=${Uri.encodeComponent(u)}&password=${Uri.encodeComponent(p)}';
        }
      } catch (_) {}
    }
    return null;
  }

  // M3U linki içinden &exp=... parametresini okur
  String get expiryDate {
    if (type != 'm3u') return '';
    final uri = Uri.tryParse(url);
    if (uri != null) {
      final exp = uri.queryParameters['exp'] ?? uri.queryParameters['expire'];
      if (exp != null && exp.isNotEmpty) {
        if (exp.length == 8 && RegExp(r'^\d{8}$').hasMatch(exp)) {
          return '${exp.substring(6, 8)}.${exp.substring(4, 6)}.${exp.substring(0, 4)}';
        }
        return exp;
      }
    }
    return '';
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
  'hidp_live_',
  'hidp_movie_',
  'hidp_series_',
  'lock_',
  'rec_',
  'my_movie_',
  'my_series_'
];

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
  List<String> myMovies = []; // Listem > Filmler (en yeni başta)
  List<String> mySeries = []; // Listem > Diziler (en yeni başta)
  Set<String> hiddenLive = {};
  Set<String> hiddenMovie = {};
  Set<String> hiddenSeries = {};
  // Tamamı gizlenen ülke/dil önekleri ("DE" gibi). Listeye sonradan eklenen
  // aynı önekli kategoriler de otomatik gizlenir.
  Map<Kind, Set<String>> hiddenPrefix = {};
  Set<String> locked = {};
  final Set<String> unlocked = {};
  List<String> recent = [];
  String? expiry;
  final Map<String, String> expiries = {};
  final Map<String, String> expiryDebug = {};
  // Hesap başına bağlantı bilgisi: "etkin/en çok" (ör. 1/2). Panelden canlı güncellenir.
  // Sık değişen ama az yerde görünen bilgiler ayrı bildirilir; tüm ekranlar yeniden kurulmaz.
  final ValueNotifier<int> connTick = ValueNotifier<int>(0);
  final ValueNotifier<int> progressTick = ValueNotifier<int>(0);
  final Map<String, String> conns = {};
  final Map<String, String> connDebug = {};
  String connOf(Account a) => conns[a.id] ?? '';
  Timer? _connTimer;
  bool _connBusy = false;

  Future<void> pollConnections({bool all = false}) async {
    if (_connBusy) return;
    _connBusy = true;
    try {
      final Iterable<Account> list =
          all ? accounts : accounts.where((a) => a.id == activeId);
      var changed = false;
      for (final a in list) {
        if (a.type == 'stalker') {
          // Etkin liste çalan yayının istemcisini yeniden kullanır; diğer listeler için
          // kısa ömürlü ayrı bir istemci açılır (liste menüsünde de sayı görünsün).
          try {
            final cur = StalkerProxy.client;
            final c = (cur != null && cur.portal == a.portal && cur.mac == a.mac)
                ? cur
                : StalkerClient(a.portal, a.mac);
            final v = await c.connectionInfo();
            if (c.connDebug != (connDebug[a.id] ?? '')) {
              connDebug[a.id] = c.connDebug;
              changed = true;
            }
            if (v != null && conns[a.id] != v) {
              conns[a.id] = v;
              changed = true;
            }
          } catch (_) {}
          continue;
        }
        final api = a.xtreamApiUrl;
        if (api == null) continue;
        try {
          final res = await http
              .get(Uri.parse(api))
              .timeout(const Duration(seconds: 10));
          final j = jsonDecode(utf8.decode(res.bodyBytes));
          if (j is Map && j['user_info'] is Map) {
            final ui = j['user_info'] as Map;
            final mx = int.tryParse('${ui['max_connections'] ?? ''}');
            final ac = int.tryParse('${ui['active_cons'] ?? ''}');
            if (mx != null && mx > 0) {
              final v = '${ac ?? 0}/$mx';
              if (conns[a.id] != v) {
                conns[a.id] = v;
                changed = true;
              }
            }
          }
        } catch (_) {}
      }
      if (changed) connTick.value++;
    } finally {
      _connBusy = false;
    }
  }

  // Etkin listenin bağlantı sayısını arka planda her 30 sn'de bir yeniler.
  void startConnWatch() {
    _connTimer?.cancel();
    _connTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => pollConnections());
    pollConnections();
  }
  bool loading = false;
  bool softLoading = false;
  String loadTiming = ''; // son önbellekten açılış süreleri (teşhis)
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
  // Yükleme kartları için: o türün anlık ilerlemesi (0-1) ve önceki açılıştan
  // bilinen tahmini öğe sayısı.
  final Map<Kind, double> stageFrac = {};
  final Map<Kind, int> prevCount = {};
  int _token = 0;
  final Map<String, Object> _cache = {};
  Map<String, String> _s = {};

  List<Account> get accounts {
    final pid = profileId ?? '';
    return allAccounts.where((a) => a.profileId == pid).toList();
  }

  String expiryOf(Account a) {
    if (a.type == 'm3u' && a.expiryDate.isNotEmpty) return a.expiryDate;
    return expiries[a.id] ?? '';
  }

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

  // Yeni listeyi ekrana vermeden önce tür/kategori dizinlerini küçük parçalar halinde
  // hazırlar (ilk Film/Dizi açılışında arayüz takılmasın). false: yükleme iptal edildi.
  Future<bool> _publish(List<Channel> list, int my) async {
    final startRev = rev;
    final items = {for (final k in Kind.values) k: <Channel>[]};
    final groups = {for (final k in Kind.values) k: <String, List<Channel>>{}};
    final sw = Stopwatch()..start();
    for (var i = 0; i < list.length; i++) {
      if ((i & 127) == 0 && sw.elapsedMilliseconds >= 6) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
        if (my != _token) return false;
        sw.reset();
      }
      final c = list[i];
      if (groupHidden(c)) continue;
      items[c.kind]!.add(c);
      (groups[c.kind]![groupOf(c)] ??= <Channel>[]).add(c);
    }
    if (my != _token) return false;
    final unchanged = rev == startRev; // arada ayar/gizleme değiştiyse hazır dizin kullanılmaz
    channels = list;
    _invalidate();
    if (unchanged) {
      for (final k in Kind.values) {
        _cache['items_${k.name}'] = items[k]!;
        _cache['gidx_${k.name}'] = groups[k]!;
      }
    }
    return true;
  }

  Future<void> setS(String k, String v) async {
    _s[k] = v;
    if (k == 'lang') langTick.value++;
    if (k.startsWith('cat') || k == 'hide_global') _invalidate();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('s_$k', v);
  }

  Future<void> setB(String k, bool v) => setS(k, v ? '1' : '0');

  Set<String> hiddenOf(Kind k) => k == Kind.live
      ? hiddenLive
      : (k == Kind.movie ? hiddenMovie : hiddenSeries);

  Profile? get currentProfile {
    final id = profileId;
    if (id == null) return null;
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  bool get isKids => currentProfile?.kids ?? false;

  // Çocuk profilinde kategori veya kanal adı yetişkin içeriğe işaret ediyorsa gizlenir.
  static final RegExp _adultRe = RegExp(
      r'(\bxxx\b|\badult|\bporn|\berotik|\berotic|\bsex|\byeti[şs]kin|18\+|\+18|\b18\s*plus)',
      caseSensitive: false);

  static final RegExp _prefixRe = RegExp(
      r'^\s*[\[\|(┃▎]?\s*([A-ZÇĞİÖŞÜ]{2,4})\s*[\]\)/|:\-–—•★✦►▶▎▏┃]');

  static String? prefixOf(String group) => _prefixRe.firstMatch(group)?.group(1);

  /// Kategori adı bu türde gizli mi (tek tek seçilmiş ya da öneki tamamen gizli).
  bool categoryHidden(Kind k, String g) {
    if (hiddenOf(k).contains(g)) return true;
    final px = prefixOf(g);
    return px != null && (hiddenPrefix[k]?.contains(px) ?? false);
  }

  bool groupHidden(Channel c) {
    final g = groupOf(c);
    if (isKids && _adultRe.hasMatch('$g ${c.name}')) return true;
    if (categoryHidden(c.kind, g)) return true;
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

  List<Channel> itemsOf(Kind k) => _memo(
      'items_${k.name}',
      () => channels.where((c) => c.kind == k && !groupHidden(c)).toList());

  int count(Kind k) => itemsOf(k).length;

  // Kategori -> içerikler. Liste her değiştiğinde tür başına TEK geçişte kurulur;
  // kategoriye girerken tüm liste yeniden taranmaz.
  Map<String, List<Channel>> _groups(Kind k) => _memo('gidx_${k.name}', () {
        final m = <String, List<Channel>>{};
        for (final c in itemsOf(k)) {
          (m[groupOf(c)] ??= <Channel>[]).add(c);
        }
        return m;
      });

  List<CatInfo> categories(Kind k) => _memo('cats_${k.name}', () {
        final m = _groups(k);
        final mode = s('cat_sort_${k.name}', 'default');
        final names = mode == 'default'
            ? _providerOrder(k, m.keys)
            : sortStrings(m.keys.toList(), mode);
        return [for (final n in names) CatInfo(n, m[n]!.length)];
      });

  // Sağlayıcının kategori sırası, hesap ve tür başına saklanır; önbellekten
  // açılışta da aynı sıra kullanılır.
  Future<void> saveCatOrder(
      String accountId, Kind k, Iterable<String> names) async {
    if (names.isEmpty) return; // istek boş döndüyse eski sıra korunur
    final key = 'catord_${accountId}_${k.name}';
    final v = jsonEncode([for (final n in names) n.trim()]);
    if (s(key) != v) await setS(key, v);
  }

  // M3U linkiyle eklenen Xtream hesapları ve önbellekten açılışlar için: yalnızca
  // kategori listeleri istenir (küçük istek), liste yeniden indirilmez.
  Future<void> syncCatOrder(Account a) async {
    if (a.type == 'stalker') return;
    final url = a.xtreamApiUrl;
    Uri u;
    if (url != null) {
      u = Uri.parse(url);
    } else {
      // Dosya ya da kısa link: bilgiler yayın adresinden alınır
      // (http://sunucu/movie/kullanıcı/şifre/123.mp4).
      final re = RegExp(r'^(https?://[^/]+)/(?:live|movie|series)/([^/]+)/([^/]+)/[^/]+$');
      RegExpMatch? m;
      for (final c in channels) {
        m = re.firstMatch(c.url);
        if (m != null) break;
      }
      if (m == null) return; // Xtream sunucusu değil: dosyadaki sıra kullanılır
      u = Uri.parse(m.group(1)!).replace(queryParameters: {
        'username': Uri.decodeComponent(m.group(2)!),
        'password': Uri.decodeComponent(m.group(3)!),
      });
    }
    final api = XtreamApi(Account(
        id: a.id,
        name: a.name,
        type: 'xtream',
        server: a.type == 'xtream' ? a.server : u.origin,
        user: u.queryParameters['username'] ?? '',
        pass: u.queryParameters['password'] ?? ''));
    const actions = {
      Kind.live: 'get_live_categories',
      Kind.movie: 'get_vod_categories',
      Kind.series: 'get_series_categories',
    };
    for (final e in actions.entries) {
      try {
        final j = await api.json(e.value);
        if (j is! List) continue;
        await saveCatOrder(a.id, e.key, [
          for (final c in j)
            if (c is Map) '${c['category_name']}'
        ]);
      } catch (_) {} // alınamazsa eski sıra kalır
    }
  }

  // Sırası bilinmeyen kategoriler (ör. M3U) listedeki sırayla sona eklenir.
  List<String> _providerOrder(Kind k, Iterable<String> present) {
    // Baştaki/sondaki boşluk farkı eşleşmeyi bozmasın.
    final rest = <String, String>{for (final n in present) n.trim(): n};
    final raw = s('catord_${activeId}_${k.name}');
    if (raw.isEmpty) return present.toList();
    return [
      for (final n in (jsonDecode(raw) as List).cast<String>())
        if (rest.containsKey(n)) rest.remove(n)!,
      ...rest.values,
    ];
  }

  List<Channel> inGroup(Kind k, String? g) =>
      g == null ? itemsOf(k) : (_groups(k)[g] ?? <Channel>[]);

  // Sıralanmış kategori: aynı liste bir kez sıralanır, sonraki girişlerde hazır gelir.
  List<Channel> sortedGroup(Kind k, String? g, String sort) {
    if (sort != 'rating' && sort != 'new' && sort != 'az' && sort != 'za') {
      return inGroup(k, g);
    }
    return _memo('srt_${k.name}_${sort}_${g == null ? '' : '=$g'}', () {
      final l = inGroup(k, g);
      if (sort == 'rating') {
        return [...l]..sort((a, b) => ratingCached(b).compareTo(ratingCached(a)));
      }
      if (sort == 'new') {
        // Liste tarih vermiyorsa sondakiler en yeni sayılır.
        if (!l.any((c) => c.added > 0)) return l.reversed.toList();
        return [...l]..sort((a, b) => b.added.compareTo(a.added));
      }
      return sortChannels(l, sort);
    });
  }

  // Oynatma listesine en son eklenen n içerik. Gizlenen kategoriler itemsOf() içinde
  // zaten elendiği için ek bir +18 / regex denetimi yapılmaz (eskiden zayıf TV'de kasıyordu).
  // Panel "eklenme tarihi" vermiyorsa listenin sonundakiler en yeni sayılır.
  // Tüm listeyi sıralamadan en yüksek 'added' değerli m öğeyi (azalan) seçer: O(n).
  static List<Channel> _topByAdded(List<Channel> src, int m) {
    final buf = <Channel>[];
    for (final c in src) {
      if (buf.length >= m && c.added <= buf.last.added) continue;
      var i = buf.length;
      buf.add(c);
      while (i > 0 && buf[i - 1].added < c.added) {
        buf[i] = buf[i - 1];
        i--;
      }
      buf[i] = c;
      if (buf.length > m) buf.removeLast();
    }
    return buf;
  }

  // Aynı film farklı yazılmış olabilir ("X", "X (2025)", "TR - X", "X TR", "X 4K").
  static final RegExp _yearRe = RegExp(r'[\(\[]\s*((?:19|20)\d\d)\s*[\)\]]');
  static final RegExp _leadRe = RegExp(
      r'^\s*[\[\|(]?\s*(TR|DE|EN|US|UK|FR|NL|AR|BR|IT|ES|PL|RU|AZ|KU|4K|VIP)\s*[\]\)/|:\-–—•]\s*');
  static final RegExp _sepRe = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
  static const Set<String> _tagWords = {
    'tr', '4k', 'uhd', 'fhd', 'hd', 'sd', '1080p', '720p', '2160p', 'hevc',
    'h265', 'dublaj', 'altyazili', 'dual', 'multi'
  };

  static final RegExp _bracketRe = RegExp(r'\([^)]*\)|\[[^\]]*\]');
  static final RegExp _codeRe = RegExp(r'^[A-ZÇĞİÖŞÜ]{2,3}$');
  static final RegExp _lowerRe = RegExp(r'[a-zçğıöşü]');
  // Devam filmi numarası (2, II, III...) ek sayılmaz: "Rocky" ile "Rocky II" ayrıdır.
  static final RegExp _sequelRe =
      RegExp(r'^(\d+|i{1,3}|iv|vi{0,3}|ix|x)$', caseSensitive: false);

  static String _titleKey(String name) {
    var t = name.replaceFirst(_leadRe, '').replaceAll(_bracketRe, ' ');
    if (t.trim().isEmpty) t = name;
    final w = t.split(_sepRe).where((e) => e.isNotEmpty).toList();
    // Sondaki etiketler atılır: bilinenler (4K, Dublaj...) ve adın kalanı küçük
    // harfli yazılmışsa her türlü kısa BÜYÜK harf kodu (TR, XX, NF...).
    while (w.length > 1) {
      final last = w.last;
      final tag = _tagWords.contains(foldTr(last));
      final code = _codeRe.hasMatch(last) &&
          !_sequelRe.hasMatch(last) &&
          _lowerRe.hasMatch(w.sublist(0, w.length - 1).join(' '));
      if (!tag && !code) break;
      w.removeLast();
    }
    return foldTr(w.join(' '));
  }

  // Afişi aynı ve biri diğerinin adına ek yapılmış hali mi ("X" / "X yeni kopya")?
  static bool _extendsTitle(String a, String b) {
    final long = a.length > b.length ? a : b;
    final short = a.length > b.length ? b : a;
    if (short.isEmpty || !long.startsWith('$short ')) return false;
    return !long.substring(short.length + 1).split(' ').any(_sequelRe.hasMatch);
  }

  // Sırayı koruyarak her filmden bir tane alır. İki kayıtta da yıl yazıyor ve
  // yıllar farklıysa bunlar ayrı filmdir (yeniden çekim), ikisi de kalır.
  static List<Channel> _uniqueTitles(Iterable<Channel> src, int n) {
    final out = <Channel>[];
    final keys = <String>[];
    final years = <String?>[];
    for (final c in src) {
      if (out.length >= n) break;
      final key = _titleKey(c.name);
      final year = _yearRe.firstMatch(c.name)?.group(1);
      final logo = c.logo ?? '';
      var dup = false;
      for (var i = 0; i < out.length && !dup; i++) {
        if (year != null && years[i] != null && year != years[i]) continue;
        dup = key == keys[i] ||
            (logo.isNotEmpty &&
                logo == out[i].logo &&
                _extendsTitle(key, keys[i]));
      }
      if (dup) continue;
      out.add(c);
      keys.add(key);
      years.add(year);
    }
    return out;
  }

  List<Channel> newest(Kind k, {int n = 12}) => _memo('new_${k.name}', () {
        final all = itemsOf(k);
        if (all.isEmpty) return <Channel>[];
        var hasAdded = false;
        for (final c in all) {
          if (c.added > 0) {
            hasAdded = true;
            break;
          }
        }
        // Tekrarlar ayıklanınca n tane kalsın diye daha fazla aday alınır.
        if (hasAdded) return _uniqueTitles(_topByAdded(all, n * 8), n);
        // Tarih yoksa listenin sonundakiler en yeni.
        return _uniqueTitles(all.reversed, n);
      });

  List<Channel> trend(Kind k) => _memo('trend_${k.name}', () {
        final all = itemsOf(k);
        if (all.isEmpty) return <Channel>[];
        final recentItems = _topByAdded(all, 400);
        recentItems.sort((a, b) => b.rating.compareTo(a.rating));
        return recentItems.take(15).where((c) => c.logo != null).toList();
      });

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
    // İlk kurulum (henüz MAC yok): saat kapalı gelsin. Güncellemede ayar değişmez.
    if ((mac == null || mac.isEmpty) && !_s.containsKey('hide_clock')) {
      _s['hide_clock'] = '1';
      await p.setString('s_hide_clock', '1');
    }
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

  Future<void> _deleteFileOf(Account a) async {
    if (a.url.startsWith('file://')) {
      try {
        await File(a.url.substring(7)).delete();
      } catch (_) {}
    }
  }

  Future<File> _cacheFile(Account a) async {
    final d = await getApplicationSupportDirectory();
    return File('${d.path}/ch_${a.id}.json');
  }

  Future<void> _writeCache(Account a, List<Channel> grouped,
      Map<String, List<Channel>> eps) async {
    try {
      final f = await _cacheFile(a);
      // Önce küçük canlı-yayın önbelleği (açılışta ilk o okunur), sonra tam önbellek.
      try {
        await compute(writeCacheLive, <Object?>['${f.path}.live', grouped]);
      } catch (_) {}
      // Film ve dizi ayrı dosyalara da yazılır: açılışta paralel/artımlı okunur.
      try {
        await Future.wait([
          compute(writeCacheKind,
              <Object?>['${f.path}.movie', grouped, eps, Kind.movie.index]),
          compute(writeCacheKind,
              <Object?>['${f.path}.series', grouped, eps, Kind.series.index]),
        ]);
      } catch (_) {}
      await compute(writeCacheV3, <Object?>[f.path, grouped, eps]);
      final p = await SharedPreferences.getInstance();
      await p.setInt('ct_${a.id}', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _deleteCache(Account a) async {
    try {
      final f = await _cacheFile(a);
      if (await f.exists()) await f.delete();
      final lf = File('${f.path}.live');
      if (await lf.exists()) await lf.delete();
      for (final x in const ['.movie', '.series']) {
        final xf = File('${f.path}$x');
        if (await xf.exists()) await xf.delete();
      }
    } catch (_) {}
    final p = await SharedPreferences.getInstance();
    await p.remove('ct_${a.id}');
    await p.remove('exp_${a.id}');
    expiries.remove(a.id);
  }

  Future<Profile> addProfile(String name, int avatar,
      {String pin = '', bool kids = false}) async {
    final pr = Profile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      avatar: avatar,
    );
    pr.pin = pin.isEmpty ? '' : Profile.hashPin(pr.id, pin);
    pr.kids = kids;
    profiles.add(pr);
    await _saveProfiles();
    notifyListeners();
    return pr;
  }

  // pin: null = değişmez, '' = şifreyi kaldır, diğer = yeni şifre.
  Future<void> updateProfile(Profile pr, String name, int avatar,
      {String? pin, bool? kids}) async {
    pr.name = name;
    pr.avatar = avatar;
    if (pin != null) pr.pin = pin.isEmpty ? '' : Profile.hashPin(pr.id, pin);
    if (kids != null) pr.kids = kids;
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
    myMovies = [];
    mySeries = [];
    hiddenLive = {};
    hiddenMovie = {};
    hiddenSeries = {};
    hiddenPrefix = {};
    locked = {};
    recent = [];
    watchProgress = [];
    unlocked.clear();
    _invalidate();
    final p = await SharedPreferences.getInstance();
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
    AppDb.clearEpg();
    await p.setString('device_mac', deviceMac);
    allAccounts = [];
    activeId = null;
    profiles = [];
    profileId = null;
    lastProfileId = null;
    channels = [];
    favorites = {};
    myMovies = [];
    mySeries = [];
    hiddenLive = {};
    hiddenMovie = {};
    hiddenSeries = {};
    hiddenPrefix = {};
    locked = {};
    recent = [];
    watchProgress = [];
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

  void cancelLoad() {
    final added = _pendingNew;
    _pendingNew = null;
    _token++;
    loading = false;
    if (added != null) {
      // Yeni liste iptal edildi: kaydı sil, önceki listeye dön.
      activeId = accounts.any((x) => x.id == _pendingPrevId)
          ? _pendingPrevId
          : null;
      channels = [];
      favorites = {};
      myMovies = [];
      mySeries = [];
      _invalidate();
      remove(added); // önceki liste varsa önbellekten geri açılır
    }
    notifyListeners();
  }

  Future<List<Channel>> _loadM3u(Account a, int my) async {
    stage[Kind.live] = 'run';
    progressLabel = 'Liste okunuyor…';
    progress = 0.1;
    notifyListeners();
    Uint8List bytes;
    if (a.url.startsWith('file://')) {
      bytes = await File(a.url.substring(7)).readAsBytes();
    } else {
      final res = await withPanelUa(
          a.playlistUrl,
          (ua) => http.get(Uri.parse(a.playlistUrl),
                  headers: {'User-Agent': ua}).timeout(
                const Duration(seconds: 180),
              ));
      if (res.statusCode != 200) {
        throw Exception('Sunucu hatası: ${res.statusCode}');
      }
      bytes = res.bodyBytes;
    }
    if (my != _token) return [];
    progressLabel = 'Liste işleniyor…';
    progress = 0.6;
    notifyListeners();
    // Başlıktaki EPG adresi (url-tvg / x-tvg-url). parseM3u ayrı isolate'ta
    // çalıştığı için burada, ana isolate'ta okunur; listeye özel saklanır.
    try {
      final head = utf8.decode(bytes.sublist(0, math.min(bytes.length, 4096)),
          allowMalformed: true);
      final first = head.split('\n').first;
      final m = RegExp(r'(?:url-tvg|x-tvg-url|tvg-url)\s*=\s*"([^"]+)"',
              caseSensitive: false)
          .firstMatch(first);
      final u = m?.group(1)?.split(',').first.trim() ?? '';
      if (app.s('epgh_${a.id}') != u) {
        await setS('epgh_${a.id}', u);
        EpgService.reset();
      }
    } catch (_) {}
    final list = await compute(parseBytes, bytes);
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
          stageFrac[k] = f.clamp(0.0, 1.0).toDouble();
          progressTick.value++;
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
    myMovies = List<String>.of(p.getStringList('my_movie_$sc') ?? const []);
    mySeries = List<String>.of(p.getStringList('my_series_$sc') ?? const []);
    hiddenLive = (p.getStringList('hid_live_$sc') ?? []).toSet();
    hiddenMovie = (p.getStringList('hid_movie_$sc') ?? []).toSet();
    hiddenSeries = (p.getStringList('hid_series_$sc') ?? []).toSet();
    hiddenPrefix = {
      for (final k in Kind.values)
        k: (p.getStringList('hidp_${k.name}_$sc') ?? []).toSet()
    };
    locked = (p.getStringList('lock_$sc') ?? []).toSet();
    recent = p.getStringList('rec_$sc') ?? [];
    watchProgress = [];
    for (final e in p.getStringList('rp_$sc') ?? const <String>[]) {
      try {
        final m = jsonDecode(e);
        if (m is Map) watchProgress.add(m.cast<String, dynamic>());
      } catch (_) {}
    }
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

  Future<void> loadAuto() async {
    final a = active;
    if (a == null) return;
    // Hazırlık sırasında da ekranda "içerik yok" yerine "yükleniyor" görünsün.
    softLoading = true;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    final f = await _cacheFile(a);
    if (!await f.exists()) {
      softLoading = false;
      await load(); // ilk kez / önbellek yok: tam yükleme
      return;
    }
    final ct = p.getInt('ct_${a.id}') ?? 0;
    final ttl = _ttlMs();
    final age = DateTime.now().millisecondsSinceEpoch - ct;
    final fresh = ttl == null || (ttl > 0 && age < ttl);
    // Önbellek eski olsa bile liste ANINDA açılır; yenisi arka planda iner.
    final my = ++_token;
    var migrated = true;
    int? qMs; // canlı listenin açıldığı an (ms)
    var hadLive = true; // hızlı canlı önbelleği var mı (eski kurulumlarda yok)
    var hadSplit = false; // film/dizi ayrı önbellekleri var mı (eski kurulumlarda yok)
    softLoading = true;
    error = null;
    notifyListeners();
    try {
      final sw = Stopwatch()..start();
      await _loadScoped(a);
      final lf = File('${f.path}.live');
      final mf = File('${f.path}.movie');
      final sf = File('${f.path}.series');
      hadLive = await lf.exists();
      hadSplit = hadLive && await mf.exists() && await sf.exists();
      // Üç dosya birbirini beklemeden okunmaya başlar. Hazır olan hemen ekrana gelir:
      // önce canlı (küçük), sonra film, sonra dizi. Dizi/film beklemeden açılır.
      Future<GroupedList>? liveF, movF, serF, fullF;
      if (hadSplit) {
        liveF = compute(loadCacheAndGroup, lf.path);
        movF = compute(loadCacheAndGroup, mf.path);
        serF = compute(loadCacheAndGroup, sf.path);
        movF.ignore();
        serF.ignore();
      } else {
        // Eski önbellek: tam dosya arka planda okunur, canlı küçük dosya varsa hemen açılır.
        fullF = compute(loadCacheAndGroup, f.path);
        fullF.ignore();
        if (hadLive) liveF = compute(loadCacheAndGroup, lf.path);
      }
      var liveL = <Channel>[];
      var movL = <Channel>[];
      var serL = <Channel>[];
      Future<bool> publish() async {
        if (!await _publish([...liveL, ...movL, ...serL], my)) return false;
        notifyListeners();
        return true;
      }

      if (liveF != null) {
        try {
          final q = await liveF;
          if (my != _token) return;
          if (q.list.isNotEmpty) {
            if (a.type == 'stalker') {
              try {
                await StalkerProxy.start(StalkerClient(a.portal, a.mac));
              } catch (_) {}
            }
            liveL = q.list;
            qMs = sw.elapsedMilliseconds;
            loadTiming = 'canlı ${q.list.length} • ilk açılış ${(qMs / 1000).toStringAsFixed(1)} sn';
            if (!await publish()) return; // softLoading açık kalır: henüz gelmemiş bölümler "yükleniyor" gösterir
          }
        } catch (_) {}
      }
      if (hadSplit) {
        final mg = await movF!;
        if (my != _token) return;
        movL = mg.list;
        if (!await publish()) return;
        final tMov = sw.elapsedMilliseconds;
        final sg = await serF!;
        if (my != _token) return;
        serL = sg.list;
        mSeriesEps = sg.eps;
        if (liveL.isEmpty && movL.isEmpty && serL.isEmpty) throw Exception('boş');
        if (!await publish()) return;
        migrated = true;
        loadTiming = '${qMs != null ? 'canlı ${(qMs / 1000).toStringAsFixed(1)} sn • ' : ''}'
            'film ${(tMov / 1000).toStringAsFixed(1)} sn • '
            '${channels.length} içerik • toplam ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} sn';
      } else {
        final g = await fullF!;
        if (my != _token) return;
        if (g.list.isEmpty) throw Exception('boş');
        mSeriesEps = g.eps;
        if (!await _publish(g.list, my)) return;
        migrated = g.fromV3;
        loadTiming = '${qMs != null ? 'ilk açılış ${(qMs / 1000).toStringAsFixed(1)} sn • ' : ''}${g.list.length} içerik • okuma+çözme ${(g.tParse / 1000).toStringAsFixed(1)} sn'
            ' • gruplama ${(g.tGroup / 1000).toStringAsFixed(1)} sn'
            ' • toplam ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} sn';
      }
      if (a.type == 'stalker') {
        // Kanal adresleri yerel yönlendiriciden geçer; önbellekten açılınca da başlat.
        try {
          await StalkerProxy.start(StalkerClient(a.portal, a.mac));
        } catch (_) {}
      }
    } catch (_) {
      softLoading = false;
      if (my == _token) await load();
      return;
    }
    softLoading = false;
    notifyListeners();
    _loadInfo(a);
    Future.delayed(const Duration(seconds: 1), EpgService.warmUp);
    if (!fresh) {
      _refreshQuiet(a, my);
    } else if (!migrated || !hadLive || !hadSplit) {
      // Eski biçimli önbelleği (veya canlı-hızlı önbelleği olmayanı) bir kereliğine yeniden yaz: sonraki açılışlar hızlı olur.
      _writeCache(a, channels, mSeriesEps);
    }
  }

  // Eski önbellekle açılan listeyi, ekranda yükleme göstermeden arka planda yeniler.
  Future<void> _refreshQuiet(Account a, int my) async {
    try {
      List<Channel> list;
      if (a.type == 'stalker') {
        list = await StalkerClient(a.portal, a.mac).loadChannels();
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
      if (my != _token || list.isEmpty) return;
      final grouped = await _grouped(list);
      if (my != _token) return;
      if (!await _publish(grouped, my)) return;
      notifyListeners();
      _loadInfo(a);
      Future.delayed(const Duration(seconds: 1), EpgService.warmUp);
      _writeCache(a, grouped, mSeriesEps);
    } catch (_) {
      // Arka plan yenilemesi başarısız olursa eski liste kullanılmaya devam eder.
    }
  }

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
      final n = channels.where((c) => c.kind == k).length;
      if (n > 0) prevCount[k] = n;
    }
    stageFrac.clear();
    for (final k in Kind.values) {
      stage[k] = 'wait';
      stageCount[k] = 0;
    }
    notifyListeners();
    // Program rehberi (EPG) liste okunurken aynı anda indirilir/işlenir; yükleme bitince hazır olur.
    final epgF = EpgService.prepareDuringLoad();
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
      progressLabel = 'Kategoriler düzenleniyor…';
      notifyListeners();
      final grouped = await _grouped(list);
      if (my != _token) return;
      if (!await _publish(grouped, my)) return;
      progress = 1;
      _loadInfo(a);
      _writeCache(a, grouped, mSeriesEps);
      // Liste hazır; rehber hâlâ işleniyorsa bitmesini bekle (yükleme ekranı açık kalır).
      // Adres ancak liste okununca anlaşılabiliyorsa burada başlatılır. En çok 8 dk beklenir.
      final waitEpg = Future.wait(
          [epgF, EpgService.prepareDuringLoad(), EpgService.prepareStalker()]);
      var done = false;
      waitEpg.whenComplete(() => done = true);
      final tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (done || my != _token) return;
        progressLabel = 'Program rehberi hazırlanıyor… ${EpgService.status}';
        progressTick.value++;
      });
      try {
        await waitEpg.timeout(const Duration(minutes: 8));
      } catch (_) {
      } finally {
        tick.cancel();
      }
      if (my != _token) return;
      Future.delayed(const Duration(seconds: 1), EpgService.warmUp);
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
    final m3 = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(t);
    if (m3 != null) {
      final y = int.parse(m3.group(1)!);
      final mo = int.parse(m3.group(2)!);
      final d = int.parse(m3.group(3)!);
      if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
      return ok(DateTime(y, mo, d));
    }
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
    unawaited(syncCatOrder(a));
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
          expiries.remove(a.id);
          if (activeId == a.id) expiry = null;
          final p = await SharedPreferences.getInstance();
          await p.remove('exp_${a.id}');
          notifyListeners();
        }
      } catch (_) {}
      return;
    }
    
    // M3U veya Xtream fark etmeksizin API üzerinden tarih çekme
    final apiUrl = a.xtreamApiUrl;
    if (apiUrl == null) return;

    try {
      final res = await withPanelUa(
          apiUrl,
          (ua) => http.get(Uri.parse(apiUrl),
              headers: {'User-Agent': ua}).timeout(const Duration(seconds: 15)));
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['user_info'] is Map) {
        final e = (j['user_info'] as Map)['exp_date'];
        String v = 'Sınırsız';
        if (e != null && e.toString().isNotEmpty && e.toString() != 'null') {
          final sec = int.tryParse(e.toString());
          if (sec != null) {
            v = _fmt(DateTime.fromMillisecondsSinceEpoch(sec * 1000));
          }
        }
        await _setExpiry(a, v);
      }
    } catch (_) {}
  }

  void refreshExpiries() {
    for (final a in accounts) {
      if (expiryOf(a).isNotEmpty) continue;
      // Stalker'da yeni oturum açmak çalan yayını düşürebilir: yalnızca aktif.
      if (a.type == 'stalker' && a.id != activeId) continue;
      _loadInfo(a);
      Future.delayed(const Duration(seconds: 1), EpgService.warmUp);
    }
  }

  // Eklenmekte olan YENİ liste ve ondan önce açık olan liste (iptal için).
  Account? _pendingNew;
  String? _pendingPrevId;

  Future<void> addOrUpdate(Account a) async {
    final i = allAccounts.indexWhere((x) => x.id == a.id);
    if (a.profileId.isEmpty) {
      a.profileId = i >= 0 ? allAccounts[i].profileId : (profileId ?? '');
    }
    if (i >= 0) {
      allAccounts[i] = a;
    } else {
      allAccounts.add(a);
      _pendingNew = a;
      _pendingPrevId = activeId;
    }
    activeId = a.id;
    channels = [];
    _invalidate();
    await _save();
    await load();
    if (identical(_pendingNew, a)) _pendingNew = null;
  }

  Future<void> switchTo(Account a) async {
    activeId = a.id;
    channels = [];
    unlocked.clear();
    _invalidate();
    await _save();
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
      myMovies = [];
      mySeries = [];
      _invalidate();
    }
    await _save();
    notifyListeners();
    if (active != null && channels.isEmpty) await loadAuto();
  }

  bool isFav(String url) => favorites.contains(url);

  // ---- Listem (film / dizi) ----
  bool inMyList(Channel c) =>
      (c.kind == Kind.series ? mySeries : myMovies).contains(c.url);

  Future<void> toggleMyList(Channel c) async {
    if (c.kind == Kind.live) return;
    final isSeries = c.kind == Kind.series;
    final l = isSeries ? mySeries : myMovies;
    if (!l.remove(c.url)) l.insert(0, c.url);
    notifyListeners();
    final a = active;
    if (a == null) return;
    await _saveList('${isSeries ? 'my_series_' : 'my_movie_'}${_sc(a)}', l);
  }

  /// Listemdeki öğeler (kayıt sırasıyla); listede artık olmayanlar gizlenir.
  List<Channel> myListItems(Kind k) {
    final urls = k == Kind.series ? mySeries : myMovies;
    if (urls.isEmpty) return const [];
    final want = urls.toSet();
    final found = <String, Channel>{};
    for (final c in channels) {
      if (c.kind == k && want.contains(c.url)) {
        found[c.url] = c;
        if (found.length == want.length) break;
      }
    }
    return [
      for (final u in urls)
        if (found[u] != null) found[u]!
    ];
  }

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
    // Bir önekin listedeki TÜM kategorileri (en az 2) gizlendiyse öneki de hatırla.
    final byPrefix = <String, Set<String>>{};
    for (final c in channels) {
      if (c.kind != k) continue;
      final g = groupOf(c);
      final px = prefixOf(g);
      if (px != null) (byPrefix[px] ??= <String>{}).add(g);
    }
    final px = {
      for (final e in byPrefix.entries)
        if (e.value.length >= 2 && e.value.every(v.contains)) e.key
    };
    hiddenPrefix[k] = px;
    _invalidate();
    notifyListeners();
    await _saveList('hid_${k.name}_${_sc(a)}', v);
    await _saveList('hidp_${k.name}_${_sc(a)}', px);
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

  // ---- Kaldığı yerden devam (film / dizi bölümü): hesap + profil bazlı.
  // Her kayıt: u=url, n=ad, l=afiş, g=grup, k=tür, p=konum(ms), d=süre(ms)
  List<Map<String, dynamic>> watchProgress = [];

  Map<String, dynamic>? _progOf(String url) {
    for (final e in watchProgress) {
      if (e['u'] == url) return e;
    }
    return null;
  }

  // Devam edilecek konum; çok başta (<15 sn) veya bitmeye yakınsa (>%95) null.
  Duration? resumeOf(String url) {
    final e = _progOf(url);
    if (e == null) return null;
    final pos = (e['p'] as num?)?.toInt() ?? 0;
    final dur = (e['d'] as num?)?.toInt() ?? 0;
    if (pos < 15000 || (dur > 0 && pos >= dur * 0.95)) return null;
    return Duration(milliseconds: pos);
  }

  // Oran (0-1) — kartlardaki ilerleme çubuğu için.
  double progressFrac(String url) {
    final e = _progOf(url);
    if (e == null) return 0;
    final pos = (e['p'] as num?)?.toInt() ?? 0;
    final dur = (e['d'] as num?)?.toInt() ?? 0;
    return dur <= 0 ? 0 : (pos / dur).clamp(0.0, 1.0).toDouble();
  }

  // Dinleyicileri tetiklemez (oynatma sırasında 10 sn'de bir çağrılır).
  void saveProgress(Channel c, Duration pos, Duration dur) {
    if (c.kind == Kind.live) return;
    final p = pos.inMilliseconds;
    final d = dur.inMilliseconds;
    watchProgress.removeWhere((e) => e['u'] == c.url);
    if (d > 0 && p >= 15000 && p < d * 0.95) {
      watchProgress.insert(0, {
        'u': c.url,
        'n': c.name,
        'l': c.logo,
        'g': c.group,
        'k': c.kind.index,
        'p': p,
        'd': d,
      });
      if (watchProgress.length > 30) watchProgress = watchProgress.sublist(0, 30);
    }
    _persistProgress();
  }

  void clearProgress(String url) {
    watchProgress.removeWhere((e) => e['u'] == url);
    _persistProgress();
    scheduleMicrotask(notifyListeners);
  }

  // Oynatıcıdan çıkınca listeleri (Devam et satırı) yenilemek için.
  void progressChanged() => scheduleMicrotask(notifyListeners);

  void _persistProgress() {
    final a = active;
    if (a == null) return;
    final key = 'rp_${_sc(a)}';
    final data = watchProgress.map((e) => jsonEncode(e)).toList();
    SharedPreferences.getInstance().then((p) => p.setStringList(key, data));
  }

  // Gizlenen kategorilerdeki içerikler "Kaldığın yerden devam et"te de görünmez.
  // En son izlenen 5 içerik (liste yeni → eski sıralı).
  List<Channel> continueItems(Kind k) => [
        for (final e in watchProgress)
          if (e['k'] == k.index &&
              resumeOf('${e['u']}') != null &&
              !categoryHidden(
                  k, '${e['g'] ?? ''}'.isEmpty ? 'Diğer' : '${e['g']}'))
            Channel('${e['n']}', '${e['u']}', e['l'] as String?,
                '${e['g'] ?? ''}', k)
      ].take(5).toList();

  void addRecent(String url) {
    // Profil kartında "Son İzlenen" için adı sakla.
    final pr = currentProfile;
    if (pr != null) {
      for (final c in channels) {
        if (c.url == url) {
          if (pr.lastWatched != c.name) {
            pr.lastWatched = c.name;
            _saveProfiles();
          }
          break;
        }
      }
    }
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