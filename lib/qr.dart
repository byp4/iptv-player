part of 'main.dart';

Future<List<String>> lanIps() async {
  final out = <String>[];
  try {
    final ifs = await NetworkInterface.list(
        type: InternetAddressType.IPv4, includeLoopback: false);
    for (final i in ifs) {
      for (final a in i.addresses) {
        out.add(a.address);
      }
    }
  } catch (_) {}
  int rank(String s) => s.startsWith('192.168.')
      ? 0
      : (s.startsWith('10.') ? 1 : (s.startsWith('172.') ? 2 : 3));
  out.sort((a, b) => rank(a).compareTo(rank(b)));
  return out;
}

String _esc(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

const String _uploadPage = r'''<!doctype html>
<html lang="tr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Liste Yükle</title>
<style>
body{font-family:system-ui,sans-serif;background:#000;color:#fff;margin:0;padding:20px;max-width:520px;margin:auto}
h1{font-size:22px;margin:8px 0}
.sub{color:#9aa;margin:0 0 18px}
label{display:block;margin:14px 0 6px;color:#bbb;font-size:14px}
input,select{width:100%;box-sizing:border-box;padding:14px;border-radius:12px;border:1px solid #333;background:#15151b;color:#fff;font-size:16px}
button{width:100%;margin-top:22px;padding:16px;border:0;border-radius:14px;background:#1e88ff;color:#fff;font-size:18px;font-weight:700}
.hide{display:none}
#msg{margin-top:16px;font-size:16px}
.ok{color:#2ecc71}.err{color:#ff5b5b}
</style></head><body>
<h1>Akıncılar IPTV Player</h1>
<p class="sub">Profil: <b>__N__</b> için liste yükle</p>
<label>Liste türü</label>
<select id="type">
<option value="m3u">M3U adresi</option>
<option value="xtream">Xtream giriş</option>
<option value="stalker">Stalker (MAC)</option>
<option value="file">M3U dosyası yükle</option>
</select>
<label>Liste adı (isteğe bağlı)</label><input id="name">
<div id="f_m3u"><label>M3U adresi</label><input id="url" inputmode="url" placeholder="http://..."></div>
<div id="f_xtream" class="hide">
<label>Sunucu</label><input id="server" inputmode="url" placeholder="http://ornek.com:8080">
<label>Kullanıcı adı</label><input id="user" autocapitalize="none">
<label>Şifre</label><input id="pass" autocapitalize="none">
</div>
<div id="f_stalker" class="hide">
<label>Portal adresi</label><input id="portal" inputmode="url" placeholder="http://ornek.com/c/">
<label>MAC adresi</label><input id="mac" placeholder="00:1A:79:XX:XX:XX">
</div>
<div id="f_file" class="hide"><label>M3U dosyası</label><input id="file" type="file"></div>
<button id="send">Gönder</button>
<div id="msg"></div>
<script>
var T='__T__';
function $(id){return document.getElementById(id);}
function upd(){var t=$('type').value;['m3u','xtream','stalker','file'].forEach(function(k){$('f_'+k).classList.toggle('hide',k!==t);});}
$('type').onchange=upd;
$('send').onclick=async function(){
  var t=$('type').value, msg=$('msg');
  msg.className='';msg.textContent='Gönderiliyor...';
  try{
    var r;
    if(t==='file'){
      var f=$('file').files[0];
      if(!f) throw new Error('Dosya seçin');
      var text=await f.text();
      r=await fetch('/file?t='+T+'&name='+encodeURIComponent($('name').value||f.name),{method:'POST',headers:{'Content-Type':'text/plain;charset=utf-8'},body:text});
    }else{
      var b={type:t,name:$('name').value,url:$('url').value,server:$('server').value,user:$('user').value,pass:$('pass').value,portal:$('portal').value,mac:$('mac').value};
      r=await fetch('/add?t='+T,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(b)});
    }
    var j=await r.json();
    if(!j.ok) throw new Error(j.error||'Hata');
    msg.className='ok';msg.textContent='Gönderildi! Liste televizyonda yükleniyor.';
  }catch(e){msg.className='err';msg.textContent='Hata: '+e.message;}
};
</script></body></html>''';

class QrUploadServer {
  HttpServer? _server;
  String token = '';
  int port = 0;
  int _bad = 0;
  final void Function(Account acc) onAccount;
  QrUploadServer(this.onAccount);

  static String _newToken() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final r = math.Random.secure();
    return String.fromCharCodes(
        [for (int i = 0; i < 6; i++) chars.codeUnitAt(r.nextInt(chars.length))]);
  }

  Future<void> start() async {
    token = _newToken();
    HttpServer? s;
    for (final p in [4000, 4001, 4002, 4003, 4004, 4005, 0]) {
      try {
        s = await HttpServer.bind(InternetAddress.anyIPv4, p);
        break;
      } catch (_) {}
    }
    if (s == null) throw Exception(tr('Sunucu başlatılamadı'));
    _server = s;
    port = s.port;
    s.listen(_handle, onError: (_) {});
  }

  Future<void> stop({bool force = false}) async {
    final s = _server;
    _server = null;
    try {
      await s?.close(force: force);
    } catch (_) {}
  }

  Account _fromJson(dynamic j) {
    if (j is! Map) throw Exception(tr('Geçersiz veri'));
    final type = '${j['type']}';
    final name = '${j['name'] ?? ''}'.trim();
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    String f(String k) => '${j[k] ?? ''}'.trim();
    if (type == 'xtream') {
      if (f('server').isEmpty || f('user').isEmpty || f('pass').isEmpty) {
        throw Exception(tr('Sunucu, kullanıcı adı ve şifre gerekli'));
      }
      return Account(
          id: id,
          name: name.isEmpty ? f('server') : name,
          type: 'xtream',
          server: f('server'),
          user: f('user'),
          pass: f('pass'));
    }
    if (type == 'stalker') {
      final mac = f('mac').toUpperCase();
      if (f('portal').isEmpty) throw Exception(tr('Portal adresi gerekli'));
      if (!RegExp(r'^([0-9A-F]{2}:){5}[0-9A-F]{2}$').hasMatch(mac)) {
        throw Exception('MAC adresi AA:BB:CC:DD:EE:FF biçiminde olmalı');
      }
      return Account(
          id: id,
          name: name.isEmpty ? 'Portal' : name,
          type: 'stalker',
          portal: f('portal'),
          mac: mac);
    }
    if (f('url').isEmpty) throw Exception(tr('Liste adresi gerekli'));
    return Account(
        id: id,
        name: name.isEmpty ? 'Listem' : name,
        type: 'm3u',
        url: f('url'));
  }

  Future<Account> _fromFile(String name, String content) async {
    if (!content.contains('#EXTINF')) {
      throw Exception(tr('Geçerli bir M3U dosyası değil'));
    }
    final dir = await getApplicationSupportDirectory();
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final f = File('${dir.path}/pl_$id.m3u');
    await f.writeAsString(content);
    final nm = name.trim().isEmpty
        ? tr('Yüklenen liste')
        : name
            .trim()
            .replaceAll(RegExp(r'\.(m3u8?|txt)$', caseSensitive: false), '');
    return Account(id: id, name: nm, type: 'm3u', url: 'file://${f.path}');
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      if (req.uri.queryParameters['t'] != token) {
        _bad++;
        res.statusCode = 403;
        res.headers.contentType = ContentType.text;
        res.write(tr('Gecersiz kod'));
        await res.close();
        if (_bad > 30) await stop(force: true);
        return;
      }
      if (req.method == 'GET' && req.uri.path == '/') {
        res.headers.contentType = ContentType.html;
        res.headers.set('Cache-Control', 'no-store');
        res.write(trPage(_uploadPage)
            .replaceAll('__T__', token)
            .replaceAll('__N__', _esc(app.profile?.name ?? '')));
        await res.close();
        return;
      }
      if (req.method == 'POST' &&
          (req.uri.path == '/add' || req.uri.path == '/file')) {
        if (req.contentLength > 40 * 1024 * 1024) {
          res.statusCode = 413;
          await res.close();
          return;
        }
        final body = await utf8.decoder.bind(req).join();
        final Account acc;
        if (req.uri.path == '/add') {
          acc = _fromJson(jsonDecode(body));
        } else {
          acc = await _fromFile(req.uri.queryParameters['name'] ?? '', body);
        }
        // Önce cevabı tamamen gönder, sonra listeyi uygulamaya ilet.
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'ok': true}));
        await res.close();
        onAccount(acc);
        return;
      }
      res.statusCode = 404;
      await res.close();
    } catch (e) {
      try {
        res.statusCode = 400;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode(
            {'ok': false, 'error': e.toString().replaceFirst('Exception: ', '')}));
        await res.close();
      } catch (_) {}
    }
  }
}

