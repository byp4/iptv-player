part of 'main.dart';

// ======================================================================
//  GÜNCELLEME KONTROLÜ
//  Sunucudan (kLicenseApi ile aynı Cloudflare Worker) /version adresini okur.
//  Yeni sürüm varsa pencere gösterir; "Güncelle" APK'yı uygulamanın İÇİNDE
//  indirir (ilerleme çubuğu dolar), bitince kurulum ekranını açar.
//  Tasarım: düz cam kartlar/düğmeler (ışıma, blur, gölge yok -> akıcı).
//  Veriler korunur. APK adresi kullanıcıya gösterilmez.
//  kBuildNumber derlemede --dart-define=BUILD_NUMBER=... ile verilir.
// ======================================================================

const int kBuildNumber = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const String _kAppPackage = 'com.akincilarplayer.iptvplayer';

// Tam sürüm adı (ör. 0.8.57). Derlemede --dart-define=BUILD_NAME=... ile verilir.
const String kBuildName = String.fromEnvironment('BUILD_NAME', defaultValue: '0.8.0');

bool _updateShowing = false;
// Play derlemesi: güncellemeyi Google Play yapar, uygulama APK indirmez.

Future<void> checkForUpdate({bool manual = false, BuildContext? context}) async {
  if (kPlayBuild || kLicenseApi.isEmpty || _updateShowing) return;
  try {
    final base = Uri.parse(kLicenseApi);
    final rnd = math.Random.secure();
    final nonce = base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)))
        .replaceAll('=', '');
    final uri = Uri(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: '/version',
        queryParameters: {'n': nonce});
    final r = await http.get(uri).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    if (j is! Map) throw Exception('Geçersiz yanıt');
    final latest = (j['build'] as num?)?.toInt() ?? 0;
    final minBuild = (j['min_build'] as num?)?.toInt() ?? 0;
    final name = '${j['name'] ?? latest}';
    final notes = '${j['notes'] ?? ''}'.trim();
    final apk = '${j['apk'] ?? ''}';
    // Yanıt Worker'ın özel anahtarıyla imzalı olmalı (sürüm, zorunlu sürüm ve APK SHA-256 dahil).
    // İmza/özet yoksa ya da tutmuyorsa güncelleme HİÇ sunulmaz.
    final sha = '${j['sha256'] ?? ''}'.toLowerCase();
    if ('${j['n'] ?? ''}' != nonce ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha) ||
        !await _ecdsaVerify('ver|$latest|$minBuild|$sha|$nonce', '${j['sig'] ?? ''}')) {
      throw Exception('Geçersiz imza');
    }
    final ctx = context ?? navKey.currentContext;
    if (ctx == null || !ctx.mounted) return;

    if (kBuildNumber > 0 && latest > kBuildNumber && apk.isNotEmpty) {
      final force = minBuild > kBuildNumber;
      final sp = await SharedPreferences.getInstance();
      final skipUntil = sp.getInt('upd_skip_until') ?? 0;
      final skipBuild = sp.getInt('upd_skip_build') ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      // "Sonra" denildiyse aynı sürüm için 24 saat sorma (zorunlu değilse).
      if (!manual && !force && skipBuild == latest && now < skipUntil) return;
      _updateShowing = true;
      final go = await showDialog<bool>(
        context: ctx,
        barrierDismissible: !force,
        builder: (c) => _UpdateDialog(
            name: name, notes: notes, apk: apk, sha256: sha, force: force),
      );
      _updateShowing = false;
      if (go == false) {
        await sp.setInt('upd_skip_build', latest);
        await sp.setInt('upd_skip_until', now + 24 * 3600 * 1000);
      }
    } else if (manual && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text('Uygulaman güncel')));
    }
  } catch (_) {
    _updateShowing = false;
    final ctx = context ?? navKey.currentContext;
    if (manual && ctx != null && ctx.mounted) {
      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
          content: Text('Güncelleme kontrol edilemedi. İnternetini kontrol et.')));
    }
  }
}

class _UpdFail implements Exception {
  final String msg;
  _UpdFail(this.msg);
}

enum _UpdPhase { idle, downloading, installing, error }

