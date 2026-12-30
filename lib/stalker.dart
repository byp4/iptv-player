part of 'main.dart';

class StalkerClient {
  final String portal;
  final String mac;
  String? _api;
  String debugInfo = ''; // bitiş bilgisi alınamazsa portalın yanıtı (tanı için)
  String connDebug = ''; // bağlantı bilgisiyle ilgili alanlar (tanı için)

  /// Portalın verdiği bağlantı bilgisi: "etkin/en çok" (ör. 1/1). Stalker'da standart bir
  /// alan yok; "max_online"/"online" gibi alanlar varsa okunur, yoksa null döner.
  /// MAC başına tek cihaz olduğundan yalnızca "online" bilgisi varsa en çok = 1 alınır.
  Future<String?> connectionInfo() async {
    if (_api == null) await handshake();
    final qs = <Map<String, String>>[
      {
        'type': 'account_info',
        'action': 'get_main_info',
        'mac': mac.toUpperCase(),
      },
      {
        'type': 'stb',
        'action': 'get_profile',
        'hd': '1',
        'stb_type': _modelName,
        'client_type': 'STB',
      },
    ];
    int? mx;
    int? ac;
    int? online;
    var answered = false; // portal en az bir sorguya düzgün yanıt verdi mi
    final dbg = StringBuffer();
    for (final q in qs) {
      try {
        final js = await _call(_api!, q);
        if (js is! Map) continue;
        answered = true;
        for (final e in js.entries) {
          if (e.value is Map || e.value is List) continue;
          final k = '${e.key}'.toLowerCase();
          final v = '${e.value}'.trim();
          if (v.isEmpty || v == 'null') continue;
          final n = int.tryParse(v);
          if (k.contains('max') &&
              (k.contains('online') ||
                  k.contains('conn') ||
                  k.contains('device') ||
                  k.contains('session') ||
                  k.contains('user'))) {
            if (n != null && n > 0) mx ??= n;
          } else if (k == 'active_cons' ||
              k.contains('active_conn') ||
              k.contains('online_count') ||
              k == 'connections' ||
              k.contains('sessions')) {
            if (n != null && n >= 0) ac ??= n;
          } else if (k == 'online') {
            if (n != null) online ??= n;
          }
          if (k.contains('online') ||
              k.contains('conn') ||
              k.contains('session') ||
              k.contains('device') ||
              k.contains('active') ||
              k.contains('max')) {
            dbg.write('${e.key}=$v, ');
          }
        }
      } catch (_) {}
    }
    connDebug = dbg.toString();
    if (mx != null) return '${ac ?? online ?? 0}/$mx';
    if (online != null) return '${online > 0 ? 1 : 0}/1';
    // Portal sayı vermiyor: Stalker'da MAC başına tek cihaz olur ve oturumu bu
    // uygulama açtı, yani 1/1 (portal yanıt verdiyse).
    return answered ? '1/1' : null;
  }
  String? _token;
  StalkerClient(this.portal, this.mac);

  // Kanal listesini gerçekten veren adres ve yöntem (portal|mac başına).
  static final Map<String, String> _goodApi = {};
  // Portalın xpcom.common.js dosyasından okunan API yolu (portal başına).
  static final Map<String, String> _ajax = {};
  static final Map<String, int> _goodModel = {};

  // Sırayla denenen MAG kimlikleri: [model, stbapp ver, rev].
  static const List<List<String>> _models = [
    ['MAG250', '2', '250'], // referans oynatıcının varsayılan profili
    ['MAG254', '4', '2721'], // referans oynatıcının yedek profili
    ['MAG270', '4', '2721'],
    ['MAG322', '4', '2116'],
    ['MAG420', '4', '2116'],
    ['MAG524', '4', '2116'],
  ];
  int _model = 0;
  String _random = ''; // el sıkışmada portalın verdiği değer (varsa)
  String get _modelName => _models[_model][0];
  String get _ua {
    final m = _models[_model];
    final name = _model < 2 ? 'MAG200' : m[0];
    final mobile = _model == 1 ? 'Mobile ' : '';
    return 'Mozilla/5.0 (QtEmbedded; U; Linux; C) AppleWebKit/533.3 (KHTML, like Gecko) $name stbapp ver: ${m[1]} rev: ${m[2]} ${mobile}Safari/533.3';
  }

