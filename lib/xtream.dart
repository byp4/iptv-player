part of 'main.dart';

dynamic decodeJsonBytes(Uint8List b) =>
    jsonDecode(utf8.decode(b, allowMalformed: true));

double _numOf(dynamic v) => double.tryParse('${v ?? ''}') ?? 0;

// Liste kaydındaki puan: "rating" yoksa 5'lik "rating_5based" 10'luğa çevrilir.
double _listRate(Map e) {
  final v = _numOf(e['rating']);
  if (v > 0) return v;
  final f = _numOf(e['rating_5based']);
  return f > 0 ? f * 2 : 0;
}
String _epgIdOf(Map e) {
  final v = '${e['epg_channel_id'] ?? ''}'.trim();
  return v == 'null' ? '' : v;
}

int _intOf(dynamic v) => int.tryParse('${v ?? ''}') ?? 0;

// Ayrı isolate'ta çalışır: JSON'u çözer ve Channel listesine çevirir.
List<Channel> parseXtreamItems(Map<String, dynamic> a) {
  final j = decodeJsonBytes(a['bytes'] as Uint8List);
  final cats = (a['cats'] as Map).cast<String, String>();
  final kind = a['kind'] as String;
  final base = a['base'] as String;
  final user = a['user'] as String;
  final pass = a['pass'] as String;
  final ext = a['ext'] as String;
  final out = <Channel>[];
  if (j is! List) return out;
  for (final e in j) {
    if (e is! Map) continue;
    final name = '${e['name'] ?? ''}'.trim();
    if (name.isEmpty) continue;
    final group = cats['${e['category_id']}'] ?? '';
    if (kind == 'live') {
      final id = '${e['stream_id']}';
      final ic = '${e['stream_icon'] ?? ''}';
      out.add(Channel(name, '$base/live/$user/$pass/$id.$ext',
          ic.startsWith('http') ? ic : null, group, Kind.live,
          id: id,
          added: _intOf(e['added']),
          tvgId: _epgIdOf(e)));
    } else if (kind == 'movie') {
      final id = '${e['stream_id']}';
      final cext = '${e['container_extension'] ?? 'mp4'}';
      final ic = '${e['stream_icon'] ?? ''}';
      out.add(Channel(name, '$base/movie/$user/$pass/$id.$cext',
          ic.startsWith('http') ? ic : null, group, Kind.movie,
          id: id, rating: _listRate(e), added: _intOf(e['added'])));
    } else {
      final id = '${e['series_id']}';
      final ic = '${e['cover'] ?? ''}';
      out.add(Channel(name, 'series://$id', ic.startsWith('http') ? ic : null,
          group, Kind.series,
          id: id,
          rating: _listRate(e),
          added: _intOf(e['last_modified'])));
    }
  }
  return out;
}

class XtreamApi {
  final Account a;
  XtreamApi(this.a);

  Uri _uri(String action, [Map<String, String>? q]) =>
      Uri.parse('${a.baseUrl}/player_api.php').replace(queryParameters: {
        'username': a.user.trim(),
        'password': a.pass.trim(),
        'action': action,
        ...?q,
      });

  Future<Uint8List> raw(String action, [Map<String, String>? q]) async {
    final res = await http.get(_uri(action, q),
        headers: {'User-Agent': 'Mozilla/5.0'}).timeout(
      const Duration(seconds: 150),
    );
    if (res.statusCode != 200) {
      throw Exception('Sunucu hatası: ${res.statusCode}');
    }
    return res.bodyBytes;
  }

  Future<dynamic> json(String action, [Map<String, String>? q]) async {
    final b = await raw(action, q);
    return compute(decodeJsonBytes, b);
  }

  Future<List<Channel>> fetch(
      Kind k, String ext, void Function(double) step) async {
    step(0.05);
    final catAction = k == Kind.live
        ? 'get_live_categories'
        : (k == Kind.movie ? 'get_vod_categories' : 'get_series_categories');
    final listAction = k == Kind.live
        ? 'get_live_streams'
        : (k == Kind.movie ? 'get_vod_streams' : 'get_series');
    final cj = await json(catAction);
    final cats = <String, String>{};
    if (cj is List) {
      for (final e in cj) {
        if (e is Map) cats['${e['category_id']}'] = '${e['category_name']}';
      }
    }
    step(0.2);
    final bytes = await raw(listAction);
    step(0.65);
    final list = await compute(parseXtreamItems, <String, dynamic>{
      'bytes': bytes,
      'cats': cats,
      'kind': k == Kind.live ? 'live' : (k == Kind.movie ? 'movie' : 'series'),
      'base': a.baseUrl,
      'user': a.user.trim(),
      'pass': a.pass.trim(),
      'ext': ext,
    });
    step(1);
    return list;
  }

  Future<Map<String, dynamic>> vodInfo(String id) async {
    final j = await json('get_vod_info', {'vod_id': id});
    final info = j is Map ? j['info'] : null;
    return info is Map ? info.cast<String, dynamic>() : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> seriesInfo(String id) async {
    final j = await json('get_series_info', {'series_id': id});
    return j is Map ? j.cast<String, dynamic>() : <String, dynamic>{};
  }
}
