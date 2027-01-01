import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show
        HttpClient,
        HttpServer,
        HttpRequest,
        InternetAddress,
        InternetAddressType,
        NetworkInterface,
        ContentType,
        File,
        HandshakeException,
        HttpException,
        SocketException,
        gzip,
        Platform,
        Directory,
        FileSystemEntity;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show ImageFilter;
import 'package:android_id/android_id.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:crypto/crypto.dart' show md5, sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide TextField, Text;
import 'package:flutter/material.dart' as fm show TextField, Text;
import 'package:flutter/services.dart'; // YENİ: Landscape için gerekli
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'imgcache.dart';
import 'tabler_icons.dart';
import 'package:media3_player/media3_player.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:media_kit_video/media_kit_video.dart' as mkv;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sq;
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';
import 'package:workmanager/workmanager.dart' as wm;

part 'db.dart';
part 'data.dart';
part 'xtream.dart';
part 'ui.dart';
part 'widgets.dart';
part 'home.dart';
part 'mylist.dart';
part 'neon.dart';
part 'black.dart';
part 'glass.dart';
part 'browse.dart';
part 'channels.dart';
part 'detail.dart';
part 'meta.dart';
part 'cinemeta.dart';
part 'browse_split.dart';
part 'ai.dart';
part 'refresh.dart';
part 'accounts.dart';
part 'account_check.dart';
part 'engine.dart';
part 'mpv_engine.dart';
part 'settings.dart';
part 'legal.dart';
part 'profiles.dart';
part 'stalker.dart';
part 'player.dart';
part 'epg.dart';
part 'guide.dart';
part 'qr.dart';
part 'l10n.dart';
part 'license.dart';
part 'update.dart';
part 'bg_epg.dart';

// Ana ekran zemini açılışta bir kez çözülür ve bellekte tutulur: ana ekranın
// ilk karesinde hazırdır, görsel önbelleğinden de atılmaz.
ui.Image? homeBg;

Future<void> loadHomeBg() async {
  try {
    final data = await rootBundle.load('assets/Gen/neon_bg.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(),
        targetWidth: 1672);
    homeBg = (await codec.getNextFrame()).image;
    codec.dispose();
  } catch (_) {}
}

