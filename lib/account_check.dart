part of 'main.dart';

// Oynatma listesi eklenirken hesabın gerçekten çalışıp çalışmadığını sınar.
// M3U, Xtream ve MAC (Stalker) için ayrı ayrı istek atar ve sonucu kullanıcıya
// anlayacağı dilde açıklar.

enum CheckLevel { ok, warn, fail }

class AccountCheckResult {
  final CheckLevel level;
  final String title;
  final String message;

  /// Adres aslında başka türdeyse (ör. M3U kutusuna MAC portalı girilmiş)
  /// önerilen tür: 'stalker'. Arayüz bununla "MAC olarak ayarla" düğmesi çıkarır.
  final String? suggestType;
  final String? suggestLabel;
  const AccountCheckResult(this.level, this.title, this.message,
      {this.suggestType, this.suggestLabel});
  bool get failed => level == CheckLevel.fail;
}

class _AcProbe {
  final int status;
  final Uint8List bytes;
  const _AcProbe(this.status, this.bytes);
  String get text => utf8
      .decode(bytes, allowMalformed: true)
      .replaceFirst('\uFEFF', '')
      .trimLeft();
}

class AccountChecker {
  static const String _ua = 'Mozilla/5.0';
  static const Duration _timeout = Duration(seconds: 20);

  static AccountCheckResult _fail(String t, String m,
          {String? suggest, String? label}) =>
      AccountCheckResult(CheckLevel.fail, t, m,
          suggestType: suggest, suggestLabel: label);
  static AccountCheckResult _ok(String t, String m) =>
      AccountCheckResult(CheckLevel.ok, t, m);
  static AccountCheckResult _warn(String t, String m) =>
      AccountCheckResult(CheckLevel.warn, t, m);

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  static bool _looksPortal(String u) {
    final l = u.toLowerCase();
    return l.contains('/c/') ||
        l.endsWith('/c') ||
        l.contains('portal.php') ||
        l.contains('stalker_portal') ||
        l.contains('load.php');
  }

  /// Hesabı sınar. Hiçbir zaman istisna fırlatmaz; sonucu döndürür.
  static Future<AccountCheckResult> run(Account a) async {
    try {
      if (a.type == 'xtream') return await _xtream(a);
      if (a.type == 'stalker') return await _stalker(a);
      return await _m3u(a);
    } catch (e) {
      return _netError(e);
    }
  }

  // ------------------------------------------------------------ AĞ HATALARI

  static AccountCheckResult _netError(Object e, {String what = 'Sunucu'}) {
    final s = e.toString().toLowerCase();
    if (e is TimeoutException) {
      return _fail('$what yanıt vermedi',
          '$what 20 saniye içinde yanıt vermedi. Sunucu kapalı ya da çok yavaş olabilir, adres veya port da yanlış olabilir. Biraz sonra tekrar dene.');
    }
    if (e is HandshakeException ||
        s.contains('handshake') ||
        s.contains('certificate')) {
      return _fail('Güvenli bağlantı kurulamadı',
          'HTTPS bağlantısı kurulamadı (sertifika sorunu). Adresi https:// yerine http:// ile yazmayı dene.');
    }
    if (e is FormatException ||
        e is ArgumentError ||
        s.contains('no host specified') ||
        s.contains('invalid argument')) {
      return _fail('Adres geçersiz',
          'Girilen adres okunamadı. Adres http:// veya https:// ile başlamalı ve boşluk içermemeli.');
    }
    if (e is SocketException || e is http.ClientException) {
      if (s.contains('failed host lookup') ||
          s.contains('no address associated') ||
          s.contains('nodename nor servname')) {
        return _fail('$what adresi bulunamadı',
            'Adres (DNS) çözülemedi. Adreste yazım hatası olabilir ya da sağlayıcının alan adı kapatılmış olabilir. İnternet bağlantının açık olduğundan da emin ol.');
      }
      if (s.contains('connection refused')) {
        return _fail('Bağlantı reddedildi',
            'Adres bulundu ama $what bağlantıyı reddetti. Port numarası yanlış olabilir ya da sunucu şu an kapalı.');
      }
      if (s.contains('network is unreachable') ||
          s.contains('no route to host')) {
        return _fail('İnternet bağlantısı yok',
            '$what\'a ulaşılamıyor. Cihazın internet bağlantısını kontrol et.');
      }
      if (s.contains('connection reset') ||
          s.contains('connection closed') ||
          s.contains('broken pipe')) {
        return _fail('Bağlantı kesildi',
            'Bağlantı $what tarafından kesildi. Sunucu aşırı yüklü olabilir ya da cihazın/IP adresin engellenmiş olabilir. Tekrar dene.');
      }
      return _fail('$what\'a bağlanılamadı',
          'Bağlantı kurulamadı. Adresi, portu ve internet bağlantını kontrol et.');
    }
    return _fail('Kontrol yapılamadı', 'Beklenmeyen bir hata oluştu: $e');
  }

