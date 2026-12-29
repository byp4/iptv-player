part of 'main.dart';

// Uygulama kapalıyken EPG güncelleme (Android WorkManager).
// Yalnızca kullanıcı onay verirse çalışır ('epg_bg' = 1); onay yoksa eski davranış aynen sürer.

const String _kBgEpgName = 'akincilar_epg_bg';
const String _kBgEpgTask = 'epgRefresh';

/// WorkManager bu fonksiyonu ayrı bir arka plan isolate'ında çağırır.
@pragma('vm:entry-point')
void bgEpgDispatcher() {
  wm.Workmanager().executeTask((task, inputData) async {
    try {
      await _bgEpgRun();
    } catch (e) {
      await _bgEpgNote('hata: $e');
    }
    return true; // başarısız olsa da sıradaki periyotta yeniden denenir
  });
}

Future<void> _bgEpgNote(String text) async {
  final p = await SharedPreferences.getInstance();
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  await p.setString('s_epg_bg_info',
      '${two(n.day)}.${two(n.month)} ${two(n.hour)}:${two(n.minute)} • $text');
}

bool _freshFile(String path, Duration d) {
  try {
    final f = File(path);
    return f.existsSync() &&
        DateTime.now().difference(f.lastModifiedSync()) < d;
  } catch (_) {
    return false;
  }
}

Future<void> _bgEpgRun() async {
  await app.init();
  if (!app.b('epg_bg')) return;
  await AppDb.initBackground();
  if (!AppDb.ok) {
    await _bgEpgNote('veritabanı açılamadı');
    return;
  }
  // Uygulama ekrandayken ya da başka bir güncelleme sürerken karışma
  // (Stalker portalı yeni oturum açılınca açık olanı düşürebilir).
  if (_freshFile('${AppDb.path}.fg', const Duration(minutes: 12)) ||
      _freshFile('${AppDb.path}.running', const Duration(hours: 1))) {
    return;
  }

  // Son kullanılan profilin etkin listesi.
  final p = await SharedPreferences.getInstance();
  app.profileId = app.lastProfileId;
  app.activeId = p.getString('active_${app.profileId}');
  final a = app.active;
  if (a == null) {
    await _bgEpgNote('etkin liste bulunamadı');
    return;
  }
  EpgService.headless = true;
  await _bgEpgNote(await EpgService.refreshHeadless(a));
}

/// Onaya göre görevi kurar ya da kaldırır.
Future<void> applyBgEpg() async {
  try {
    await wm.Workmanager().initialize(bgEpgDispatcher);
    if (app.b('epg_bg')) {
      await wm.Workmanager().registerPeriodicTask(
        _kBgEpgName,
        _kBgEpgTask,
        frequency: const Duration(hours: 6),
        initialDelay: const Duration(minutes: 20),
        constraints: wm.Constraints(networkType: wm.NetworkType.connected),
        existingWorkPolicy: wm.ExistingPeriodicWorkPolicy.update,
      );
    } else {
      await wm.Workmanager().cancelByUniqueName(_kBgEpgName);
    }
  } catch (e) {
    AppDb.lastError = 'arka plan EPG: $e';
  }
}

/// Uygulama ekrandayken işaret bırakır; geri dönülünce arka planda gelen rehberi bağlar.
class _BgEpgGuard with WidgetsBindingObserver {
  Timer? _beat;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _foreground();
  }

  void _foreground() {
    _beat?.cancel();
    _mark();
    _beat = Timer.periodic(const Duration(minutes: 5), (_) {
      _mark();
      _sync();
    });
  }

  void _mark() {
    if (!app.b('epg_bg') || AppDb.path.isEmpty) return;
    File('${AppDb.path}.fg')
        .writeAsString('1')
        .then((_) {}, onError: (_) {});
  }

  void _sync() {
    if (app.b('epg_bg')) EpgService.syncFromDb();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground();
      _sync();
      EpgService.ensureFresh(); // uygulamaya dönünce rehber eksik / eskiyse tamamla
    } else if (state == AppLifecycleState.paused) {
      _beat?.cancel();
      if (AppDb.path.isNotEmpty) {
        File('${AppDb.path}.fg').delete().then((_) {}, onError: (_) {});
      }
    }
  }
}

final _bgEpgGuard = _BgEpgGuard();

Future<void> startBgEpg() async {
  var tries = 0;
  while (!app.ready && tries++ < 100) {
    await Future.delayed(const Duration(milliseconds: 100));
  }
  _bgEpgGuard.start();
  if (app.b('epg_bg')) await applyBgEpg();
}

/// Ayarlar > IPTV: kullanıcıdan onay ister.
Future<void> askBgEpg(BuildContext context) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => _GlassDialog(
      title: const Text('EPG arka planda güncellensin mi?'),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Text(
              'Uygulama kapalıyken rehber yaklaşık 6 saatte bir güncellenir. İnternet ve pil kullanır.'),
        ),
        ListTile(
          autofocus: true,
          leading: const Icon(Icons.check),
          title: const Text('Evet, arka planda güncellensin'),
          onTap: () => Navigator.pop(ctx, true),
        ),
        ListTile(
          leading: const Icon(Icons.close),
          title: const Text('Hayır, eski şekilde devam et'),
          onTap: () => Navigator.pop(ctx, false),
        ),
      ],
    ),
  );
  if (yes == null) return; // geri tuşu: değişiklik yok
  await app.setB('epg_bg', yes);
  await applyBgEpg();
  if (yes) _bgEpgGuard._mark();
}