// YENİ: main() fonksiyonu güncellendi (Yatay ekran zorlaması)
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  mk.MediaKit.ensureInitialized();
  // Afiş doku önbelleği: geri dönülen satırlar yeniden çözülmesin (varsayılan 100 MB / 1000).
  PaintingBinding.instance.imageCache
    ..maximumSize = 800
    ..maximumSizeBytes = 180 << 20;
  registerOssLicenses();
  
  // Açılışta seri beklemeler yerine paralel: yön, SQLite (EPG) ve tema birlikte hazırlanır.
  app.init(); // ayarları/hesapları okumaya hemen başlar (beklenmez)
  lic.init();
  if (kPlayBuild) PlayBilling.init();
  await Future.wait([
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]),
    AppDb.init(), // yalnızca EPG için SQLite
    loadSavedTheme(),
    loadHomeBg(),
  ]);
  Future.delayed(const Duration(seconds: 6), () => checkForUpdate());
  app.startConnWatch();
  startBgEpg(); // onay verildiyse arka plan EPG görevi
  runApp(const IptvApp());
}

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: themeTick,
      builder: (context, _, __) => MaterialApp(
      navigatorKey: navKey,
      title: 'Akıncılar IPTV Player',
      scrollBehavior: const _DotScrollBehavior(),
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: const bool.fromEnvironment('PERF'),
      builder: (context, child) =>
          LangScope(notifier: langTick, child: child ?? const SizedBox.shrink()),
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: isBlack
            ? Colors.black
            : isNeon ? kNeonSpace : const Color(0xFF0A0F18),
        colorScheme: ColorScheme.dark(
          primary: kAccent,
          onPrimary: kOnAccent,
          secondary: kAccent,
          onSecondary: kOnAccent,
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: kSheet,
          modalBackgroundColor: kSheet,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          modalElevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
      ),
      home: const Root(),
    ));
  }
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool _splash = true;
  bool _timerDone = false;
  bool _bgReady = false;
  bool _tilesReady = false;
  bool _bgStarted = false;
  bool _legalReady = false;
  bool _forced = false; // bir şey takılırsa en fazla 4 sn sonra yine de aç
  Timer? _forceTimer;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 450), () {
      _timerDone = true;
      _leaveSplash();
    });
    // Arka plan görseli gelmezse yine de aç (en fazla 3 sn bekle).
    Timer(const Duration(milliseconds: 1500), () {
      _bgReady = true;
      _leaveSplash();
    });
    LegalGate.preload().whenComplete(() {
      _legalReady = true;
      _leaveSplash();
    });
    app.addListener(_leaveSplash);
    lic.addListener(_leaveSplash);
    _forceTimer = Timer(const Duration(seconds: 4), () {
      _forced = true;
      _leaveSplash();
    });
  }

  @override
  void dispose() {
    _forceTimer?.cancel();
    app.removeListener(_leaveSplash);
    lic.removeListener(_leaveSplash);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bgStarted) return;
    _bgStarted = true;
    // Neon zemin görseli (Image.asset ile aynı önbellek anahtarı: cacheWidth 1672)
    // splash sırasında çözülsün; profil ekranı açılınca siyah ekran görünmesin.
    precacheImage(
      ResizeImage(
          AssetImage(isNeon
              ? 'assets/Gen/neon_bg.webp'
              : 'assets/Gen/glass_bg.webp'),
          // Ekranda kullanılan genişlikle aynı olmalı, yoksa ikinci kez yüklenir.
          width: isNeon ? 1672 : 1280),
      context,
      onError: (_, __) {},
    ).whenComplete(() {
      _bgReady = true;
      _leaveSplash();
    });
    _warmHomeTiles(context).whenComplete(() {
      _tilesReady = true;
      _leaveSplash();
    });
  }

  // Ana ekran kartlarının görselleri splash sırasında çözülür; ana ekranın
  // ilk karesinde hazır olurlar. Yalnızca seçili temanın görselleri yüklenir.
  Future<void> _warmHomeTiles(BuildContext context) async {
    var tries = 0;
    while (!app.ready && tries++ < 60) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    if (!mounted) return;
    final en = isEn ? '_en' : '';
    final names = <String>[
      for (final id in const ['live', 'movie', 'series'])
        if (isBlack) ...[
          'black_$id.webp',
          'black_${id}_rim.webp',
        ] else ...[
          'pic_$id$en.webp',
          'pic_${id}_focus.webp',
          // Filmler kartının yansıma şeridi yok.
          if (id != 'movie') 'pic_${id}_refl.webp',
        ],
    ];
    // Sırayla değil, hepsi birlikte çözülür.
    await Future.wait([
      for (final name in names)
        precacheImage(AssetImage('assets/Gen/$name'), context,
            onError: (_, __) {}),
    ]);
  }

  void _leaveSplash() {
    final ready = _timerDone && _bgReady && _legalReady && _tilesReady && app.ready && lic.loaded;
    if (mounted && _splash && (ready || _forced)) {
      _forceTimer?.cancel();
      setState(() => _splash = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Logodan ilk ekrana tek ve yumuşak bir geçiş (zemin siyah kalır).
    return ColoredBox(
      color: Colors.black,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        switchInCurve: Curves.easeIn,
        child: _splash
            ? const _Splash()
            : const LegalGate(child: ProfileGate()),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Image.asset(
          'assets/gen/logo.png',
          width: 220,
          height: 220,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.live_tv, size: 96, color: Color(0xFFFFC107)),
        ),
      ),
    );
  }
}
// Sığmayan her dikey listede sağ kenarda noktalar (profil avatar ekranındaki gibi).
class _DotScrollBehavior extends MaterialScrollBehavior {
  const _DotScrollBehavior();

  @override
  Widget buildScrollbar(
      BuildContext context, Widget child, ScrollableDetails details) {
    if (axisDirectionToAxis(details.direction) != Axis.vertical) return child;
    return _ScrollDots(child: child);
  }
}

class _ScrollDots extends StatefulWidget {
  final Widget child;
  const _ScrollDots({required this.child});
  @override
  State<_ScrollDots> createState() => _ScrollDotsState();
}

class _ScrollDotsState extends State<_ScrollDots> {
  // (nokta sayısı, büyük nokta); yalnızca noktalar yeniden çizilir, liste değil.
  final _v = ValueNotifier<(int, int)>((0, 0));

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  bool _set(ScrollMetrics m, int depth) {
    if (depth != 0 || m.axis != Axis.vertical) return false;
    var next = (0, 0);
    if (m.maxScrollExtent > 1 && m.viewportDimension > 80) {
      final n = ((m.maxScrollExtent / m.viewportDimension).ceil() + 2)
          .clamp(3, 9)
          .toInt();
      final at = (m.pixels / m.maxScrollExtent * (n - 1))
          .round()
          .clamp(0, n - 1)
          .toInt();
      next = (n, at);
    }
    if (next != _v.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _v.value = next;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => _set(n.metrics, n.depth),
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) => _set(n.metrics, n.depth),
              child: widget.child,
            ),
          ),
          Positioned(
            right: 3,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: ValueListenableBuilder<(int, int)>(
                valueListenable: _v,
                builder: (context, v, _) => Center(
                  widthFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 8,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < v.$1; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 3),
                              width: i == v.$2 ? 7 : 4.5,
                              height: i == v.$2 ? 7 : 4.5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i == v.$2
                                    ? const Color(0xFFE6ECF8)
                                    : const Color(0x66FFFFFF),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}