  // ------------------------------------------------------------------ İSTEK

  // Yanıtın yalnızca ilk kısmını okur: büyük M3U dosyasının tamamı inmesin.
  static Future<_AcProbe> _probe(String url,
      {Map<String, String>? headers, int maxBytes = 16384}) {
    // Çağıran kendi User-Agent'ını verdiyse (Stalker) tek deneme; değilse
    // bağlantı koparsa başka istemci kimlikleriyle yeniden dene.
    if (headers != null && headers.containsKey('User-Agent')) {
      return _probeOnce(url, _ua, headers, maxBytes);
    }
    return withPanelUa(
        url, (ua) => _probeOnce(url, ua, headers, maxBytes));
  }

  static Future<_AcProbe> _probeOnce(String url, String ua,
      Map<String, String>? headers, int maxBytes) async {
    final client = http.Client();
    StreamSubscription<List<int>>? sub;
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers.addAll({'User-Agent': ua, ...?headers});
      final resp = await client.send(req).timeout(_timeout);
      final buf = <int>[];
      final done = Completer<void>();
      sub = resp.stream.listen(
        (chunk) {
          buf.addAll(chunk);
          if (buf.length >= maxBytes && !done.isCompleted) done.complete();
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        onError: (Object e) {
          if (!done.isCompleted) done.completeError(e);
        },
        cancelOnError: true,
      );
      await done.future.timeout(_timeout);
      final n = buf.length > maxBytes ? maxBytes : buf.length;
      return _AcProbe(resp.statusCode, Uint8List.fromList(buf.sublist(0, n)));
    } finally {
      await sub?.cancel();
      client.close();
    }
  }

  static AccountCheckResult? _httpProblem(int code) {
    if (code == 200) return null;
    if (code == 401 || code == 403) {
      return _fail('Sunucu girişi reddetti',
          'Sunucu çalışıyor ama isteği reddetti (HTTP $code). Kullanıcı adı veya şifre hatalı olabilir, hesap engellenmiş veya süresi dolmuş olabilir; sağlayıcı bu cihazın IP adresini ya da ülkesini de engelliyor olabilir.');
    }
    if (code == 404) {
      return _fail('Adres bulunamadı',
          'Sunucu çalışıyor ama bu adreste bir şey yok (HTTP 404). Adresin tamamını doğru yazdığından emin ol; port ya da yol (path) eksik veya yanlış olabilir.');
    }
    if (code == 429) {
      return _fail('Çok fazla istek',
          'Sunucu çok fazla istek geldiğini söyledi (HTTP 429). Birkaç dakika bekleyip tekrar dene.');
    }
    if (code >= 500) {
      return _fail('Sunucu hata veriyor',
          'Sunucu şu an hata döndürüyor (HTTP $code). Sorun sağlayıcı tarafında olabilir; biraz sonra tekrar dene.');
    }
    return _fail('Beklenmeyen yanıt',
        'Sunucu beklenmeyen bir yanıt verdi (HTTP $code). Adresi kontrol et.');
  }

  // ----------------------------------------------------------------- XTREAM

