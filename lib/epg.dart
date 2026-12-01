part of 'main.dart';

class Programme {
  final String title;
  final DateTime start;
  final DateTime stop;
  final String desc;
  Programme(this.title, this.start, this.stop, [this.desc = '']);
}

String normName(String s) {
  var t = s.toLowerCase();
  const map = {
    'ı': 'i',
    'İ': 'i',
    'ş': 's',
    'ğ': 'g',
    'ü': 'u',
    'ö': 'o',
    'ç': 'c'
  };
  map.forEach((k, v) => t = t.replaceAll(k, v));
  t = t.replaceAll(RegExp(r'^\s*\|?[a-z]{2,3}\s*[|:\-]\s*'), '');
  t = t.replaceAll(RegExp(r'\b(hd|fhd|uhd|sd|4k|hevc|h265)\b'), '');
  return t.replaceAll(RegExp(r'[^a-z0-9]'), '');
}

String _unesc(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&#39;', "'");

int? _xmlTime(String s) {
  final m = RegExp(
          r'^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?\s*([+-]\d{4})?')
      .firstMatch(s.trim());
  if (m == null) return null;
  var t = DateTime.utc(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
    int.parse(m.group(4)!),
    int.parse(m.group(5)!),
    int.parse(m.group(6) ?? '0'),
  ).millisecondsSinceEpoch;
  final z = m.group(7);
  if (z != null) {
    final sign = z[0] == '-' ? -1 : 1;
    final h = int.parse(z.substring(1, 3));
    final mi = int.parse(z.substring(3, 5));
    t -= sign * (h * 60 + mi) * 60000;
  }
  return t;
}

// Kanal adındaki ülke ön eki (TR:, DE| ...) -> dil. Aynı isimli farklı ülke kanalları karışmasın.
const Map<String, String> _epgCcLang = {
  'tr': 'tr', 'de': 'de', 'at': 'de', 'ch': 'de', 'en': 'en', 'uk': 'en',
  'us': 'en', 'fr': 'fr', 'it': 'it', 'es': 'es', 'pt': 'pt', 'nl': 'nl',
  'ar': 'ar', 'ru': 'ru', 'pl': 'pl', 'ro': 'ro', 'az': 'az', 'gr': 'el',
  'bg': 'bg', 'rs': 'sr', 'hr': 'hr', 'al': 'sq', 'se': 'sv', 'no': 'no',
  'dk': 'da', 'fi': 'fi', 'ir': 'fa', 'kr': 'ko', 'jp': 'ja', 'cn': 'zh',
};

// Dili eşlemediğimiz ama ülke olduğunu bildiğimiz kodlar (ör. ATV.lv Letonya'nın ATV'si).
const Set<String> _epgOtherCc = {
  'lv', 'lt', 'ee', 'hu', 'cz', 'sk', 'si', 'ua', 'by', 'be', 'il', 'sa',
  'ae', 'eg', 'ma', 'dz', 'tn', 'ie', 'pk', 'in', 'th', 'vn', 'id', 'my',
  'sg', 'ph', 'br', 'mx', 'ca', 'au', 'nz', 'za', 'cy', 'mt', 'lu', 'is',
  'ge', 'am', 'kz', 'uz', 'mk', 'ba', 'me', 'md', 'xk', 'cl', 'co', 'pe',
};

bool _epgValidCc(String c) =>
    _epgCcLang.containsKey(c) || _epgOtherCc.contains(c);

/// "TR: TRT 1 FHD" -> "tr", "TRT 1" -> "" (ön ek yok / bilinmiyor).
String epgCcOf(String name) {
  final m = RegExp(r'^\s*\|?([A-Za-z]{2,3})\s*[|:\-]').firstMatch(name);
  final cc = m?.group(1)?.toLowerCase() ?? '';
  return _epgValidCc(cc) ? cc : '';
}

/// Önce kanal adındaki ön ek, yoksa grup adı ("TR ☀ ULUSAL" -> "tr").
String epgCcOfChannel(Channel c) {
  final a = epgCcOf(c.name);
  if (a.isNotEmpty) return a;
  final m = RegExp(r'^\s*\|?([A-Za-z]{2,3})(?![A-Za-z])').firstMatch(c.group);
  final g = m?.group(1)?.toLowerCase() ?? '';
  return _epgValidCc(g) ? g : '';
}

/// Boş / anlamsız / "program yok" türü yer tutucu başlıklar çizelgede görünmesin.
bool epgJunkTitle(String t) {
  final s = t.trim().toLowerCase();
  if (s.length < 2) return true;
  if (RegExp(r'^[\s\-_.…•*?!]+$').hasMatch(s)) return true;
  const bad = [
    'nav pieejama', 'programma nav', 'no information', 'no program',
    'no epg', 'not available', 'program yok', 'program bilgisi yok',
    'bilgi yok', 'yayın akışı yok', 'epg yok', 'keine information',
    'kein programm', 'sin información', 'pas de programme',
  ];
  for (final b in bad) {
    if (s.contains(b)) return true;
  }
  return false;
}

String _epgKey(String displayName, String id) {
  var cc = epgCcOf(displayName);
  if (cc.isEmpty) {
    final m = RegExp(r'\.([A-Za-z]{2})$').firstMatch(id.trim());
    final c = m?.group(1)?.toLowerCase() ?? '';
    if (_epgValidCc(c)) cc = c;
  }
  return '$cc|${normName(displayName)}';
}

List<String> _xmlPick(List<RegExpMatch> ms, List<String> prefs, bool strict) {
  String val(RegExpMatch m) => _unesc(m.group(2) ?? m.group(3) ?? '').trim();
  String lang(RegExpMatch m) =>
      (RegExp(r'lang="([^"]*)"').firstMatch(m.group(1) ?? '')?.group(1) ?? '')
          .toLowerCase();
  for (final p in prefs) {
    for (final m in ms) {
      final l = lang(m);
      if (l.isNotEmpty &&
          (l == p || l.startsWith('$p-') || l.startsWith('${p}_'))) {
        final v = val(m);
        if (v.isNotEmpty) return [v, l];
      }
    }
  }
  for (final m in ms) {
    if (lang(m).isEmpty) {
      final v = val(m);
      if (v.isNotEmpty) return [v, ''];
    }
  }
  if (!strict) {
    for (final m in ms) {
      final v = val(m);
      if (v.isNotEmpty) return [v, lang(m)];
    }
  }
  return ['', ''];
}

// XMLTV dosyasını ayrıştırır. Yalnızca yakın zamandaki programları tutar.
// args: [bytes, uygulama dili]. Başlık/açıklama, kanalın ülkesinin diline göre seçilir.
Map<String, List<List<Object>>> parseXmltv(List<Object> args) {
  final bytes = args[0] as Uint8List;
  final appLang = args[1] as String;
  final cachePath = args.length > 2 ? args[2] as String : '';
  final srcUrl = args.length > 3 ? args[3] as String : '';
  List<int> raw = bytes;
  if (raw.length > 2 && raw[0] == 0x1f && raw[1] == 0x8b) {
    raw = gzip.decode(raw);
  }
  final text = utf8.decode(raw, allowMalformed: true);
  final idToKey = <String, String>{};
  for (final m in RegExp(
          r'<channel\s+id="([^"]*)"[^>]*>\s*<display-name[^>]*>([^<]*)</display-name>')
      .allMatches(text)) {
    idToKey[m.group(1)!] = _epgKey(_unesc(m.group(2)!), m.group(1)!);
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  final from = now - 3 * 3600 * 1000;
  final to = now + 36 * 3600 * 1000;
  final out = <String, List<List<Object>>>{};
  final seen = <String>{};
  final attrRe = RegExp(r'(\w+)="([^"]*)"');
  final titleRe = RegExp(
      r'<title([^>]*)>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</title>',
      dotAll: true);
  final descRe = RegExp(
      r'<desc([^>]*)>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</desc>',
      dotAll: true);
  for (final m in RegExp(r'<programme\s+([^>]*)>(.*?)</programme>',
          dotAll: true)
      .allMatches(text)) {
    final attrs = {
      for (final a in attrRe.allMatches(m.group(1)!)) a.group(1)!: a.group(2)!
    };
    final s = _xmlTime(attrs['start'] ?? '');
    final e = _xmlTime(attrs['stop'] ?? '');
    if (s == null || e == null || e < from || s > to) continue;
    final chId = attrs['channel'] ?? '';
    final key = idToKey[chId] ?? _epgKey(chId, chId);
    final cc = key.substring(0, key.indexOf('|'));
    final chLang = _epgCcLang[cc];
    final prefs = <String>[if (chLang != null) chLang, appLang];
    final body = m.group(2) ?? '';
    final tp = _xmlPick(titleRe.allMatches(body).toList(), prefs, false);
    final title = tp[0];
    if (epgJunkTitle(title)) continue; // boş / anlamsız başlık görünmesin
    final dupKey = !seen.add('$key|$s|$e'); // aynı kanal+saat tekrarı
    final dupId = !seen.add('id:$chId|$s|$e');
    if (dupKey && dupId) continue;
    final desc =
        _xmlPick(descRe.allMatches(body).toList(), prefs, chLang != null)[0];
    final row = <Object>[title, s, e, desc, tp[1]];
    if (!dupKey) (out[key] ??= <List<Object>>[]).add(row);
    if (!dupId && chId.isNotEmpty) (out['id:$chId'] ??= <List<Object>>[]).add(row);
  }
  // Ayrıştırılmış rehberi diske yaz: uygulama kapanıp açılınca yeniden indirilmesin.
  if (cachePath.isNotEmpty) {
    try {
      final tmp = File('$cachePath.tmp');
      tmp.writeAsStringSync(
          '${jsonEncode({'u': srcUrl, 'at': DateTime.now().millisecondsSinceEpoch, 'l': appLang, 'v': 2})}\n${jsonEncode(out)}');
      tmp.renameSync(cachePath);
    } catch (_) {}
  }
  return out;
}

/// Diskteki ayrıştırılmış rehberi okur. args: [yol, adres, dil]. Uyuşmazsa null.
Map<String, Object>? readXmltvCache(List<Object> args) {
  try {
    final f = File(args[0] as String);
    if (!f.existsSync()) return null;
    final text = f.readAsStringSync();
    final nl = text.indexOf('\n');
    if (nl < 0) return null;
    final head = jsonDecode(text.substring(0, nl)) as Map<String, dynamic>;
    if (head['u'] != args[1] || head['l'] != args[2] || head['v'] != 2) {
      return null; // eski sürüm önbelleği kanal kimliği içermez
    }
    final raw = jsonDecode(text.substring(nl + 1)) as Map<String, dynamic>;
    final out = <String, List<List<Object>>>{};
    raw.forEach((k, v) {
      out[k] = [
        for (final r in (v as List)) (r as List).cast<Object>().toList()
      ];
    });
    return <String, Object>{'at': (head['at'] as num).toInt(), 'data': out};
  } catch (_) {
    return null;
  }
}

class _NotXtream implements Exception {}

/// get_live_streams yanıtından stream_id -> epg_channel_id eşlemesi çıkarır (isolate).
Map<String, String> parseXtEpgIds(Uint8List bytes) {
  final j = jsonDecode(utf8.decode(bytes, allowMalformed: true));
  final out = <String, String>{};
  if (j is! List) return out;
  for (final e in j) {
    if (e is! Map) continue;
    final eid = '${e['epg_channel_id'] ?? ''}'.trim();
    if (eid.isEmpty || eid == 'null') continue;
    out['${e['stream_id']}'] = eid;
  }
  return out;
}

class EpgService {
  static final Map<String, List<Programme>> _cache = {};
  static final Map<String, DateTime> _cacheAt = {};
  static Map<String, List<List<Object>>>? _xmltv;
  static String? _xmltvUrl;
  static DateTime? _xmltvAt;
  static Future<void>? _loading;

  static void reset() {
    _badHosts.clear();
    _cache.clear();
    _cacheAt.clear();
    _xmltv = null;
    _xmltvUrl = null;
    _xmltvAt = null;
    _xtIds = null;
    _xtIdsFor = null;
    _inflight.clear();
    _chLoaded = true; // diskteki eski kanal kayıtları geri yüklenmesin
    _saveT?.cancel();
    _deleteChFile();
  }

  // ---- Diskte saklanan kanal bazlı program listesi (Xtream gibi tek tek sorulan kaynaklar için)
  static bool _chLoaded = false;
  static Timer? _saveT;

  static Future<File> _chFile() async {
    final d = await getApplicationSupportDirectory();
    return File('${d.path}/epg_ch.json');
  }

  static Future<void> _deleteChFile() async {
    try {
      final f = await _chFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> _loadCh() async {
    if (_chLoaded) return;
    _chLoaded = true;
    try {
      final f = await _chFile();
      if (!await f.exists()) return;
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final now = DateTime.now();
      m.forEach((url, v) {
        final at = DateTime.fromMillisecondsSinceEpoch((v['at'] as num).toInt());
        if (now.difference(at).inMinutes >= 45) return;
        final list = <Programme>[
          for (final r in (v['p'] as List))
            Programme(
                r[0] as String,
                DateTime.fromMillisecondsSinceEpoch((r[1] as num).toInt()),
                DateTime.fromMillisecondsSinceEpoch((r[2] as num).toInt()),
                r[3] as String)
        ];
        _cache.putIfAbsent(url, () => list);
        _cacheAt.putIfAbsent(url, () => at);
      });
    } catch (_) {}
  }

  static void _scheduleSave() {
    _saveT?.cancel();
    _saveT = Timer(const Duration(seconds: 8), () async {
      try {
        final keys = _cache.keys
            .where((k) => (_cache[k]?.isNotEmpty ?? false) && _cacheAt[k] != null)
            .toList()
          ..sort((a, b) => _cacheAt[b]!.compareTo(_cacheAt[a]!));
        final out = <String, Object>{};
        for (final k in keys.take(300)) {
          out[k] = {
            'at': _cacheAt[k]!.millisecondsSinceEpoch,
            'p': [
              for (final p in _cache[k]!)
                [
                  p.title,
                  p.start.millisecondsSinceEpoch,
                  p.stop.millisecondsSinceEpoch,
                  p.desc.length > 400 ? p.desc.substring(0, 400) : p.desc
                ]
            ],
          };
        }
        final f = await _chFile();
        final tmp = File('${f.path}.tmp');
        await tmp.writeAsString(jsonEncode(out));
        await tmp.rename(f.path);
      } catch (_) {}
    });
  }

  // Kayıt hâlâ kullanılabilir mi? Şu an yayında bir program içermeli ve çok eski olmamalı.
  static bool _usable(List<Programme> hit, DateTime at) {
    final now = DateTime.now();
    final age = now.difference(at);
    if (hit.isEmpty) return age.inMinutes < 1; // geçici hata kalıcı "bilgi yok" olmasın
    if (age.inMinutes >= 45) return false;
    return hit.any((p) => !p.start.isAfter(now) && p.stop.isAfter(now));
  }

  static final Map<String, Future<List<Programme>>> _inflight = {};

  static Future<List<Programme>> forChannel(Channel c) {
    if (!_chLoaded) return _loadCh().then((_) => forChannel(c));
    final hit = _cache[c.url];
    final at = _cacheAt[c.url];
    if (hit != null && at != null && _usable(hit, at)) {
      return Future.value(hit);
    }
    // Aynı kanal için satır ve sağ panel aynı isteği paylaşır.
    return _inflight[c.url] ??= _forChannelNet(c).whenComplete(() {
      _inflight.remove(c.url);
    });
  }

  static Future<List<Programme>> _forChannelNet(Channel c) async {
    List<Programme> out = [];
    try {
      out = await _fetch(c);
    } catch (_) {}
    out.removeWhere((p) => epgJunkTitle(p.title));
    out.sort((a, b) => a.start.compareTo(b.start));
    _cache[c.url] = out;
    _cacheAt[c.url] = DateTime.now();
    if (out.isNotEmpty) _scheduleSave();
    return out;
  }

  static Future<List<Programme>> _fetch(Channel c) async {
    final a = app.active;
    if (a != null && a.type == 'xtream') {
      final id = RegExp(r'/(\d+)(?:\.\w+)?(?:\?.*)?$').firstMatch(c.url)?.group(1);
      if (id != null) {
        // Kısa EPG hata verirse (boş/HTML yanıt, zaman aşımı) XMLTV yedeğine geç.
        try {
          final l = await _xtream(a, id);
          if (l.isNotEmpty) return l;
        } catch (_) {}
        // Panelin kendi kanal kimliği (epg_channel_id) ile XMLTV'den ara.
        try {
          final l = await _xtreamViaXmltvId(a, id);
          if (l.isNotEmpty) return l;
        } catch (_) {}
      }
    }
    if (c.url.startsWith('http://127.0.0.1:${StalkerProxy.port}/')) {
      final l = await _stalker(c);
      if (l.isNotEmpty) return l;
    }
    // Elle girilmiş XMLTV adresi varsa önce o.
    final manual = app.s('epg_url').trim();
    if (manual.isNotEmpty) {
      final l = await _fromXmltv(c, manual);
      if (l.isNotEmpty) return l;
    }
    // M3U'da bile adres Xtream tarzıysa (host/user/pass/id) doğrudan sor.
    final x = await _xtreamFromUrl(c);
    if (x != null && x.isNotEmpty) return x; // boşsa XMLTV yedeğine geç
    // Aksi hâlde listeden XMLTV adresini kendisi bulur (elle girmek gerekmez).
    final xu = _autoXmltvUrl(c);
    if (xu != null && xu != manual) return _fromXmltv(c, xu);
    return [];
  }

  static final RegExp _xtUrl = RegExp(
      r'^(https?://[^/]+)/(?:live/|movie/|series/)?([^/]+)/([^/]+)/(\d+)(?:\.\w+)?(?:\?.*)?$');
  static final Set<String> _badHosts = {};

  // null = bu adres Xtream tarzı değil / sunucu Xtream API'si vermiyor.
  static Future<List<Programme>?> _xtreamFromUrl(Channel c) async {
    final m = _xtUrl.firstMatch(c.url);
    if (m == null) return null;
    final host = m.group(1)!;
    if (_badHosts.contains(host)) return null;
    try {
      return await _xtreamRaw(host, Uri.decodeComponent(m.group(2)!),
          Uri.decodeComponent(m.group(3)!), m.group(4)!,
          strict: true);
    } catch (err) {
      // Zaman aşımı / ağ hatası geçici: ana makineyi kalıcı kara listeye alma.
      if (err is _NotXtream || err is FormatException) _badHosts.add(host);
      return null;
    }
  }

  // XMLTV adresini sırayla dener: M3U başlığındaki url-tvg, get.php'den
  // türetilen xmltv.php, kanal adresinden çıkarılan Xtream bilgileri.
  static String? _autoXmltvUrl(Channel c) {
    final a = app.active;
    if (a != null) {
      final h = app.s('epgh_${a.id}').trim();
      if (h.isNotEmpty) return h;
      // Xtream hesabı: kısa EPG boş dönse bile panelin xmltv.php'si çoğunlukla dolu.
      if (a.type == 'xtream' && a.user.trim().isNotEmpty) {
        return '${a.baseUrl}/xmltv.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
      }
      final u = Uri.tryParse(a.url);
      if (u != null && u.path.contains('get.php')) {
        final user = u.queryParameters['username'];
        final pass = u.queryParameters['password'];
        if (user != null && pass != null && u.host.isNotEmpty) {
          return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}/xmltv.php?username=${Uri.encodeComponent(user)}&password=${Uri.encodeComponent(pass)}';
        }
      }
    }
    final m = _xtUrl.firstMatch(c.url);
    if (m != null) {
      return '${m.group(1)}/xmltv.php?username=${m.group(2)}&password=${m.group(3)}';
    }
    return null;
  }

  static String _b64(String s) {
    try {
      return utf8.decode(base64.decode(base64.normalize(s)));
    } catch (_) {
      return s;
    }
  }

  static Future<List<Programme>> _xtream(Account a, String id) =>
      _xtreamRaw(a.baseUrl, a.user.trim(), a.pass.trim(), id);

  static Future<List<Programme>> _xtreamRaw(
      String base, String user, String pass, String id,
      {bool strict = false}) async {
    final url =
        '$base/player_api.php?username=${Uri.encodeComponent(user)}&password=${Uri.encodeComponent(pass)}&action=get_short_epg&stream_id=$id&limit=12';
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    final list = j is Map ? j['epg_listings'] : null;
    if (list is! List) {
      if (strict) throw _NotXtream();
      return [];
    }
    final out = <Programme>[];
    for (final e in list) {
      if (e is! Map) continue;
      final s = int.tryParse('${e['start_timestamp']}');
      final t = int.tryParse('${e['stop_timestamp']}');
      if (s == null || t == null) continue;
      out.add(Programme(
        _b64('${e['title']}'),
        DateTime.fromMillisecondsSinceEpoch(s * 1000),
        DateTime.fromMillisecondsSinceEpoch(t * 1000),
        _b64('${e['description'] ?? ''}'),
      ));
    }
    return out;
  }

  // Xtream: stream_id -> epg_channel_id eşlemesi (get_live_streams'ten, bir kez).
  static Map<String, String>? _xtIds;
  static String? _xtIdsFor;
  static Future<void>? _xtIdsLoading;

  static Future<void> _loadXtIds(Account a) async {
    final key = '${a.id}|${a.baseUrl}|${a.user}';
    if (_xtIds != null && _xtIdsFor == key) return;
    final bytes = await XtreamApi(a).raw('get_live_streams');
    _xtIds = await compute(parseXtEpgIds, bytes);
    _xtIdsFor = key;
  }

  static Future<List<Programme>> _xtreamViaXmltvId(Account a, String id) async {
    _xtIdsLoading ??= _loadXtIds(a).whenComplete(() => _xtIdsLoading = null);
    await _xtIdsLoading;
    final epgId = _xtIds?[id] ?? '';
    if (epgId.isEmpty) return [];
    final url =
        '${a.baseUrl}/xmltv.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
    final stale = _xmltv == null ||
        _xmltvUrl != url ||
        _xmltvAt == null ||
        DateTime.now().difference(_xmltvAt!).inHours >= 6;
    if (stale) {
      _loading ??= _loadXmltv(url).whenComplete(() => _loading = null);
      await _loading;
    }
    final l = _xmltv?['id:$epgId'];
    if (l == null) return [];
    return [
      for (final r in l)
        Programme(
          r[0] as String,
          DateTime.fromMillisecondsSinceEpoch(r[1] as int),
          DateTime.fromMillisecondsSinceEpoch(r[2] as int),
          r.length > 3 ? r[3] as String : '',
        )
    ];
  }

  static Future<List<Programme>> _stalker(Channel c) async {
    final cl = StalkerProxy.client;
    if (cl == null || cl._api == null) return [];
    final cmd = Uri.decodeQueryComponent(c.url.split('?c=').last);
    final ids = RegExp(r'\d+').allMatches(cmd).toList();
    if (ids.isEmpty) return [];
    final js = await cl._call(cl._api!, {
      'type': 'itv',
      'action': 'get_short_epg',
      'ch_id': ids.last.group(0)!,
      'size': '10',
    });
    final list =
        js is List ? js : (js is Map && js['data'] is List ? js['data'] : null);
    if (list is! List) return [];
    final out = <Programme>[];
    for (final e in list) {
      if (e is! Map) continue;
      final s = int.tryParse('${e['start_timestamp'] ?? e['start']}');
      final t = int.tryParse('${e['stop_timestamp'] ?? e['end']}');
      if (s == null || t == null) continue;
      out.add(Programme(
        '${e['name'] ?? ''}',
        DateTime.fromMillisecondsSinceEpoch(s * 1000),
        DateTime.fromMillisecondsSinceEpoch(t * 1000),
        '${e['descr'] ?? e['description'] ?? ''}',
      ));
    }
    return out;
  }

  static Future<File> _xmltvFile() async {
    final d = await getApplicationSupportDirectory();
    return File('${d.path}/epg_xmltv.json');
  }

  static bool _bgBusy = false;
  // Oynatıcı açıkken büyük XMLTV indirme/ayrıştırma yapılmaz (kasmayı önler).
  static bool playerActive = false;

  // Eldeki (bayat) veriyle hemen cevap verip yenisini arkada indirir.
  static void _refreshXmltv(String url) {
    if (_bgBusy || playerActive) return;
    _bgBusy = true;
    _downloadXmltv(url).catchError((_) {}).whenComplete(() => _bgBusy = false);
  }

  static Future<void> _loadXmltv(String url) async {
    // Bellekte aynı adresin verisi var ama bayat: onu kullan, yenisi arkada insin.
    if (_xmltv != null &&
        _xmltvUrl == url &&
        _xmltvAt != null &&
        DateTime.now().difference(_xmltvAt!).inHours < 24) {
      _refreshXmltv(url);
      return;
    }
    // Diskteki kopya: uygulama yeniden açıldığında tekrar indirme / ayrıştırma yok.
    try {
      final f = await _xmltvFile();
      if (await f.exists()) {
        final r = await compute(
            readXmltvCache, <Object>[f.path, url, isEn ? 'en' : 'tr']);
        if (r != null) {
          final at = DateTime.fromMillisecondsSinceEpoch(r['at'] as int);
          if (DateTime.now().difference(at).inHours < 24) {
            _xmltv = r['data'] as Map<String, List<List<Object>>>;
            _xmltvUrl = url;
            _xmltvAt = at;
            if (DateTime.now().difference(at).inHours >= 3) _refreshXmltv(url);
            return;
          }
        }
      }
    } catch (_) {}
    if (playerActive) return;
    await _downloadXmltv(url);
  }

  static Future<void> _downloadXmltv(String url) async {
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 150));
    if (res.statusCode != 200) return;
    if (res.bodyBytes.length > 90 * 1024 * 1024) return;
    String path = '';
    try {
      path = (await _xmltvFile()).path;
    } catch (_) {}
    _xmltv = await compute(parseXmltv,
        <Object>[res.bodyBytes, isEn ? 'en' : 'tr', path, url]);
    _xmltvUrl = url;
    _xmltvAt = DateTime.now();
  }

  /// Liste açılır açılmaz rehberi arkada hazırlar (diskten ya da indirerek).
  static Future<void> warmUp() async {
    try {
      final manual = app.s('epg_url').trim();
      String? url = manual.isNotEmpty ? manual : null;
      if (url == null) {
        var n = 0;
        for (final c in app.channels) {
          final u = _autoXmltvUrl(c);
          if (u != null) {
            url = u;
            break;
          }
          if (++n > 60) break;
        }
      }
      if (url == null) return;
      final u = url;
      _loading ??= _loadXmltv(u).whenComplete(() => _loading = null);
      await _loading;
    } catch (_) {}
  }

  static Future<List<Programme>> _fromXmltv(Channel c, String url) async {
    final stale = _xmltv == null ||
        _xmltvUrl != url ||
        _xmltvAt == null ||
        DateTime.now().difference(_xmltvAt!).inHours >= 6;
    if (stale) {
      _loading ??= _loadXmltv(url).whenComplete(() => _loading = null);
      await _loading;
    }
    final x = _xmltv;
    if (x == null) return [];
    final n = normName(c.name);
    final cc = epgCcOfChannel(c);
    List<List<Object>>? l = x['$cc|$n'];
    if (l == null && cc.isNotEmpty) l = x['|$n']; // XMLTV'de ülke eki yok
    if (l == null && cc.isEmpty) {
      // Kanalın ülkesi bilinmiyor: tek varyant varsa onu, çoksa uygulama dilindekini kullan.
      final prefer = isEn ? 'en' : 'tr';
      List<List<Object>>? only;
      var cnt = 0;
      for (final k in x.keys) {
        if (k.endsWith('|$n')) {
          only = x[k];
          cnt++;
        }
      }
      if (cnt == 1) {
        l = only;
      } else if (cnt > 1) {
        l = x['$prefer|$n'];
      }
    }
    if (l == null) return [];
    // Kanalın dili belliyse, başlığı açıkça başka dilde işaretli programları ele.
    final chLang = _epgCcLang[cc];
    if (chLang != null) {
      l = [
        for (final r in l)
          if (r.length < 5 ||
              (r[4] as String).isEmpty ||
              (r[4] as String).toLowerCase().startsWith(chLang))
            r
      ];
    }
    return [
      for (final r in l)
        Programme(
          r[0] as String,
          DateTime.fromMillisecondsSinceEpoch(r[1] as int),
          DateTime.fromMillisecondsSinceEpoch(r[2] as int),
          r.length > 3 ? r[3] as String : '',
        )
    ];
  }
}

Future<void> epgSourceDialog(BuildContext context) async {
  final ctrl = TextEditingController(text: app.s('epg_url'));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('EPG kaynağı (XMLTV)'),
      content: TextField(
        controller: ctrl,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          hintText: 'http://.../epg.xml veya .xml.gz',
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet')),
      ],
    ),
  );
  if (ok == true) {
    await app.setS('epg_url', ctrl.text.trim());
    EpgService.reset();
  }
}

