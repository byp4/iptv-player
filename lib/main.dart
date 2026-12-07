import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show
        HttpServer,
        HttpRequest,
        InternetAddress,
        InternetAddressType,
        NetworkInterface,
        ContentType,
        File,
        HandshakeException,
        SocketException,
        gzip,
        Platform,
        Directory;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;
import 'package:android_id/android_id.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide TextField, Text;
import 'package:flutter/material.dart' as fm show TextField, Text;
import 'package:flutter/services.dart'; // YENİ: Landscape için gerekli
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:media3_player/media3_player.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sq;
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

part 'db.dart';
part 'glass.dart';
part 'data.dart';
part 'xtream.dart';
part 'ui.dart';
part 'widgets.dart';
part 'home.dart';
part 'mylist.dart';
part 'home_art.dart';
part 'neon.dart';
part 'browse.dart';
part 'channels.dart';
part 'detail.dart';
part 'meta.dart';
part 'ai.dart';
part 'refresh.dart';
part 'accounts.dart';
part 'account_check.dart';
part 'engine.dart';
part 'settings.dart';
part 'profiles.dart';
part 'stalker.dart';
part 'player.dart';
part 'epg.dart';
part 'guide.dart';
part 'qr.dart';
part 'l10n.dart';
part 'license.dart';
part 'update.dart';

// YENİ: main() fonksiyonu güncellendi (Yatay ekran zorlaması)
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  
  // YENİ: Sadece yatay moda zorla
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  await AppDb.init(); // yalnızca EPG için SQLite
  try {
    final sp = await SharedPreferences.getInstance();
    gIntroOff = sp.getString('s_no_intro') == '1';
    gIntroSoundOff = sp.getString('s_no_intro_sound') == '1';
  } catch (_) {}
  await loadSavedTheme();
  app.init();
  lic.init();
  Future.delayed(const Duration(seconds: 6), () => checkForUpdate());
  app.startConnWatch();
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
      builder: (context, child) =>
          LangScope(notifier: langTick, child: child ?? const SizedBox.shrink()),
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: isNeon ? kNeonSpace : Colors.black,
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

/// Ayarlardan "Açılış animasyonunu kapat" / "Açılış sesini kapat" seçildiyse true
/// (main'de okunur).
bool gIntroOff = false;
bool gIntroSoundOff = false;

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800));
  late final Animation<double> _gateFade = CurvedAnimation(
      parent: _c, curve: const Interval(0.68, 1.0, curve: Curves.easeOut));
  bool _intro = !gIntroOff;
  bool _gate = gIntroOff; // giriş ekranı, animasyonun ortasında arkada kurulur
  bool _skipping = false;
  Player? _snd; // "ta-dum" sesi (media_kit ile, kısa bir dosya)
  bool _sndReady = false;
  bool _sndPlayed = false;

  @override
  void initState() {
    super.initState();
    if (!_intro) return;
    _c.addListener(() {
      if (!_gate && _c.value >= 0.45) setState(() => _gate = true);
      _maybePlay();
    });
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    // Odak sistemine karışmadan: animasyon sırasında herhangi bir tuş onu hızlandırır.
    ServicesBinding.instance.keyboard.addHandler(_onKey);
    if (!gIntroSoundOff) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _prepareSound());
    }
    _c.forward();
  }

  Future<void> _prepareSound() async {
    try {
      final p = Player();
      _snd = p;
      await p.setVolume(100);
      await p.open(Media('asset:///assets/Gen/tadum.wav'), play: false);
      if (!mounted || !_intro) {
        p.dispose();
        _snd = null;
        return;
      }
      _sndReady = true;
      _maybePlay();
    } catch (_) {
      _snd = null;
    }
  }

  // "dum" vuruşu, logonun içine zoom başlarken denk gelsin diye ~%22'de başlar.
  void _maybePlay() {
    if (_sndReady && !_sndPlayed && !_skipping && _c.value >= 0.22) {
      _sndPlayed = true;
      _snd?.play();
    }
  }

  bool _onKey(KeyEvent e) {
    if (!_intro) return false;
    if (e is KeyDownEvent) _skip();
    return true; // alttaki ekrana ulaşmasın
  }

  void _skip() {
    if (!_intro || _skipping) return;
    _skipping = true;
    _snd?.stop();
    _c.animateTo(1.0,
        duration: const Duration(milliseconds: 260), curve: Curves.easeIn);
  }

  void _finish() {
    ServicesBinding.instance.keyboard.removeHandler(_onKey);
    if (mounted) {
      setState(() {
        _intro = false;
        _gate = true;
      });
    }
    // Sesin yankısı bitsin, sonra oynatıcıyı kapat.
    final p = _snd;
    _snd = null;
    if (p != null) Future.delayed(const Duration(seconds: 3), p.dispose);
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_onKey);
    _snd?.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_gate)
          FadeTransition(
            opacity: _intro
                ? _gateFade
                : const AlwaysStoppedAnimation<double>(1.0),
            child: const ProfileGate(),
          )
        else
          // Logo, uygulamanın kendi arka planı üzerinde belirir (siyah kutu yok).
          const Bg(glass: true, scope: false, child: SizedBox.expand()),
        if (_intro)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: _IntroLayer(anim: _c),
            ),
          ),
      ],
    );
  }
}