  // Xtream paneli gibi yanıt vermiyorsa null döner (çağıran karar verir).
  static Future<AccountCheckResult?> _xtreamApi(String apiUrl,
      {bool strict = true}) async {
    final p = await _probe(apiUrl);
    final bad = _httpProblem(p.status);
    // M3U linkinde player_api.php yanıt vermeyebilir (get.php yine çalışır): sonuçsuz say.
    if (bad != null) return strict ? bad : null;
    dynamic j;
    try {
      j = jsonDecode(p.text);
    } catch (_) {
      return null;
    }
    if (j is! Map) return null;
    final ui = j['user_info'];
    if (ui is! Map) return null;

    final auth = '${ui['auth']}'.toLowerCase();
    if (auth == '0' || auth == 'false') {
      return _fail('Kullanıcı adı veya şifre hatalı',
          'Sunucu çalışıyor ama bu kullanıcı adı ve şifre ile giriş yapılamadı. Bilgileri sağlayıcının verdiğiyle karşılaştır (büyük/küçük harfe dikkat). Hesap silinmiş de olabilir.');
    }
    final st = '${ui['status'] ?? ''}'.toLowerCase();
    if (st == 'expired') {
      return _fail('Hesabın süresi dolmuş',
          'Kullanıcı bilgileri doğru ama aboneliğin süresi bitmiş. Sağlayıcından yenileme iste.');
    }
    if (st == 'banned') {
      return _fail('Hesap engellenmiş',
          'Kullanıcı bilgileri doğru ama hesap sağlayıcı tarafından engellenmiş. Sağlayıcınla iletişime geç.');
    }
    if (st == 'disabled') {
      return _fail('Hesap devre dışı',
          'Kullanıcı bilgileri doğru ama hesap devre dışı bırakılmış. Sağlayıcınla iletişime geç.');
    }
    var exp = 'Sınırsız';
    final ed = int.tryParse('${ui['exp_date'] ?? ''}');
    if (ed != null && ed > 0) {
      final d = DateTime.fromMillisecondsSinceEpoch(ed * 1000);
      if (d.isBefore(DateTime.now())) {
        return _fail('Hesabın süresi dolmuş',
            'Kullanıcı bilgileri doğru ama aboneliğin süresi ${_date(d)} tarihinde bitmiş. Sağlayıcından yenileme iste.');
      }
      exp = _date(d);
    }
    final mx = int.tryParse('${ui['max_connections'] ?? ''}');
    final ac = int.tryParse('${ui['active_cons'] ?? ''}');
    final info = StringBuffer('Hesap aktif • Bitiş: $exp');
    if (mx != null && mx > 0) info.write(' • Bağlantı: ${ac ?? 0}/$mx');
    if (mx != null && mx > 0 && ac != null && ac >= mx) {
      return _warn('Hesap aktif ama bağlantı limiti dolu',
          '$info\nBu hesapla aynı anda izleyebileceğin cihaz sayısı dolu; başka bir cihazı kapatman gerekebilir.');
    }
    return _ok('Hesap aktif', info.toString());
  }

  static Future<AccountCheckResult> _xtream(Account a) async {
    final api = a.xtreamApiUrl;
    if (api == null) return _fail('Adres geçersiz', 'Sunucu adresi okunamadı.');
    final r = await _xtreamApi(api);
    if (r != null) return r;
    final looksPortal = _looksPortal(a.server);
    return _fail(
        'Xtream paneli bulunamadı',
        'Sunucu yanıt veriyor ama Xtream paneli gibi davranmıyor. Sunucu adresini ve portunu kontrol et.'
        '${looksPortal ? ' Bu adres bir MAC portalına benziyor; "MAC" sekmesini kullanmayı dene.' : ' Sağlayıcın sana MAC adresi verdiyse "MAC" sekmesini kullanmalısın.'}',
        suggest: looksPortal ? 'stalker' : null,
        label: looksPortal ? 'MAC olarak ayarla' : null);
  }

  // -------------------------------------------------------------------- M3U

  static Future<AccountCheckResult> _m3u(Account a) async {
    final url = a.url.trim();
    if (url.startsWith('file://')) {
      return _ok('Dosya hazır', 'Yüklenen dosya kullanılacak.');
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return _fail('Adres geçersiz',
          'Liste adresi http:// veya https:// ile başlamalı.');
    }
    // Link aslında kullanıcı adı/şifreli bir Xtream linki ise paneli doğrudan sorgula:
    // süresi dolmuş / şifre hatalı gibi durumlar böylece net anlaşılır.
    final api = a.xtreamApiUrl;
    if (api != null) {
      AccountCheckResult? r;
      try {
        r = await _xtreamApi(api, strict: false);
      } catch (e) {
        return _netError(e);
      }
      if (r != null) return r;
    }
    final p = await _probe(url);
    final bad = _httpProblem(p.status);
    if (bad != null) return bad;
    final txt = p.text;
    if (txt.startsWith('#EXTM3U') || txt.contains('#EXTINF')) {
      return _ok('Liste çalışıyor', 'M3U listesine ulaşıldı.');
    }
    if (_looksPortal(url)) {
      try {
        final c = StalkerClient(url, app.deviceMac);
        await c.handshake().timeout(const Duration(seconds: 30));
        return _fail('Bu adres bir MAC portalı',
            'Bu adres bir M3U listesi değil, MAC (portal) adresi gibi çalışıyor. "MAC" sekmesini seçip MAC adresini girmelisin.',
            suggest: 'stalker', label: 'MAC olarak ayarla');
      } catch (_) {}
    }
    if (txt.isEmpty) {
      return _fail('Sunucu boş yanıt verdi',
          'Sunucu çalışıyor ama içerik göndermedi. Kullanıcı adı/şifre hatalı ya da abonelik süresi dolmuş olabilir; link başka bir cihaza kilitli de olabilir.');
    }
    final low = txt.toLowerCase();
    if (low.contains('<html') || low.contains('<!doctype')) {
      return _fail('Liste yerine web sayfası geldi',
          'Adres bir M3U listesi yerine web sayfası döndürdü. Linkin tamamını doğru kopyaladığından emin ol; sağlayıcı panelinden "M3U linki"ni yeniden al.');
    }
    return _fail('Liste biçimi tanınmadı',
        'Sunucu yanıt veriyor ama içerik bir M3U listesine benzemiyor. Linkin doğru olduğundan emin ol.');
  }