Future<void> showEpgSheet(BuildContext context, Channel c) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.black,
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.7,
        child: _EpgSheet(channel: c),
      ),
    ),
  );
}

class _EpgSheet extends StatefulWidget {
  final Channel channel;
  const _EpgSheet({required this.channel});
  @override
  State<_EpgSheet> createState() => _EpgSheetState();
}

class _EpgSheetState extends State<_EpgSheet> {
  late Future<List<Programme>> _f = EpgService.forChannel(widget.channel);
  ScrollController? _ctrl;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  String _t(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  void _reload() {
    EpgService.reset();
    setState(() => _f = EpgService.forChannel(widget.channel));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Yayın akışı • ${widget.channel.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: tr('Yenile'),
                onPressed: _reload,
              ),
              IconButton(
                icon: const Icon(Icons.link),
                tooltip: tr('EPG kaynağı'),
                onPressed: () async {
                  await epgSourceDialog(context);
                  _reload();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Programme>>(
            future: _f,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final l = s.data ?? [];
              if (l.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Bu kanal için yayın akışı bulunamadı.\nXtream ve Stalker hesaplarında otomatik gelir. M3U için sağ üstteki bağlantı simgesinden XMLTV (EPG) adresi ekleyebilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, height: 1.4),
                    ),
                  ),
                );
              }
              final now = DateTime.now();
              // Kumanda ile gezilebilsin: her satır odaklanabilir, liste şimdiki programdan açılır.
              var curIdx = l.indexWhere(
                  (p) => !p.start.isAfter(now) && p.stop.isAfter(now));
              if (curIdx < 0) curIdx = 0;
              _ctrl ??= ScrollController(
                  initialScrollOffset: (curIdx > 0 ? curIdx - 1 : 0) * 66.0);
              return ListView.builder(
                controller: _ctrl,
                itemCount: l.length,
                itemBuilder: (context, i) {
                  final p = l[i];
                  final cur = !p.start.isAfter(now) && p.stop.isAfter(now);
                  final total = p.stop.difference(p.start).inSeconds;
                  final done = now.difference(p.start).inSeconds;
                  return ListTile(
                    autofocus: i == curIdx,
                    onTap: () {},
                    focusColor: const Color(0x66FFC107),
                    selected: cur,
                    selectedColor: Colors.white,
                    selectedTileColor: const Color(0x22FFFFFF),
                    leading: Text('${_t(p.start)}\n${_t(p.stop)}',
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white70)),
                    title: Text(p.title),
                    subtitle: cur && total > 0
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: LinearProgressIndicator(
                              value: (done / total).clamp(0.0, 1.0).toDouble(),
                              color: Colors.white,
                              backgroundColor: Colors.white24,
                            ),
                          )
                        : null,
                    trailing: cur
                        ? const Text('ŞİMDİ',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold))
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
