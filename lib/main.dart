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
      vsync: this, duration: const Duration(milliseconds: 1900));
  late final Animation<double> _gateFade = CurvedAnimation(
      parent: _c, curve: const Interval(0.82, 1.0, curve: Curves.easeOut));
  bool _intro = !gIntroOff;
  bool _gate = gIntroOff; // giriş ekranı, animasyonun ortasında arkada kurulur
  bool _skipping = false;
  Player? _snd; // "ta-dum" sesi (media_kit ile, kısa bir dosya)
  bool _sndReady = false;

  @override
  void initState() {
    super.initState();
    if (!_intro) return;
    _c.addListener(() {
      if (!_gate && _c.value >= 0.5) setState(() => _gate = true);
    });
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    // Odak sistemine karışmadan: animasyon sırasında herhangi bir tuş onu hızlandırır.
    ServicesBinding.instance.keyboard.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  // Ses hazır olunca animasyon ve ses AYNI ANDA başlar (vuruş-görüntü eşleşmesi için).
  // Ses hazırlanamazsa ya da geç kalırsa animasyon sessiz başlar.
  Future<void> _start() async {
    if (!gIntroSoundOff) {
      try {
        await _prepareSound().timeout(const Duration(milliseconds: 700));
      } catch (_) {}
    }
    if (!mounted || !_intro || _skipping) return;
    _c.forward();
    if (_sndReady) _snd?.play();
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
    } catch (_) {
      _snd = null;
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
    // Anahtarlar: animasyon bitince alttaki ekran yeniden kurulmasın (durum korunur).
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_intro) const ColoredBox(key: ValueKey('blk'), color: Colors.black),
        if (_gate)
          FadeTransition(
            key: const ValueKey('gate'),
            opacity: _intro
                ? _gateFade
                : const AlwaysStoppedAnimation<double>(1.0),
            child: const ProfileGate(),
          ),
        if (_intro)
          Positioned.fill(
            key: const ValueKey('intro'),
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

/// Açılış animasyonu (siyah ekranda): parlayan bir nokta büyür, altın bir şok halkası
/// logoyu daire şeklinde açığa çıkarır, üzerinden ışık geçer, yıldız parıltıları
/// yanıp söner ve logo sönerek giriş ekranına bırakır. Yalnızca basit çizimler kullanır
/// (bulanıklık yok): zayıf TV kutularında da akıcı kalır.
class _IntroLayer extends StatelessWidget {
  final Animation<double> anim;
  const _IntroLayer({required this.anim});

  // [açı, yarıçap oranı, faz, boyut]
  static const _sparks = <List<double>>[
    [0.2, 0.52, 0.0, 9],
    [0.9, 0.60, 0.3, 6],
    [1.5, 0.48, 0.6, 8],
    [2.1, 0.62, 0.1, 5],
    [2.7, 0.50, 0.8, 9],
    [3.3, 0.58, 0.45, 6],
    [3.9, 0.46, 0.2, 7],
    [4.5, 0.62, 0.7, 5],
    [5.1, 0.54, 0.35, 8],
    [5.7, 0.47, 0.9, 6],
    [0.55, 0.30, 0.5, 5],
    [2.4, 0.28, 0.15, 5],
    [4.2, 0.32, 0.65, 6],
    [5.9, 0.26, 0.05, 5],
  ];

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
        // 0.00-0.26 parlayan nokta | 0.26-0.52 daire açılır (ta-DUM) | 0.52-0.76 ışık
        // süpürmesi + parıltılar | 0.84-1.00 sönme
        final dot = Curves.easeOut.transform((t / 0.26).clamp(0.0, 1.0));
        final rv = ((t - 0.26) / 0.26).clamp(0.0, 1.0);
        final reveal = Curves.easeOutCubic.transform(rv);
        final pop = Curves.easeOutBack.transform(rv);
        final sweep = ((t - 0.52) / 0.24).clamp(0.0, 1.0);
        final out = Curves.easeIn.transform(((t - 0.84) / 0.16).clamp(0.0, 1.0));
        final fade = 1.0 - out;
        final scale = (0.86 + 0.14 * pop) * (1 + 0.08 * out);
        final spark = (((t - 0.46) / 0.10).clamp(0.0, 1.0)) * fade;

        Widget face = logo;
        if (t >= 0.52 && t < 0.78) {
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
        final clipped = reveal < 1.0
            ? ClipPath(
                clipper: _CircleReveal(reveal * side * 0.75),
                clipBehavior: Clip.antiAlias,
                child: face,
              )
            : face;

        return Center(
          child: SizedBox(
            width: side * 1.9,
            height: side * 1.9,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Yumuşak altın hâle.
                Opacity(
                  opacity: ((dot * 0.45 + reveal * 0.35) * fade).clamp(0.0, 1.0),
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
                // Başlangıçtaki parlayan nokta.
                if (reveal < 0.6)
                  Opacity(
                    opacity: (1.0 - reveal / 0.6).clamp(0.0, 1.0),
                    child: Container(
                      width: 6 + 16 * dot,
                      height: 6 + 16 * dot,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFFF3C4),
                        boxShadow: [
                          BoxShadow(
                              color: const Color(0xFFFFC107).withAlpha(200),
                              blurRadius: 10 + 22 * dot),
                        ],
                      ),
                    ),
                  ),
                // Logo + şok halkası (birlikte ölçeklenir).
                Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: scale,
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          clipped,
                          if (reveal > 0.0 && reveal < 1.0)
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _RingPainter(
                                    reveal * side * 0.75, 1.0 - reveal),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Yıldız parıltıları.
                if (spark > 0.0)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SparklePainter(t, spark, side, _sparks),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CircleReveal extends CustomClipper<Path> {
  final double r;
  _CircleReveal(this.r);
  @override
  Path getClip(Size s) =>
      Path()..addOval(Rect.fromCircle(center: s.center(Offset.zero), radius: r));
  @override
  bool shouldReclip(_CircleReveal o) => o.r != r;
}

class _RingPainter extends CustomPainter {
  final double r;
  final double a; // 0..1
  _RingPainter(this.r, this.a);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()..style = PaintingStyle.stroke;
    p
      ..strokeWidth = 12
      ..color = const Color(0xFFFFC107).withAlpha((80 * a).round());
    canvas.drawCircle(c, r, p);
    p
      ..strokeWidth = 3
      ..color = const Color(0xFFFFF3C4).withAlpha((235 * a).round());
    canvas.drawCircle(c, r, p);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.r != r || o.a != a;
}

class _SparklePainter extends CustomPainter {
  final double t;
  final double a; // genel görünürlük 0..1
  final double side;
  final List<List<double>> sparks;
  _SparklePainter(this.t, this.a, this.side, this.sparks);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final k0 = side / 300.0;
    for (final s in sparks) {
      final ph = (t * 3.0 + s[2]) % 1.0;
      final tw = math.pow(math.sin(math.pi * ph), 2).toDouble();
      final alpha = (255 * a * tw).round().clamp(0, 255);
      if (alpha < 8) continue;
      final x = c.dx + math.cos(s[0]) * s[1] * side;
      final y = c.dy + math.sin(s[0]) * s[1] * side;
      final k = s[3] * k0 * (0.6 + 0.4 * tw);
      final path = Path()
        ..moveTo(x, y - k)
        ..quadraticBezierTo(x, y, x + k, y)
        ..quadraticBezierTo(x, y, x, y + k)
        ..quadraticBezierTo(x, y, x - k, y)
        ..quadraticBezierTo(x, y, x, y - k)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFF3C4).withAlpha(alpha));
    }
  }

  @override
  bool shouldRepaint(_SparklePainter o) => o.t != t || o.a != a;
}