  // -------------------------------------------------------------------- MAC

  static Future<AccountCheckResult> _stalker(Account a) async {
    final c = StalkerClient(a.portal, a.mac);
    try {
      await c.handshake().timeout(const Duration(seconds: 40));
    } catch (_) {
      // Ağ mı bozuk, adres mi yanlış? Aday adrese düz istek atıp ayırt et.
      try {
        final cand = c._candidates().first;
        final p = await _probe(cand, headers: c._h, maxBytes: 2048);
        return _fail('Portal bilgisi alınamadı',
            'Sunucu çalışıyor (HTTP ${p.status}) ama portal MAC girişini kabul etmedi. Portal adresi yanlış olabilir (genelde http://ornek.com/c/ biçimindedir) ya da bu MAC adresi sağlayıcıda tanımlı değil.');
      } catch (e2) {
        return _netError(e2, what: 'Portal');
      }
    }
    // Başarısız olursa istek kaydı panoya alınır (destek için).
    Future<String> log() async {
      await Clipboard.setData(
          ClipboardData(text: StalkerClient.trace.join('\n')));
      return tr('Tanı kaydı panoya kopyalandı.');
    }

    List data;
    try {
      data = await c.allChannels().timeout(const Duration(seconds: 180));
    } catch (e) {
      if (e is FormatException) {
        return _fail('MAC adresi kabul edilmedi',
            '${tr('Portal bağlantıyı kabul etti ama kanal listesi yerine geçersiz bir yanıt verdi. Bu MAC adresi sağlayıcıda kayıtlı olmayabilir ya da abonelik süresi dolmuş olabilir.')}\n\n${e.message}\n\n${await log()}');
      }
      if (e.toString().contains('Portal hatası')) {
        return _fail('Portal hata döndürdü',
            'Portal kanal listesini vermedi ($e). MAC adresinin sağlayıcıda kayıtlı ve aktif olduğundan emin ol.');
      }
      return _netError(e, what: 'Portal');
    }
    if (data.isNotEmpty) {
      return _ok('MAC aktif', 'Portala bağlanıldı • ${data.length} kanal bulundu.');
    }
    return _fail('MAC adresi aktif değil',
        '${tr('Portal çalışıyor ama bu MAC adresi için kanal listesi gelmedi. MAC adresi sağlayıcıda kayıtlı olmayabilir, yanlış yazılmış olabilir ya da abonelik süresi dolmuş olabilir.')}\n\n${await log()}');
  }

  // ------------------------------------------------------------- ARAYÜZ

  /// Başarısız sonucu gösterir. 'save' (yine de kaydet), 'edit' (vazgeç/düzenle),
  /// 'switch' (türü değiştir) ya da null döner.
  static Future<String?> showFail(BuildContext context, AccountCheckResult r,
      {String discardLabel = 'Düzenle'}) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent),
            const SizedBox(width: 10),
            Expanded(child: Text(r.title)),
          ],
        ),
        content: SingleChildScrollView(child: Text(r.message)),
        actions: [
          if (r.suggestType != null)
            TextButton(
                onPressed: () => Navigator.pop(ctx, 'switch'),
                child: Text(r.suggestLabel ?? 'Düzelt')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Yine de kaydet')),
          FilledButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx, 'edit'),
              child: Text(discardLabel)),
        ],
      ),
    );
  }
}