  List<int> _modelOrder() {
    final good = _goodModel[_key];
    return [
      if (good != null) good,
      for (var i = 0; i < _models.length; i++)
        if (i != good) i,
    ];
  }

  // Sunucuya hiç ulaşılamıyorsa ya da "çok fazla istek" diyorsa başka kimlik denenmez.
  bool _hopeless(Object e) {
    if (e is TimeoutException) return true;
    final t = e.toString().toLowerCase();
    return t.contains('failed host lookup') ||
        t.contains('connection refused') ||
        t.contains('network is unreachable') ||
        t.contains('no route to host') ||
        t.contains('429');
  }

  void _remember(String api) {
    _goodApi[_key] = api;
    _goodModel[_key] = _model;
  }
  String get _key => '$portal|${mac.toUpperCase()}';

  Map<String, String> get _h => {
        'User-Agent': _ua,
        'X-User-Agent': 'Model: $_modelName; Link: WiFi',
        'Cookie':
            'mac=${Uri.encodeComponent(mac.toUpperCase())}; stb_lang=en; timezone=Europe%2FParis',
        if (_model == 1) ...{
          'Accept': '*/*',
          'Referer': _referer,
          'Accept-Language': 'en-US,*',
          'Accept-Charset': 'UTF-8,*;q=0.8',
        } else ...{
          'Referrer': _referer, // yazım referans uygulamadaki gibi
          'Cache-Control': 'no-cache',
        },
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  String get _referer {
    var u = portal.trim();
    if (!u.startsWith('http')) u = 'http://$u';
    u = u.replaceAll(RegExp(r'/+$'), '');
    u = u.replaceAll(RegExp(r'/(portal|load)\.php$'), '');
    u = u.replaceAll(RegExp(r'/server$'), '');
    if (!u.endsWith('/c')) u = '$u/c';
    return '$u/';
  }

  String get _root {
    var u = portal.trim();
    if (!u.startsWith('http')) u = 'http://$u';
    u = u.replaceAll(RegExp(r'/+$'), '');
    if (u.endsWith('/c')) u = u.substring(0, u.length - 2);
    return u;
  }

  List<String> _candidates() {
    var u = _root;
    if (u.endsWith('.php')) return [u];
    final found = _ajax[portal];
    return {
      if (found != null && found.isNotEmpty) found,
      '$u/portal.php',
      '$u/server/load.php',
      if (!u.contains('stalker_portal')) '$u/stalker_portal/server/load.php',
    }.toList();
  }

  // MAG kutusu gibi: API adresini portalın xpcom.common.js dosyasından oku.
  Future<void> _discover() async {
    var u = _root;
    if (_ajax.containsKey(portal) || u.endsWith('.php')) return;
    for (final base in [u, if (!u.contains('stalker_portal')) '$u/stalker_portal']) {
      try {
        final (status, js) =
            await _get(Uri.parse('$base/c/xpcom.common.js'), 10);
        _log('xpcom.common.js $status ${js.length}b');
        if (status != 200) continue;
        for (final m in RegExp(r'ajax_loader\s*=([^;\n]+)').allMatches(js)) {
          final p = RegExp(r'''['"]/?([A-Za-z0-9_/\-]*?(portal|load)\.php)['"]''')
              .firstMatch(m.group(1)!)
              ?.group(1);
          if (p != null) {
            _ajax[portal] = '$base/$p';
            return;
          }
        }
      } catch (_) {}
    }
    _ajax[portal] = ''; // bulunamadı: bilinen adresler denenir
  }

  /// Son denemenin istek kaydı (tanı için; MAC ve token gizlenir).
  static final List<String> trace = [];

  void _log(String line) {
    final clean = line
        .replaceAll(RegExp(RegExp.escape(mac), caseSensitive: false), '<mac>')
        .replaceAll(RegExp(r'"(token|random|password)":"[^"]*"'), '"…":"…"')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (trace.length < 120) trace.add(clean);
  }

  // Dart'ın http paketi başlık adlarını küçük harfe çevirir ("authorization").
  // Bazı paneller yalnızca "Authorization" / "Cookie" yazımını tanır.
  Future<(int, String)> _get(Uri uri, int seconds) async {
    final client = HttpClient()..userAgent = null;
    try {
      Future<(int, String)> run() async {
        final req = await client.getUrl(uri);
        _h.forEach(
            (k, v) => req.headers.set(k, v, preserveHeaderCase: true));
        final res = await req.close();
        final bytes = await res.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
        return (res.statusCode, utf8.decode(bytes, allowMalformed: true));
      }

      return await run().timeout(Duration(seconds: seconds));
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _call(String api, Map<String, String> q,
      {int seconds = 25}) async {
    final action = q['action'];
    final plain = const {
          'get_all_channels',
          'get_genres',
          'get_ordered_list',
          'create_link',
        }.contains(action) ||
        (action == 'get_profile' && q.containsKey('ver'));
    final uri = Uri.parse(api).replace(queryParameters: {
      ...q,
      if (!plain) 'JsHttpRequest': '1-xml',
    });
    int status;
    String body;
    try {
      (status, body) = await _get(uri, seconds);
    } catch (e) {
      _log('$_modelName ${uri.path} ${q['action']} HATA $e');
      rethrow;
    }
    _log(
        '$_modelName ${uri.path} ${q['action']} $status ${body.length}b ${body.length > 90 ? body.substring(0, 90) : body}');
    if (status != 200) {
      throw Exception('Portal hatası: $status');
    }
    try {
      final j = jsonDecode(body);
      return j is Map ? j['js'] : null;
    } on FormatException {
      // Tanı için sunucunun ne dediğini sakla ("Authorization failed." gibi).
      var t = body.trim();
      if (t.length > 100) t = t.substring(0, 100);
      throw FormatException(
          '${uri.path} • ${q['action']} → ${t.isEmpty ? '(boş yanıt)' : t}');
    }
  }

  Map<String, String> get _profileQuery {
    // Seri no / cihaz kimliği boş gönderilir (referans uygulamanın varsayılanı).
    if (_model == 1) {
      return {
        'type': 'stb',
        'action': 'get_profile',
        'hd': '1',
        'num_banks': '2',
        'not_valid_token': '0',
        'auth_second_step': '0',
        'video_out': 'hdmi',
        'client_type': 'STB',
        'metrics': jsonEncode({
          'mac': mac.toUpperCase(),
          'sn': '',
          'model': 'MAG254',
          'type': 'stb',
          'uid': '',
        }),
      };
    }
    return {
      'action': 'get_profile',
      'random': _random,
      'mac': mac.toUpperCase(),
      'type': 'stb',
      'hd': '1',
      'sn': '',
      'stb_type': _modelName,
      'client_type': 'STB',
      'image_version': '218',
      'device_id': '',
      'hw_version': '1.7-BD-00',
      'hw_version_2': '1.7-BD-00',
      'auth_second_step': '1',
      'video_out': 'hdmi',
      'num_banks': '2',
      'metrics': jsonEncode({
        'mac': mac.toUpperCase(),
        'sn': '',
        'model': _modelName,
        'type': 'STB',
        'uid': '',
        'random': _random,
      }),
      'ver':
          'ImageDescription: 0.2.18-r14-pub-250; ImageDate: Fri Jan 15 15:20:44 EET 2016; PORTAL version: 5.6.1; API Version: JS API version: 328; STB API version: 134; Player Engine version: 0x566',
    };
  }

  /// Aday adresler; daha önce işe yarayan varsa en başta.
  List<String> _ordered() {
    final good = _goodApi[_key];
    return [
      if (good != null) good,
      ..._candidates().where((c) => c != good),
    ];
  }

  /// [only] verilirse o adres, seçili modelle denenir; verilmezse tüm
  /// model ve adresler sırayla denenir.
  Future<void> handshake([String? only]) async {
    Object? last;
    if (only == null) await _discover();
    for (final model in only != null ? [_model] : _modelOrder()) {
      _model = model;
      var hopeless = false;
      for (final api in only != null ? [only] : _ordered()) {
        try {
          _token = null;
          final js = await _call(
              api, {'type': 'stb', 'action': 'handshake', 'token': ''});
          if (js is Map && js['token'] != null) {
            _api = api;
            _token = js['token'].toString();
            _random = '${js['random'] ?? ''}';
            try {
              await _call(api, _profileQuery);
            } catch (_) {}
            return;
          }
        } catch (e) {
          last = e;
          if (_hopeless(e)) hopeless = true;
        }
      }
      if (hopeless) break;
    }
    throw Exception(
        'Portala bağlanılamadı${last != null ? ' ($last)' : ''}');
  }

  // get_all_channels kapalı panellerde liste sayfa sayfa istenir.
  Future<List> _pagedChannels(String api) async {
    final all = [];
    for (var p = 1; p <= 2000; p++) {
      final js = await _call(api, {
        'type': 'itv',
        'action': 'get_ordered_list',
        'genre': '*',
        'sortby': 'number',
        'p': '$p',
      });
      final data = js is Map ? js['data'] : null;
      if (data is! List || data.isEmpty) break;
      all.addAll(data);
      final total = int.tryParse('${(js as Map)['total_items']}') ?? 0;
      if (all.length >= total) break;
    }
    return all;
  }

  /// Ham kanal listesi. Bir adres/yöntem el sıkışmayı kabul edip liste vermezse
  /// sıradaki denenir. Hepsi boşsa [] döner, hepsi hata verirse hata fırlatır.
  Future<List> allChannels() async {
    Object? error;
    var empty = false;
    var stop = false;
    trace
      ..clear()
      ..add('stalker-v5');
    await _discover();
    for (final model in _modelOrder()) {
        for (final api in _ordered()) {
          _model = model;
          try {
            await handshake(api);
          } catch (e) {
            error ??= e;
            if (_hopeless(e)) stop = true;
            continue;
          }
          for (final paged in [false, true]) {
            try {
              List? data;
              if (paged) {
                data = await _pagedChannels(api);
              } else {
                final js = await _call(
                    api, {'type': 'itv', 'action': 'get_all_channels'},
                    seconds: 60);
                final d = js is Map ? js['data'] : null;
                if (d is List) data = d;
              }
              if (data != null && data.isNotEmpty) {
                _remember(api);
                return data;
              }
              empty = true;
            } catch (e) {
              error = e;
              if (_hopeless(e)) stop = true;
            }
          }
        }
        if (stop) break;
    }
    if (empty) return [];
    throw error ?? Exception('Portala bağlanılamadı');
  }

  /// Portaldan bitiş tarihi olabilecek alanları (öncelik sırasıyla) getirir.
  /// Geçerli olanı seçmek çağıranın işi: bazı portallar boş alanlara
  /// "0000-00-00" gibi sahte değerler yazıyor. Birçok panelde bitiş tarihi
  /// "phone" alanına metin olarak yazılır (ör. "April 25, 2027, 6:12 pm").
  Future<List<String>> expiryCandidates() async {
    if (_api == null) await handshake();
    const pri = [
      'end_date',
      'expire_billing_date',
      'tariff_expired_date',
      'expiry_date',
    ];
    final qs = <Map<String, String>>[
      {
        'type': 'account_info',
        'action': 'get_main_info',
        'mac': mac.toUpperCase(),
      },
      {
        'type': 'stb',
        'action': 'get_profile',
        'hd': '1',
        'stb_type': _modelName,
        'client_type': 'STB',
      },
    ];
    final out = <String>[];
    final dbg = StringBuffer();
    String add(dynamic v) {
      final t = '${v ?? ''}'.trim();
      if (t.isNotEmpty && t != 'null') out.add(t);
      return t;
    }

    for (final q in qs) {
      try {
        final js = await _call(_api!, q);
        if (js is! Map) {
          dbg.write('${q['action']}: ${js.runtimeType}; ');
          continue;
        }
        for (final k in pri) {
          add(js[k]);
        }
        add(js['phone']);
        for (final e in js.entries) {
          final k = '${e.key}'.toLowerCase();
          if (pri.contains('${e.key}') || k == 'phone') continue;
          if (k.contains('end') || k.contains('expir')) add(e.value);
        }
        dbg.write('${q['action']}: ');
        for (final e in js.entries) {
          final v = '${e.value}';
          if (v.isEmpty || v.length > 40 || e.value is Map || e.value is List) {
            continue;
          }
          if ('${e.key}'.toLowerCase().contains('mac')) continue;
          dbg.write('${e.key}=$v, ');
        }
      } catch (e) {
        dbg.write('${q['action']} hata: $e; ');
      }
    }
    debugInfo = dbg.toString();
    return out;
  }

  Future<List<Channel>> loadChannels() async {
    final data = await allChannels();
    if (data.isEmpty) {
      throw Exception('Kanal listesi alınamadı (MAC adresi kayıtlı mı?)');
    }
    final api = _api!;
    final genres = <String, String>{};
    try {
      final g = await _call(api, {'type': 'itv', 'action': 'get_genres'});
      if (g is List) {
        for (final e in g) {
          if (e is Map) genres['${e['id']}'] = '${e['title']}';
        }
      }
    } catch (_) {}
    final id = app.activeId;
    if (id != null) await app.saveCatOrder(id, Kind.live, genres.values);
    final out = <Channel>[];
    for (final e in data) {
      if (e is! Map) continue;
      final cmd = '${e['cmd'] ?? ''}'.trim();
      if (cmd.isEmpty) continue;
      final gid = '${e['tv_genre_id'] ?? ''}';
      out.add(Channel('${e['name'] ?? 'Kanal'}', StalkerProxy.linkFor(cmd),
          null, genres[gid] ?? '', Kind.live));
    }
    await StalkerProxy.start(this);
    return out;
  }

  Future<String?> createLink(String cmd) async {
    Future<String?> ask() async {
      try {
        final js = await _call(_api!, {
          'type': 'itv',
          'action': 'create_link',
          'cmd': cmd,
          'series': '',
          'forced_storage': 'undefined',
          'disable_ad': '0',
          'download': '0',
        });
        final u = js is Map ? '${js['cmd'] ?? ''}' : '';
        return RegExp(r'https?://\S+').firstMatch(u)?.group(0);
      } catch (_) {
        return null;
      }
    }

    if (_api != null) {
      final r = await ask();
      if (r != null) return r;
    }
    // Uygulama yeniden açıldıysa hangi adresin çalıştığı bilinmez: sırayla dene.
    await _discover();
    for (final model in _modelOrder()) {
        for (final api in _ordered()) {
          _model = model;
          try {
            await handshake(api);
          } catch (e) {
            if (_hopeless(e)) return null;
            continue;
          }
          final r = await ask();
          if (r != null) {
            _remember(api);
            return r;
          }
        }
      }
    return null;
  }
}

// Yayın adresi her oynatmada portaldan taze alınır. Oynatıcı bu yerel adrese
// bağlanır, uygulama gerçek adrese yönlendirir.
class StalkerProxy {
  static HttpServer? _server;
  static StalkerClient? client;
  static const int port = 18765;

  static String linkFor(String cmd) =>
      'http://127.0.0.1:$port/s?c=${Uri.encodeQueryComponent(cmd)}';

  static Future<void> start(StalkerClient c) async {
    client = c;
    if (_server != null) return;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, port,
        shared: true);
    _server!.listen((HttpRequest req) async {
      try {
        final cmd = req.uri.queryParameters['c'] ?? '';
        final real = await client?.createLink(cmd);
        if (real == null) {
          req.response.statusCode = 404;
        } else {
          req.response.statusCode = 302;
          req.response.headers.set('Location', real);
        }
      } catch (_) {
        req.response.statusCode = 500;
      }
      await req.response.close();
    });
  }
}
