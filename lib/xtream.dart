part of 'main.dart';

// ---- Panel isteklerinde User-Agent ----------------------------------------------
// Bazı paneller "Mozilla/5.0" gibi sade kimlikleri ya da Dart'ın varsayılanını
// sessizce reddeder (bağlantıyı kapatır); TiviMate vb. uygulamalar ise geçer.
// Bağlantı koparsa bilinen IPTV istemci kimlikleriyle sırayla yeniden denenir;
// işe yarayan kimlik o sunucu için hatırlanır.
final Map<String, String> _panelUaOk = {};

const List<String> _kPanelUas = [
  'Mozilla/5.0',
  'VLC/3.0.20 LibVLC/3.0.20',
  'IPTVSmartersPro',
  'okhttp/4.12.0',
  'TiviMate/5.0.4 (Android 12)',
  'Lavf/60.3.100',
  'Dalvik/2.1.0 (Linux; U; Android 13; MIBOX4 Build/TP1A.220624.014)',
  'Kodi/20.2 (Linux; Android 13) Android/13 Sys_CPU/aarch64 App_Bitness/32',
  'OTT Navigator/1.7.0.0',
  'Perfect Player IPTV/1.6.0',
  'XCIPTV/6.0',
  'GSE SMART IPTV/7.8',
  'IPTV Smarters Pro',
  'ExoPlayerLib/2.18.7',
  'Mozilla/5.0 (Linux; Android 13; Mi Box) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
  'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1',
  'curl/8.4.0',
];

String? _userUa() {
  switch (app.s('ua', 'default')) {
    case 'vlc':
      return 'VLC/3.0.20 LibVLC/3.0.20';
    case 'chrome':
      return 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36';
    case 'exo':
      return 'ExoPlayerLib/2.18.7';
  }
  return null;
}

/// Uzun indirmelerde (tek deneme) kullanılacak başlık: hatırlanan ya da ilk aday.
Map<String, String> panelHeaders(String url) {
  final host = Uri.tryParse(url)?.host ?? '';
  return {'User-Agent': _panelUaOk[host] ?? _userUa() ?? _kPanelUas.first};
}

bool _isConnDrop(Object e) {
  if (e is TimeoutException) return false;
  final s = e.toString().toLowerCase();
  if (s.contains('failed host lookup') ||
      s.contains('no address associated') ||
      s.contains('connection refused') ||
      s.contains('network is unreachable') ||
      s.contains('no route to host') ||
      s.contains('certificate') ||
      s.contains('handshake')) {
    return false;
  }
  return e is SocketException || e is HttpException || e is http.ClientException;
}

/// [run] her denemede o denemenin User-Agent'ı ile çağrılır. Yalnızca bağlantı
/// kopması / sıfırlanması durumunda sıradaki kimlik denenir.
Future<T> withPanelUa<T>(String url, Future<T> Function(String ua) run) async {
  final host = Uri.tryParse(url)?.host ?? '';
  final ok = _panelUaOk[host];
  final user = _userUa();
  final order = <String>[
    if (ok != null) ok,
    if (user != null && user != ok) user,
    for (final u in _kPanelUas)
      if (u != ok && u != user) u,
  ];
  Object? last;
  for (final ua in order) {
    try {
      final r = await run(ua);
      _panelUaOk[host] = ua;
      return r;
    } catch (e) {
      last = e;
      if (!_isConnDrop(e)) rethrow;
    }
  }
  throw last!;
}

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
          id: id, added: _intOf(e['added'])));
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
    final uri = _uri(action, q);
    final res = await withPanelUa(
        uri.toString(),
        (ua) => http.get(uri, headers: {'User-Agent': ua}).timeout(
              const Duration(seconds: 150),
            ));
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
    // Ekleme sırası korunur: sağlayıcının kategori sırası (TiviMate gibi).
    final cats = <String, String>{};
    if (cj is List) {
      for (final e in cj) {
        if (e is Map) cats['${e['category_id']}'] = '${e['category_name']}';
      }
    }
    await app.saveCatOrder(a.id, k, cats.values);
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
