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
        'stb_type': 'MAG250',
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

  Map<String, String> get _h => {
        'User-Agent':
            'Mozilla/5.0 (QtEmbedded; U; Linux; C) AppleWebKit/533.3 (KHTML, like Gecko) MAG200 stbapp ver: 2 rev: 250 Safari/533.3',
        'X-User-Agent': 'Model: MAG250; Link: WiFi',
        'Cookie':
            'mac=${mac.toUpperCase()}; stb_lang=en; timezone=Europe%2FIstanbul',
        'Accept': '*/*',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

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

  Future<dynamic> _call(String api, Map<String, String> q) async {
    final uri = Uri.parse(api)
        .replace(queryParameters: {...q, 'JsHttpRequest': '1-xml'});
    final res =
        await http.get(uri, headers: _h).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) {
      throw Exception('Portal hatası: ${res.statusCode}');
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    return j is Map ? j['js'] : null;
  }

  Future<void> handshake() async {
    Object? last;
    for (final api in _candidates()) {
      try {
        final js = await _call(
            api, {'type': 'stb', 'action': 'handshake', 'token': ''});
        if (js is Map && js['token'] != null) {
          _api = api;
          _token = js['token'].toString();
          try {
            await _call(api, {
              'type': 'stb',
              'action': 'get_profile',
              'hd': '1',
              'auth_second_step': '1',
              'num_banks': '2',
              'stb_type': 'MAG250',
              'client_type': 'STB',
              'image_version': '218',
              'video_out': 'hdmi',
            });
          } catch (_) {}
          return;
        }
      } catch (e) {
        last = e;
      }
    }
    throw Exception(
        'Portala bağlanılamadı${last != null ? ' ($last)' : ''}');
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
        'stb_type': 'MAG250',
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
    await handshake();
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
    final js = await _call(api, {'type': 'itv', 'action': 'get_all_channels'});
    final data = js is Map ? js['data'] : null;
    if (data is! List) {
      throw Exception('Kanal listesi alınamadı (MAC adresi kayıtlı mı?)');
    }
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
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        if (_api == null || attempt == 1) await handshake();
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
        final m = RegExp(r'https?://\S+').firstMatch(u);
        if (m != null) return m.group(0);
      } catch (_) {}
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