class _UpdateDialog extends StatefulWidget {
  final String name;
  final String notes;
  final String apk;
  final String sha256; // imzalı yanıttan gelen beklenen APK özeti
  final bool force;
  const _UpdateDialog({
    required this.name,
    required this.notes,
    required this.apk,
    required this.sha256,
    required this.force,
  });
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  _UpdPhase _phase = _UpdPhase.idle;
  int _received = 0;
  int _total = 0;
  String _err = '';
  http.Client? _client;
  bool _cancelled = false;
  String? _apkPath; // indirilmiş ve tamamlanmış APK

  bool get _busy =>
      _phase == _UpdPhase.downloading || _phase == _UpdPhase.installing;

  @override
  void dispose() {
    _cancelled = true;
    _client?.close();
    super.dispose();
  }

  String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  void _safeSet(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  // Dosyanın SHA-256'sı imzalı beklenen özetle aynı mı?
  Future<bool> _hashOk(File f) async {
    try {
      final d = await sha256.bind(f.openRead()).first;
      return d.toString() == widget.sha256;
    } catch (_) {
      return false;
    }
  }

  Future<void> _start() async {
    // Daha önce tam indirildiyse (ve özeti hâlâ tutuyorsa) tekrar indirmeden kurulumu aç.
    final ready = _apkPath;
    if (ready != null && await File(ready).exists()) {
      if (await _hashOk(File(ready))) {
        await _install(ready);
        return;
      }
      _apkPath = null;
    }
    _cancelled = false;
    _safeSet(() {
      _phase = _UpdPhase.downloading;
      _received = 0;
      _total = 0;
      _err = '';
    });
    final client = http.Client();
    _client = client;
    File? f;
    try {
      Directory dir;
      try {
        dir = (await getExternalStorageDirectory()) ??
            await getTemporaryDirectory();
      } catch (_) {
        dir = await getTemporaryDirectory();
      }
      f = File('${dir.path}/akincilar_update.apk');
      if (await f.exists()) await f.delete();
      final resp = await client
          .send(http.Request('GET', Uri.parse(widget.apk)))
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) throw Exception('HTTP ${resp.statusCode}');
      final total = resp.contentLength ?? 0;
      final sink = f.openWrite();
      var got = 0;
      var lastTick = 0;
      final sw = Stopwatch()..start();
      try {
        await for (final chunk
            in resp.stream.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          got += chunk.length;
          if (sw.elapsedMilliseconds - lastTick >= 250) {
            lastTick = sw.elapsedMilliseconds;
            _safeSet(() {
              _received = got;
              _total = total;
            });
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (_cancelled) throw Exception('cancelled');
      if (total > 0 && got != total) {
        throw _UpdFail(
            'İndirme eksik kaldı (${_mb(got)} / ${_mb(total)} MB). Tekrar dene.');
      }
      final len = await f.length();
      if (len != got) {
        throw _UpdFail(
            'Dosya diske tam yazılamadı (${_mb(len)} / ${_mb(got)} MB). TV\'de boş yer olmayabilir.');
      }
      if (got < 1048576) {
        throw _UpdFail(
            'İndirilen dosya APK değil (${got} bayt). Sunucudaki adresi kontrol et.');
      }
      final head = await f.openRead(0, 4).expand((e) => e).toList();
      if (head.length < 4 ||
          head[0] != 0x50 ||
          head[1] != 0x4B ||
          head[2] != 0x03 ||
          head[3] != 0x04) {
        throw _UpdFail(
            'İndirilen dosya geçerli bir APK değil. Sunucudaki adresi kontrol et.');
      }
      if (!await _hashOk(f)) {
        throw _UpdFail('Güncelleme dosyası doğrulanamadı (özet uyuşmuyor). Kurulum durduruldu.');
      }
      _safeSet(() {
        _received = got;
        _total = total > 0 ? total : got;
      });
      _apkPath = f.path;
      await _install(f.path);
    } catch (e) {
      try {
        if (f != null && await f.exists() && _apkPath == null) await f.delete();
      } catch (_) {}
      if (_cancelled) {
        _safeSet(() => _phase = _UpdPhase.idle);
      } else {
        _safeSet(() {
          _phase = _UpdPhase.error;
          _err = e is _UpdFail
              ? e.msg
              : 'İndirme başarısız. İnternetini kontrol edip tekrar dene.';
        });
      }
    } finally {
      client.close();
      if (identical(_client, client)) _client = null;
    }
  }

  Future<void> _install(String path) async {
    _safeSet(() => _phase = _UpdPhase.installing);
    try {
      final r = await OpenFilex.open(path,
          type: 'application/vnd.android.package-archive');
      if (r.type == ResultType.done) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (r.type == ResultType.permissionDenied) {
        try {
          await AndroidIntent(
            action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
            data: 'package:$_kAppPackage',
          ).launch();
        } catch (_) {}
        _safeSet(() {
          _phase = _UpdPhase.error;
          _err =
              'Kurulum için "bu kaynaktan yüklemeye izin ver" ayarını aç, sonra geri dönüp tekrar dene.';
        });
        return;
      }
      _safeSet(() {
        _phase = _UpdPhase.error;
        _err = 'Kurulum başlatılamadı (${r.type.name}: ${r.message}). Tekrar dene.';
      });
    } catch (_) {
      _safeSet(() {
        _phase = _UpdPhase.error;
        _err = 'Kurulum başlatılamadı. Tekrar dene.';
      });
    }
  }

  void _cancel() {
    _cancelled = true;
    _client?.close();
  }

  // ---- Cam tasarım (düz dolgu + ince kenarlık; blur/gölge/ışıma yok) ----
  static const _kAcc = Color(0xFF9DB7DE);
  static const _kTxt = Color(0xFFE3E8F1);
  static const _kSub = Color(0xFFB4BFD0);

  List<String> get _noteLines => widget.notes
      .split(RegExp(r'[\r\n]+'))
      .map((e) => e.replaceFirst(RegExp(r'^\s*[-•*·]\s*'), '').trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Widget _chip(String t, Color bg, Color fg, {Color? border}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: border == null ? null : Border.all(color: border),
        ),
        child: Text(t,
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w800, color: fg)),
      );

  Widget _btn(String label, VoidCallback onTap,
      {IconData? icon, bool primary = false, bool autofocus = false}) {
    return GlassPill(
      onTap: onTap,
      radius: 24,
      autofocus: autofocus,
      fill: primary ? const Color(0xFF3B5B8F) : const Color(0xFF2A364B),
      border: primary ? const Color(0x66FFFFFF) : const Color(0x4DFFFFFF),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 8),
          ],
          Text(label,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ],
      ),
    );
  }

  // Sol panel: ikon, başlık, sürüm ve yenilikler (statik: yeniden çizilmez).
  Widget _hero() {
    final notes = _noteLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 62,
              height: 62,
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF56C8F5), Color(0xFF8A6BFF)],
                ),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF1B2640),
                ),
                child: const Icon(Icons.save_alt_rounded,
                    color: Colors.white, size: 30),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      widget.force
                          ? 'Güncelleme Gerekli'
                          : 'Yeni Bir Güncelleme Mevcut',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          color: Colors.white)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                              colors: isBlack
                                  ? const [Colors.white, Colors.white]
                                  : const [Color(0xFFE05CC8), Color(0xFF6C7BFF)]),
                        ),
                        child: Text('YENİ',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: isBlack ? Colors.black : Colors.white)),
                      ),
                      _chip('Sürüm ${widget.name}', const Color(0x26FFFFFF),
                          _kTxt,
                          border: const Color(0x33FFFFFF)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 22),
          Row(
            children: const [
              Icon(Icons.auto_awesome, size: 17, color: _kAcc),
              SizedBox(width: 8),
              Text('Yenilikler',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _kTxt)),
            ],
          ),
          const SizedBox(height: 10),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 7, left: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•',
                      style: TextStyle(fontSize: 15, color: _kSub, height: 1.3)),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(n,
                        style: const TextStyle(
                            fontSize: 15, height: 1.3, color: _kSub)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _bar(double? v) {
    const r = BorderRadius.all(Radius.circular(6));
    if (v == null) {
      return const ClipRRect(
        borderRadius: r,
        child: LinearProgressIndicator(
            minHeight: 12,
            backgroundColor: Color(0x33FFFFFF),
            color: Color(0xFF3DD6E8)),
      );
    }
    return Container(
      height: 12,
      decoration: const BoxDecoration(color: Color(0x33FFFFFF), borderRadius: r),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v.clamp(0.0, 1.0),
          heightFactor: 1.0,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                  colors: [Color(0xFF4F7CFF), Color(0xFF3DD6E8), Color(0xFF7CF5C8)]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepRow(IconData icon, String title, String sub, bool last) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x26FFFFFF),
                    border: Border.all(color: const Color(0x4DFFFFFF)),
                  ),
                  child: Icon(icon, size: 16, color: _kTxt),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: const Color(0x1FFFFFFF),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 1),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 12.5, height: 1.3, color: _kSub)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Sağ panel: indirme durumu / hata / adımlar.
  Widget _rightPanel(double? value, bool hasTotal, int pct) {
    if (_busy) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                  _phase == _UpdPhase.installing
                      ? '✓'
                      : (hasTotal ? '%$pct' : '…'),
                  style: const TextStyle(
                      fontSize: 54,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: Colors.white)),
              const Spacer(),
              if (_phase == _UpdPhase.downloading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                      hasTotal
                          ? '${_mb(_received)} MB / ${_mb(_total)} MB'
                          : '${_mb(_received)} MB',
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: _kSub)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _bar(value),
          const SizedBox(height: 12),
          Text(
              _phase == _UpdPhase.installing
                  ? 'Kurulum başlatılıyor…'
                  : 'İndiriliyor… lütfen bekleyin',
              style: const TextStyle(fontSize: 14.5, color: _kSub)),
        ],
      );
    }
    if (_phase == _UpdPhase.error) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0x1FFF5A5F),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x80FF5A5F)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 22, color: Color(0xFFFF8A8E)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_err,
                  style: const TextStyle(
                      fontSize: 14, height: 1.4, color: Color(0xFFFFB3B6))),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.force)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 17, color: Colors.amber),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Devam etmek için bu güncelleme gerekli.',
                      style: TextStyle(fontSize: 13.5, color: Colors.amber)),
                ),
              ],
            ),
          ),
        const Text('Nasıl güncellenir?',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: _kTxt)),
        const SizedBox(height: 12),
        _stepRow(Icons.touch_app_rounded, 'Güncelle\'ye bas',
            'Yeni sürüm uygulamanın içinde iner.', false),
        _stepRow(Icons.install_mobile_rounded, 'Yükle\'ye dokun',
            'İndirme bitince kurulum ekranı otomatik açılır.', false),
        _stepRow(
            Icons.shield_outlined,
            'İzin isterse onayla',
            'İlk seferde izin isterse izni verip geri dön ve Tekrar dene\'ye bas.',
            false),
        _stepRow(Icons.check_circle_outline_rounded, 'Hazır!',
            'Uygulama yenilenir; verilerin ve Premium\'un korunur.', true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasTotal = _total > 0;
    final double? value = _phase == _UpdPhase.installing
        ? 1.0
        : (hasTotal ? (_received / _total).clamp(0.0, 1.0) : null);
    final pct = hasTotal ? (value! * 100).floor() : 0;
    final wide = MediaQuery.of(context).size.width >= 560;

    // Sol panel ayrı katmanda: indirme ilerlerken yeniden çizilmez.
    final left = RepaintBoundary(child: _hero());
    final right = _rightPanel(value, hasTotal, pct);
    final body = wide
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: left),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 22),
                  color: const Color(0x26FFFFFF),
                ),
                Expanded(
                    flex: 5,
                    child: Align(alignment: Alignment.centerLeft, child: right)),
              ],
            ),
          )
        : Column(children: [left, const SizedBox(height: 18), right]);

    return PopScope(
      canPop: !widget.force && !_busy,
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF222B45), Color(0xFF1A2038), Color(0xFF2A2350)],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0x40FFFFFF), width: 1.2),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 24, 26, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: SingleChildScrollView(child: body)),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (_phase == _UpdPhase.downloading)
                        _btn('İptal', _cancel, autofocus: true),
                      if (!widget.force && !_busy)
                        _btn('Sonra', () => Navigator.pop(context, false)),
                      if (!_busy) ...[
                        const SizedBox(width: 12),
                        _btn(
                          _phase == _UpdPhase.error ? 'Tekrar dene' : 'Güncelle',
                          _start,
                          icon: _phase == _UpdPhase.error
                              ? Icons.refresh_rounded
                              : Icons.download_rounded,
                          primary: true,
                          autofocus: true,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