class QrUploadPage extends StatefulWidget {
  const QrUploadPage({super.key});
  @override
  State<QrUploadPage> createState() => _QrUploadPageState();
}

class _QrUploadPageState extends State<QrUploadPage> {
  QrUploadServer? _srv;
  List<String> _ips = [];
  String? _err;
  String _status = 'Telefon bekleniyor…';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _srv?.stop(force: true);
    super.dispose();
  }

  Future<void> _start() async {
    await _srv?.stop(force: true);
    final s = QrUploadServer(_got);
    try {
      await s.start();
      final ips = await lanIps();
      if (!mounted) {
        await s.stop(force: true);
        return;
      }
      setState(() {
        _srv = s;
        _ips = ips;
        _err = ips.isEmpty ? 'Ağ bağlantısı (Wi-Fi / Ethernet) bulunamadı.' : null;
        _status = 'Telefon bekleniyor…';
        _done = false;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    }
  }

  void _got(Account acc) {
    if (_done) return;
    _done = true;
    () async {
      await Future.delayed(const Duration(milliseconds: 400));
      await _srv?.stop(force: true);
      var save = true;
      if (mounted && !acc.url.startsWith('file://')) {
        setState(() => _status = 'Hesap kontrol ediliyor…');
        final res = await AccountChecker.run(acc);
        if (mounted && res.failed) {
          final choice = await AccountChecker.showFail(context, res,
              discardLabel: 'Vazgeç');
          save = choice == 'save';
        }
      }
      if (mounted) {
        setState(() => _status = 'Alındı: ${acc.name}');
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
      if (save) app.addOrUpdate(acc);
    }();
  }

  @override
  Widget build(BuildContext context) {
    final s = _srv;
    final url = (s != null && _ips.isNotEmpty)
        ? 'http://${_ips.first}:${s.port}/?t=${s.token}'
        : null;

    Widget qrBlock(double size) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (url != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(
                  data: url,
                  size: size,
                  backgroundColor: Colors.white,
                ),
              ),
            const SizedBox(height: 12),
            if (url != null) ...[
              SelectableText(
                url,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              if (_ips.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Diğer adresler: ${_ips.skip(1).join(', ')}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.white38)),
                ),
            ],
          ],
        );

    Widget err() => _err == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_err!, style: const TextStyle(color: Colors.redAccent)),
          );

    Widget info(double fs) => Text(
          "1. Telefonun TV ile aynı Wi-Fi ağında olsun.\n2. Telefonun kamerasıyla QR kodu okut (veya adresi tarayıcıya yaz).\n3. Açılan sayfada listeni ekle ve Gönder'e bas.\n\nModemde port açmana gerek yok. Bu ekran kapanınca bağlantı da kapanır.",
          style: TextStyle(color: Colors.white70, height: 1.45, fontSize: fs),
        );

    Widget status() => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF14141A),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Expanded(child: Text(_status)),
            ],
          ),
        );

    List<Widget> buttons(double pad) => [
          FocusCard(
            autofocus: true,
            onTap: _start,
            radius: 18,
            padding: EdgeInsets.symmetric(vertical: pad),
            child: const Center(child: Text('Yeni kod oluştur')),
          ),
          const SizedBox(height: 10),
          FocusCard(
            onTap: () => Navigator.pop(context),
            radius: 18,
            padding: EdgeInsets.symmetric(vertical: pad),
            child: const Center(child: Text('Kapat')),
          ),
        ];

    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Telefondan Liste Yükle'),
        body: LayoutBuilder(builder: (ctx, c) {
          // Yatay / TV ekranı: iki sütun, her şey tek ekrana sığar.
          final wide = c.maxWidth > c.maxHeight * 1.15 && c.maxWidth >= 600;
          if (wide) {
            final qr = (c.maxHeight - 140).clamp(130.0, 300.0);
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: SingleChildScrollView(child: qrBlock(qr)),
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    flex: 6,
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            err(),
                            info(14),
                            const SizedBox(height: 14),
                            status(),
                            const SizedBox(height: 14),
                            ...buttons(12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          // Dikey (telefon): eski tek sütunlu görünüm
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  err(),
                  Center(child: qrBlock(240)),
                  const SizedBox(height: 18),
                  info(14),
                  const SizedBox(height: 16),
                  status(),
                  const SizedBox(height: 16),
                  ...buttons(16),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
