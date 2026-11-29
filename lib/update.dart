part of 'main.dart';

// ======================================================================
//  GÜNCELLEME KONTROLÜ
//  Sunucudan (kLicenseApi ile aynı Cloudflare Worker) /version adresini okur.
//  Yeni sürüm varsa pencere gösterir; "Güncelle" APK adresini tarayıcıda açar,
//  indirilen APK'ya dokununca kurulum üstüne yapılır (veriler korunur).
//  kBuildNumber derlemede --dart-define=BUILD_NUMBER=... ile verilir.
// ======================================================================

const int kBuildNumber = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);

bool _updateShowing = false;

Future<void> checkForUpdate({bool manual = false, BuildContext? context}) async {
  if (kLicenseApi.isEmpty || _updateShowing) return;
  try {
    final base = Uri.parse(kLicenseApi);
    final uri = Uri(scheme: base.scheme, host: base.host, port: base.hasPort ? base.port : null, path: '/version');
    final r = await http.get(uri).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    if (j is! Map) throw Exception('Geçersiz yanıt');
    final latest = (j['build'] as num?)?.toInt() ?? 0;
    final minBuild = (j['min_build'] as num?)?.toInt() ?? 0;
    final name = '${j['name'] ?? latest}';
    final notes = '${j['notes'] ?? ''}'.trim();
    final apk = '${j['apk'] ?? ''}';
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
        builder: (c) => PopScope(
          canPop: !force,
          child: AlertDialog(
            title: Text(force ? 'Güncelleme gerekli' : 'Yeni sürüm var'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sürüm $name'),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(notes),
                  ],
                  const SizedBox(height: 12),
                  Text(
                      'Güncelle\'ye basınca APK indirilir; indirilen dosyaya dokunup kurulumu onayla. Verilerin ve Premium\'un korunur.',
                      style: const TextStyle(fontSize: 12, color: Colors.white60)),
                  const SizedBox(height: 6),
                  Text(apk,
                      style: const TextStyle(fontSize: 12, color: Colors.white54)),
                ],
              ),
            ),
            actions: [
              if (!force)
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Sonra')),
              FilledButton(
                  autofocus: true,
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Güncelle')),
            ],
          ),
        ),
      );
      _updateShowing = false;
      if (go == true) {
        await openUrl(apk);
      } else if (go == false) {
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