/// Netflix tarzı açılış: logo uygulamanın arka planında belirir, üzerinden altın bir ışık
/// geçer, sonra kamera logonun içine zoom yapar ve giriş ekranı açılır. Yalnızca şeffaf
/// bir görsel + dönüşüm kullanır (bulanıklık yok): zayıf TV kutularında da akıcı kalır.
class _IntroLayer extends StatelessWidget {
  final Animation<double> anim;
  const _IntroLayer({required this.anim});

  @override
  Widget build(BuildContext context) {
    final side = math.min(MediaQuery.sizeOf(context).shortestSide * 0.60, 300.0);
    final logo = Image.asset(
      'assets/Gen/logo_alpha.png', // arka planı kaldırılmış (şeffaf) logo
      width: side,
      height: side,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.live_tv, size: 96, color: Color(0xFFFFC107)),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        final t = anim.value;
        // 0.00-0.25 belirme | 0.25-0.52 ışık süpürmesi | 0.52-1.00 yakınlaşıp kaybolma
        final appear =
            Curves.easeOutCubic.transform((t / 0.25).clamp(0.0, 1.0));
        final zoom =
            Curves.easeInCubic.transform(((t - 0.52) / 0.48).clamp(0.0, 1.0));
        final sweep = ((t - 0.25) / 0.27).clamp(0.0, 1.0);
        final logoA = appear * (1.0 - ((t - 0.70) / 0.30).clamp(0.0, 1.0));
        final scale = (0.82 + 0.18 * appear) * (1 + 9 * zoom);
        Widget face = logo;
        if (t >= 0.25 && t < 0.55) {
          // Işık süpürmesi (yalnızca ölçek ~1 iken: büyük katman ayırmayı önler).
          face = ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-2.0 + 4.0 * sweep, -0.4),
              end: Alignment(-1.0 + 4.0 * sweep, 0.4),
              colors: const [
                Color(0x00FFFFFF),
                Color(0xB3FFF3C4),
                Color(0x00FFFFFF)
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(r),
            child: logo,
          );
        }
        return Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Logonun arkasında yumuşak altın hâle.
              Opacity(
                opacity: (appear * 0.6 * (1 - zoom)).clamp(0.0, 1.0),
                child: Container(
                  width: side * 1.9,
                  height: side * 1.9,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0x66FFC107), Color(0x00FFC107)],
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: logoA.clamp(0.0, 1.0),
                child: Transform.scale(scale: scale, child: face),
              ),
            ],
          ),
        );
      },
    );
  }
}
