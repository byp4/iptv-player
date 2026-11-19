part of 'main.dart';


String? resolveAutoXmltvUrl(Account? a, {String? m3uContent}) {
  if (a == null) return null;
  if (a.type == 'xtream') {
    return '${a.baseUrl}/xmltv.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
  }
  if (a.type == 'm3u' && a.url.isNotEmpty && !a.url.startsWith('file://')) {
    try {
      final uri = Uri.parse(a.url.trim());
      final u = uri.queryParameters['username'];
      final p = uri.queryParameters['password'];
      if (u != null && u.isNotEmpty && p != null && p.isNotEmpty) {
        final portPart = uri.hasPort ? ':${uri.port}' : '';
        return '${uri.scheme}://${uri.host}$portPart/xmltv.php?username=${Uri.encodeComponent(u)}&password=${Uri.encodeComponent(p)}';
      }
    } catch (_) {}
  }
  if (m3uContent != null && m3uContent.isNotEmpty) {
    final m = RegExp(r'(?:url-tvg|x-tvg-url)="([^"]+)"', caseSensitive: false)
        .firstMatch(m3uContent);
    if (m != null && m.group(1)!.trim().isNotEmpty) {
      return m.group(1)!.trim();
    }
  }
  return null;
}

class Programme {
  final String title;
  final DateTime start;
  final DateTime stop;
  Programme(this.title, this.start, this.stop);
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

// XMLTV dosyasını ayrıştırır. Yalnızca yakın zamandaki programları tutar.
Map<String, List<List<Object>>> parseXmltv(Uint8List bytes) {
  List<int> raw = bytes;
  if (raw.length > 2 && raw[0] == 0x1f && raw[1] == 0x8b) {
    raw = gzip.decode(raw);
  }
  final text = utf8.decode(raw, allowMalformed: true);
  final idToName = <String, String>{};
  for (final m in RegExp(
          r'<channel\s+id="([^"]*)"[^>]*>\s*<display-name[^>]*>([^<]*)</display-name>')
      .allMatches(text)) {
    idToName[m.group(1)!] = normName(_unesc(m.group(2)!));
  }
  final now = DateTime.now().millisecondsSinceEpoch;
  final from = now - 3 * 3600 * 1000;
  final to = now + 36 * 3600 * 1000;
  final out = <String, List<List<Object>>>{};
  final attrRe = RegExp(r'(\w+)="([^"]*)"');
  for (final m in RegExp(
          r'<programme\s+([^>]*)>\s*<title[^>]*>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</title>')
      .allMatches(text)) {
    final attrs = {
      for (final a in attrRe.allMatches(m.group(1)!)) a.group(1)!: a.group(2)!
    };
    final s = _xmlTime(attrs['start'] ?? '');
    final e = _xmlTime(attrs['stop'] ?? '');
    if (s == null || e == null || e < from || s > to) continue;
    final chId = attrs['channel'] ?? '';
    final key = idToName[chId] ?? normName(chId);
    final title = _unesc(m.group(2) ?? m.group(3) ?? '').trim();
    (out[key] ??= <List<Object>>[]).add(<Object>[title, s, e]);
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
    _cache.clear();
    _cacheAt.clear();
    _xmltv = null;
    _xmltvUrl = null;
    _xmltvAt = null;
  }

  static Future<List<Programme>> forChannel(Channel c) async {
    final hit = _cache[c.url];
    final at = _cacheAt[c.url];
    if (hit != null &&
        at != null &&
        DateTime.now().difference(at).inMinutes < 10) {
      return hit;
    }
    List<Programme> out = [];
    try {
      out = await _fetch(c);
    } catch (_) {}
    out.sort((a, b) => a.start.compareTo(b.start));
    _cache[c.url] = out;
    _cacheAt[c.url] = DateTime.now();
    return out;
  }

  static Future<List<Programme>> _fetch(Channel c) async {
    final a = app.active;
    if (a != null && a.type == 'xtream') {
      final id = RegExp(r'/(\d+)(?:\.\w+)?(?:\?.*)?$').firstMatch(c.url)?.group(1);
      if (id != null) {
        final l = await _xtream(a, id);
        if (l.isNotEmpty) return l;
      }
    }
    if (c.url.startsWith('http://127.0.0.1:${StalkerProxy.port}/')) {
      final l = await _stalker(c);
      if (l.isNotEmpty) return l;
    }
    final x = app.s('epg_url').trim();
    if (x.isNotEmpty) return _fromXmltv(c, x);
    final autoXml = resolveAutoXmltvUrl(a);
    if (autoXml != null && autoXml.isNotEmpty) {
      return _fromXmltv(c, autoXml);
    }
    return [];
  }

  static String _b64(String s) {
    try {
      return utf8.decode(base64.decode(base64.normalize(s)));
    } catch (_) {
      return s;
    }
  }

  static Future<List<Programme>> _xtream(Account a, String id) async {
    final url =
        '${a.baseUrl}/player_api.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}&action=get_short_epg&stream_id=$id&limit=12';
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    final list = j is Map ? j['epg_listings'] : null;
    if (list is! List) return [];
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
      ));
    }
    return out;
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
      ));
    }
    return out;
  }

  static Future<void> _loadXmltv(String url) async {
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 150));
    if (res.statusCode != 200) return;
    if (res.bodyBytes.length > 90 * 1024 * 1024) return;
    _xmltv = await compute(parseXmltv, res.bodyBytes);
    _xmltvUrl = url;
    _xmltvAt = DateTime.now();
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
    final l = _xmltv?[normName(c.name)];
    if (l == null) return [];
    return [
      for (final r in l)
        Programme(
          r[0] as String,
          DateTime.fromMillisecondsSinceEpoch(r[1] as int),
          DateTime.fromMillisecondsSinceEpoch(r[2] as int),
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
    backgroundColor: const Color(0xFF14122B),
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
              return ListView.builder(
                itemCount: l.length,
                itemBuilder: (context, i) {
                  final p = l[i];
                  final cur = !p.start.isAfter(now) && p.stop.isAfter(now);
                  final total = p.stop.difference(p.start).inSeconds;
                  final done = now.difference(p.start).inSeconds;
                  return ListTile(
                    selected: cur,
                    selectedTileColor: const Color(0x336C63FF),
                    leading: Text('${_t(p.start)}\n${_t(p.stop)}',
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white70)),
                    title: Text(p.title),
                    subtitle: cur && total > 0
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: LinearProgressIndicator(
                              value: (done / total).clamp(0.0, 1.0).toDouble(),
                            ),
                          )
                        : null,
                    trailing: cur
                        ? const Text('ŞİMDİ',
                            style: TextStyle(
                                color: kAccent, fontWeight: FontWeight.bold))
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
