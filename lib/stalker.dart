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
      {'type': 'account_info', 'action': 'get_main_info'},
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
  bool _ids = false; // get_profile'a cihaz kimliği (sn, device_id) eklensin mi
  StalkerClient(this.portal, this.mac);

  // Kanal listesini gerçekten veren adres ve yöntem (portal|mac başına).
  static final Map<String, String> _goodApi = {};
  static final Map<String, bool> _goodIds = {};
  static final Map<String, int> _goodModel = {};

  // Sırayla denenen MAG kimlikleri: [model, stbapp ver, rev].
  static const List<List<String>> _models = [
    ['MAG250', '2', '250'], // varsayılan (User-Agent'ta MAG200 yazar)
    ['MAG254', '4', '2721'],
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
    final name = _model == 0 ? 'MAG200' : m[0];
    return 'Mozilla/5.0 (QtEmbedded; U; Linux; C) AppleWebKit/533.3 (KHTML, like Gecko) $name stbapp ver: ${m[1]} rev: ${m[2]} Safari/533.3';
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
    _goodIds[_key] = _ids;
    _goodModel[_key] = _model;
  }
  String get _key => '$portal|${mac.toUpperCase()}';

  Map<String, String> get _h => {
        'User-Agent': _ua,
        'X-User-Agent': 'Model: $_modelName; Link: WiFi',
        'Cookie':
            'mac=${mac.toUpperCase()}; stb_lang=en; timezone=Europe%2FIstanbul',
        'Accept': '*/*',
        'Referer': _referer,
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

  List<String> _candidates() {
    var u = portal.trim();
    if (!u.startsWith('http')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (u.endsWith('.php')) return [u];
    if (u.endsWith('/c')) u = u.substring(0, u.length - 2);
    final out = <String>['$u/portal.php', '$u/server/load.php'];
    if (!u.contains('stalker_portal')) {
      out.add('$u/stalker_portal/server/load.php');
    }
    return out;
  }

  Future<dynamic> _call(String api, Map<String, String> q,
      {int seconds = 25}) async {
    final uri = Uri.parse(api)
        .replace(queryParameters: {...q, 'JsHttpRequest': '1-xml'});
    final res =
        await http.get(uri, headers: _h).timeout(Duration(seconds: seconds));
    if (res.statusCode != 200) {
      throw Exception('Portal hatası: ${res.statusCode}');
    }
    final body = utf8.decode(res.bodyBytes, allowMalformed: true);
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
    final q = <String, String>{
      'type': 'stb',
      'action': 'get_profile',
      'hd': '1',
      'auth_second_step': '1',
      'num_banks': '2',
      'stb_type': _modelName,
      'client_type': 'STB',
      'image_version': '218',
      'video_out': 'hdmi',
      'hw_version': '1.7-BD-00',
      'ver':
          'ImageDescription: 0.2.18-r14-pub-250; ImageDate: Fri Jan 15 15:20:44 EET 2016; PORTAL version: 5.1.0; API Version: JS API version: 328; STB API version: 134; Player Engine version: 0x566',
      'timestamp': '${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
    };
    if (_ids) {
      // MAG kutularının gönderdiği cihaz kimliği; MAC'ten türetilir (sabit kalır).
      final m = utf8.encode(mac.toUpperCase());
      final sn = md5.convert(m).toString().substring(0, 13).toUpperCase();
      final dev = sha256.convert(m).toString().toUpperCase();
      q['sn'] = sn;
      q['device_id'] = dev;
      q['device_id2'] = dev;
      q['signature'] =
          sha256.convert(utf8.encode('$sn$mac')).toString().toUpperCase();
      q['metrics'] = jsonEncode({
        'mac': mac.toUpperCase(),
        'sn': sn,
        'model': _modelName,
        'type': 'STB',
        'uid': dev,
        'random': _random,
      });
    }
    return q;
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
    if (only == null) _ids = _goodIds[_key] ?? false;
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
    for (final ids in [false, true]) {
      var connected = false;
      for (final model in _modelOrder()) {
        for (final api in _ordered()) {
          _ids = ids;
          _model = model;
          try {
            await handshake(api);
          } catch (e) {
            error ??= e;
            if (_hopeless(e)) stop = true;
            continue;
          }
          connected = true;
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
      if (stop || !connected) break;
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
      {'type': 'account_info', 'action': 'get_main_info'},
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
    for (final ids in [false, true]) {
      for (final model in _modelOrder()) {
        for (final api in _ordered()) {
          _ids = ids;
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
