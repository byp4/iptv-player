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
const String _kAppPackage = 'com.akincilarplayer.iptvplayer';

// Tam sürüm adı (ör. 0.8.57). Derlemede --dart-define=BUILD_NAME=... ile verilir.
const String kBuildName = String.fromEnvironment('BUILD_NAME', defaultValue: '0.8.0');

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

class _UpdFail implements Exception {
  final String msg;
  _UpdFail(this.msg);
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

  Widget _label(String t, Color accent, IconData icon) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Text(t,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Colors.white60)),
          ],
        ),
      );

  Widget _chip(String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(t,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
      );

  // Zaman çizgisi tarzı adım satırı (daire + bağlantı çizgisi).
  Widget _stepRow(
      IconData icon, String title, String sub, Color accent, bool last) {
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
                    color: accent.withOpacity(0.16),
                    border:
                        Border.all(color: accent.withOpacity(0.6), width: 1.5),
                  ),
                  child: Icon(icon, size: 16, color: accent),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: accent.withOpacity(0.22),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 1),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 12, height: 1.3, color: Colors.white60)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Sol panel: ikon, başlık, sürüm ve yenilikler.
  Widget _hero(Color accent) {
    final onP = Theme.of(context).colorScheme.onPrimary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withOpacity(0.20), accent.withOpacity(0.04)],
        ),
        border: Border.all(color: accent.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withOpacity(0.35), width: 1.5),
                ),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent, accent.withOpacity(0.55)],
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: accent.withOpacity(0.5),
                          blurRadius: 22,
                          spreadRadius: 1),
                    ],
                  ),
                  child: Icon(Icons.system_update_alt_rounded,
                      color: onP, size: 28),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.force ? 'Güncelleme gerekli' : 'Yeni sürüm var',
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _chip('YENİ', accent, kOnAccent),
                        _chip('Sürüm ${widget.name}', accent.withOpacity(0.2),
                            Color.lerp(accent, Colors.white, 0.45)!),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            _label('Yenilikler', accent, Icons.auto_awesome),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.28),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(widget.notes,
                  style: const TextStyle(
                      fontSize: 14, height: 1.4, color: Colors.white)),
            ),
          ],
        ],
      ),
    );
  }

  // Sağ panel: adımlar / indirme durumu / hata.
  Widget _rightPanel(Color accent, double? value, bool hasTotal, int pct) {
    if (_phase == _UpdPhase.downloading || _phase == _UpdPhase.installing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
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
                    style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        color: accent)),
                const Spacer(),
                if (_phase == _UpdPhase.downloading)
                  Text(
                      hasTotal
                          ? '${_mb(_received)} / ${_mb(_total)} MB'
                          : '${_mb(_received)} MB',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: value, minHeight: 12),
            ),
            const SizedBox(height: 10),
            Text(
                _phase == _UpdPhase.installing
                    ? 'Kurulum başlatılıyor…'
                    : 'İndiriliyor…',
                style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ],
        ),
      );
    }
    if (_phase == _UpdPhase.error) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 22, color: Colors.redAccent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_err,
                  style: const TextStyle(
                      fontSize: 13.5, height: 1.4, color: Colors.redAccent)),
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
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Icon(Icons.info_outline_rounded, size: 16, color: Colors.amber),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Devam etmek için bu güncelleme gerekli.',
                      style: TextStyle(fontSize: 13, color: Colors.amber)),
                ),
              ],
            ),
          ),
        _label('Nasıl güncellenir?', accent, Icons.route_rounded),
        _stepRow(Icons.touch_app_rounded, 'Güncelle\'ye bas',
            'Yeni sürüm uygulamanın içinde iner.', accent, false),
        _stepRow(Icons.install_mobile_rounded, 'Yükle\'ye dokun',
            'İndirme bitince kurulum ekranı otomatik açılır.', accent, false),
        _stepRow(
            Icons.shield_outlined,
            'İzin isterse onayla',
            'İlk seferde izin isterse izni verip geri dön ve Tekrar dene\'ye bas.',
            accent,
            false),
        _stepRow(
            Icons.check_circle_outline_rounded,
            'Hazır!',
            'Uygulama yenilenir; verilerin ve Premium\'un korunur.',
            accent,
            true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final hasTotal = _total > 0;
    final double? value = _phase == _UpdPhase.installing
        ? 1.0
        : (hasTotal ? (_received / _total).clamp(0.0, 1.0) : null);
    final pct = hasTotal ? (value! * 100).floor() : 0;
    final wide = MediaQuery.of(context).size.width >= 560;

    final left = _hero(accent);
    final right = _rightPanel(accent, value, hasTotal, pct);
    final body = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: left),
              const SizedBox(width: 18),
              Expanded(flex: 6, child: right),
            ],
          )
        : Column(children: [left, const SizedBox(height: 14), right]);

    return PopScope(
      canPop: !widget.force && !_busy,
      child: Dialog(
        backgroundColor: const Color(0xFF121214),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: accent.withOpacity(0.28)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Stack(
            children: [
              Positioned(
                top: -70,
                left: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        accent.withOpacity(0.22),
                        accent.withOpacity(0.0),
                      ]),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: SingleChildScrollView(child: body)),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (_phase == _UpdPhase.downloading)
                          TextButton(
                              onPressed: _cancel, child: const Text('İptal')),
                        if (!widget.force && !_busy)
                          TextButton(
                              // Kumandayla üstüne gelince (odak) kırmızı.
                              style: ButtonStyle(
                                backgroundColor:
                                    WidgetStateProperty.resolveWith((st) =>
                                        st.contains(WidgetState.focused)
                                            ? const Color(0xFFE5484D)
                                            : null),
                                foregroundColor:
                                    WidgetStateProperty.resolveWith((st) =>
                                        st.contains(WidgetState.focused)
                                            ? Colors.white
                                            : null),
                              ),
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Sonra')),
                        if (!_busy) ...[
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            autofocus: true,
                            // Kumandayla üstüne gelince (odak) yeşil.
                            style: ButtonStyle(
                              backgroundColor:
                                  WidgetStateProperty.resolveWith((st) =>
                                      st.contains(WidgetState.focused)
                                          ? const Color(0xFF22A559)
                                          : null),
                              foregroundColor:
                                  WidgetStateProperty.resolveWith((st) =>
                                      st.contains(WidgetState.focused)
                                          ? Colors.white
                                          : null),
                            ),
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
            ],
          ),
        ),
      ),
    );
  }
}
