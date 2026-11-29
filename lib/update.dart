part of 'main.dart';

// ======================================================================
//  GÜNCELLEME KONTROLÜ
//  Sunucudan (kLicenseApi ile aynı Cloudflare Worker) /version adresini okur.
//  Yeni sürüm varsa pencere gösterir; "Güncelle" APK'yı uygulamanın İÇİNDE
//  indirir (ilerleme çubuğu dolar), bitince kurulum ekranını açar.
//  Veriler korunur. APK adresi kullanıcıya gösterilmez.
//  kBuildNumber derlemede --dart-define=BUILD_NUMBER=... ile verilir.
// ======================================================================

const int kBuildNumber = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const String _kAppPackage = 'com.iptvplayer.iptv_player';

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
        builder: (c) => _UpdateDialog(
            name: name, notes: notes, apk: apk, force: force),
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

enum _UpdPhase { idle, downloading, installing, error }

class _UpdateDialog extends StatefulWidget {
  final String name;
  final String notes;
  final String apk;
  final bool force;
  const _UpdateDialog({
    required this.name,
    required this.notes,
    required this.apk,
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

  Future<void> _start() async {
    // Daha önce tam indirildiyse tekrar indirmeden kurulumu aç.
    final ready = _apkPath;
    if (ready != null && await File(ready).exists()) {
      await _install(ready);
      return;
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
      final dir = await getTemporaryDirectory();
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
          if (sw.elapsedMilliseconds - lastTick >= 100) {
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
      if (total > 0 && got < total) {
        throw Exception('short');
      }
      _safeSet(() {
        _received = got;
        _total = total > 0 ? total : got;
      });
      _apkPath = f.path;
      await _install(f.path);
    } catch (_) {
      try {
        if (f != null && await f.exists() && _apkPath == null) await f.delete();
      } catch (_) {}
      if (_cancelled) {
        _safeSet(() => _phase = _UpdPhase.idle);
      } else {
        _safeSet(() {
          _phase = _UpdPhase.error;
          _err = 'İndirme başarısız. İnternetini kontrol edip tekrar dene.';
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
        _err = 'Kurulum başlatılamadı. Tekrar dene.';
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

  Widget _step(int n, String t, Color accent) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: accent.withOpacity(0.2)),
              child: fm.Text('$n',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(t,
                  style: const TextStyle(
                      fontSize: 13, height: 1.35, color: Colors.white70)),
            ),
          ],
        ),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: Colors.white54)),
      );

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final hasTotal = _total > 0;
    final double? value = _phase == _UpdPhase.installing
        ? 1.0
        : (hasTotal ? (_received / _total).clamp(0.0, 1.0) : null);
    final pct = hasTotal ? (value! * 100).floor() : 0;

    return PopScope(
      canPop: !widget.force && !_busy,
      child: Dialog(
        backgroundColor: const Color(0xFF141414),
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: accent.withOpacity(0.28)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ---- Başlık ----
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    accent,
                                    accent.withOpacity(0.55),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                      color: accent.withOpacity(0.45),
                                      blurRadius: 16),
                                ],
                              ),
                              child: Icon(
                                  Icons.system_update_alt_rounded,
                                  color: Theme.of(context).colorScheme.onPrimary,
                                  size: 28),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      widget.force
                                          ? 'Güncelleme gerekli'
                                          : 'Yeni sürüm var',
                                      style: const TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white)),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: accent.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text('Sürüm ${widget.name}',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Color.lerp(
                                                accent, Colors.white, 0.45))),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // ---- Yenilikler ----
                        if (widget.notes.isNotEmpty) ...[
                          _label('Yenilikler'),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(widget.notes,
                                style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: Colors.white)),
                          ),
                        ],

                        if (widget.force && _phase == _UpdPhase.idle)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Icon(Icons.info_outline_rounded,
                                    size: 16, color: Colors.amber),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                      'Devam etmek için bu güncelleme gerekli.',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.amber)),
                                ),
                              ],
                            ),
                          ),

                        // ---- Nasıl güncellenir? ----
                        if (_phase == _UpdPhase.idle) ...[
                          _label('Nasıl güncellenir?'),
                          _step(1, 'Aşağıdaki Güncelle butonuna bas.', accent),
                          _step(
                              2,
                              'Güncelleme uygulamanın içinde iner, bitince kurulum ekranı otomatik açılır.',
                              accent),
                          _step(3, 'Açılan ekranda Yükle\'ye dokun.', accent),
                          _step(
                              4,
                              'İlk seferde izin isterse izni verip geri dön ve Tekrar dene\'ye bas.',
                              accent),
                          const SizedBox(height: 2),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.verified_user_outlined,
                                  size: 16, color: Colors.greenAccent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                    'Kurulum bitince uygulama yenilenir. Verilerin ve Premium\'un korunur.',
                                    style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.white60)),
                              ),
                            ],
                          ),
                        ],

                        // ---- İndirme ----
                        if (_phase == _UpdPhase.downloading ||
                            _phase == _UpdPhase.installing)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                      value: value, minHeight: 10),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                        _phase == _UpdPhase.installing
                                            ? 'Kurulum başlatılıyor…'
                                            : 'İndiriliyor…',
                                        style: const TextStyle(
                                            fontSize: 13,
                                            color: Colors.white70)),
                                    const Spacer(),
                                    if (_phase == _UpdPhase.downloading)
                                      Text(
                                          hasTotal
                                              ? '%$pct  ·  ${_mb(_received)} / ${_mb(_total)} MB'
                                              : '${_mb(_received)} MB',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white)),
                                  ],
                                ),
                              ],
                            ),
                          ),

                        // ---- Hata ----
                        if (_phase == _UpdPhase.error)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.error_outline_rounded,
                                    size: 18, color: Colors.redAccent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(_err,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: Colors.redAccent)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_phase == _UpdPhase.downloading)
                      TextButton(
                          onPressed: _cancel, child: const Text('İptal')),
                    if (!widget.force && !_busy)
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Sonra')),
                    if (!_busy) ...[
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        autofocus: true,
                        onPressed: _start,
                        icon: Icon(
                            _phase == _UpdPhase.error
                                ? Icons.refresh_rounded
                                : Icons.download_rounded,
                            size: 20),
                        label: Text(_phase == _UpdPhase.error
                            ? 'Tekrar dene'
                            : 'Güncelle'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
