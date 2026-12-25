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
import 'package:crypto/crypto.dart' show sha256;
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
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: const bool.fromEnvironment('PERF'),
      builder: (context, child) =>
          LangScope(notifier: langTick, child: child ?? const SizedBox.shrink()),
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: isNeon ? kNeonSpace : const Color(0xFF0A0F18),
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
  bool _bgStarted = false;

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
          width: 1672),
      context,
      onError: (_, __) {},
    ).whenComplete(() {
      _bgReady = true;
      _leaveSplash();
    });
    _warmHomeTiles(context);
  }

  // Ana ekran kartlarının büyük görselleri splash/profil ekranı açıkken çözülür;
  // ana ekran açılınca kartlar boş görünmesin.
  Future<void> _warmHomeTiles(BuildContext context) async {
    var tries = 0;
    while (!app.ready && tries++ < 60) {
      await Future.delayed(const Duration(milliseconds: 50));
    }
    if (!mounted) return;
    final scr = MediaQuery.of(context).size;
    final wide = scr.height < 480 && scr.width / scr.height > 1.9;
    final en = isEn ? '_en' : '';
    final w = wide ? '_w' : '';
    for (final id in const ['live', 'movie', 'series']) {
      for (final name in [
        'pic_$id$w$en.webp',
        'pic_$id${w}_focus.webp',
        'pic_$id${w}_refl.webp',
      ]) {
        if (!mounted) return;
        await precacheImage(AssetImage('assets/Gen/$name'), context,
            onError: (_, __) {});
      }
    }
  }

  void _leaveSplash() {
    if (mounted && _splash && _timerDone && _bgReady) {
      setState(() => _splash = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _splash
        ? const _Splash()
        : const LegalGate(child: ProfileGate());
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