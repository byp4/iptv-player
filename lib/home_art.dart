part of 'main.dart';

// Ana ekran kartlarının arka plan görselleri. Fotoğraf dosyası gerekmez:
// hepsi kodla çizilir ve hafifçe bulanıklaştırılır.

/// Canlı TV: bulanık haber stüdyosu (ekranlar, ışıklar, masa, spiker).
class StudioArt extends StatelessWidget {
  const StudioArt({super.key});
  @override
  Widget build(BuildContext context) =>
      _BakedArt(painter: _StudioPainter());
}

/// Canlı TV: stüdyo çizimi + listedeki kanal logoları (çok düşük çözünürlük,
/// büyütülünce kendiliğinden bulanık görünür; çalışma anında filtre yok).
class LiveArt extends StatelessWidget {
  final List<String> urls;
  const LiveArt({super.key, this.urls = const []});
  @override
  Widget build(BuildContext context) {
    const rows = 3, cols = 4;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const StudioArt(),
          if (urls.length >= 4)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  for (int r = 0; r < rows; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (int c = 0; c < cols; c++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: HomeImg(
                                  url: urls[(r * cols + c) % urls.length],
                                  cacheWidth: 28,
                                  fit: BoxFit.contain,
                                  translucent: true,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StudioPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final all = Offset.zero & s;
    c.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1730), Color(0xFF16305A), Color(0xFF0A1226)],
        ).createShader(all),
    );

    final rnd = math.Random(7);

    // Arka duvardaki ekranlar
    for (int i = 0; i < 7; i++) {
      final rw = w * (0.10 + rnd.nextDouble() * 0.08);
      final rh = h * (0.10 + rnd.nextDouble() * 0.10);
      final x = w * (0.04 + i * 0.135);
      final y = h * (0.10 + rnd.nextDouble() * 0.18);
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, rw, rh), const Radius.circular(5));
      c.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xBF2F6BFF), Color(0x8C7FC4FF)],
          ).createShader(r.outerRect),
      );
    }

    // Üstte kırmızı "yayında" etiketleri
    final red = Paint()..color = const Color(0xFFD32F2F);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.04, h * 0.045, w * 0.13, h * 0.028),
            const Radius.circular(3)),
        red);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.83, h * 0.045, w * 0.13, h * 0.028),
            const Radius.circular(3)),
        red);

    // Bokeh ışıkları
    for (int i = 0; i < 20; i++) {
      final p = Offset(w * rnd.nextDouble(), h * (0.05 + rnd.nextDouble() * 0.5));
      final r = h * (0.015 + rnd.nextDouble() * 0.035);
      c.drawCircle(
        p,
        r,
        Paint()
          ..color = (i.isEven ? const Color(0x338FC8FF) : const Color(0x33FFE9B8)),
      );
    }

    // Spiker (arkada, masanın arkasında)
    final cx = w * 0.5;
    final deskTop = h * 0.74;
    final torso = RRect.fromRectAndCorners(
      Rect.fromLTWH(cx - w * 0.15, h * 0.56, w * 0.30, deskTop - h * 0.56 + 4),
      topLeft: Radius.circular(w * 0.09),
      topRight: Radius.circular(w * 0.09),
    );
    c.drawRRect(torso, Paint()..color = const Color(0xFF1A2236));
    final shirt = Path()
      ..moveTo(cx - w * 0.035, h * 0.56)
      ..lineTo(cx + w * 0.035, h * 0.56)
      ..lineTo(cx, h * 0.68)
      ..close();
    c.drawPath(shirt, Paint()..color = const Color(0xFFE8ECF4));
    final tie = Path()
      ..moveTo(cx - w * 0.01, h * 0.60)
      ..lineTo(cx + w * 0.01, h * 0.60)
      ..lineTo(cx + w * 0.014, h * 0.72)
      ..lineTo(cx - w * 0.014, h * 0.72)
      ..close();
    c.drawPath(tie, Paint()..color = const Color(0xFF2B3A6B));
    c.drawRect(
        Rect.fromLTWH(cx - w * 0.018, h * 0.52, w * 0.036, h * 0.05),
        Paint()..color = const Color(0xFFB98F73));
    c.drawCircle(Offset(cx, h * 0.47), h * 0.075,
        Paint()..color = const Color(0xFFC9A184));
    c.drawArc(
      Rect.fromCircle(center: Offset(cx, h * 0.465), radius: h * 0.078),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFF2A2018),
    );

    // Masa
    final desk = Rect.fromLTWH(0, deskTop, w, h - deskTop);
    c.drawRect(
      desk,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C4C8C), Color(0xFF0B1E3D)],
        ).createShader(desk),
    );
    c.drawRect(Rect.fromLTWH(0, deskTop, w, h * 0.022),
        Paint()..color = const Color(0xAA6FB1FF));

    // Alt bant (kırmızı / beyaz)
    c.drawRect(Rect.fromLTWH(w * 0.05, h * 0.86, w * 0.9, h * 0.05),
        Paint()..color = const Color(0x66000000));
    c.drawRect(Rect.fromLTWH(w * 0.05, h * 0.86, w * 0.14, h * 0.05), red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Filmler / Diziler: listendeki gerçek afişler yan yana (çok düşük çözünürlükte
/// yüklenir); afiş yoksa (veya yüklenene kadar) çizilmiş silüetler görünür.
class PosterArt extends StatelessWidget {
  final bool movie;
  final List<String> urls;
  const PosterArt({super.key, required this.movie, this.urls = const []});
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _BakedArt(painter: _PostersPainter(movie)),
          if (urls.length >= 3)
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final u in urls.take(6))
                  Expanded(
                    child: HomeImg(key: ValueKey(u), url: u, cacheWidth: 48),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PostersPainter extends CustomPainter {
  final bool movie;
  const _PostersPainter(this.movie);

  static const _mv = [
    Color(0xFF5A1A1A),
    Color(0xFF16275A),
    Color(0xFF3A2358),
    Color(0xFF123B52),
    Color(0xFF5A3B14),
    Color(0xFF26263A),
  ];
  static const _sr = [
    Color(0xFF1F4036),
    Color(0xFF2E2E52),
    Color(0xFF16313F),
    Color(0xFF45243F),
    Color(0xFF1F3F52),
    Color(0xFF52300F),
  ];

  void _figure(Canvas c, double cx, double bottom, double fh, Paint p) {
    final headR = fh * 0.085;
    final shoulder = fh * 0.17;
    final waist = fh * 0.10;
    c.drawCircle(Offset(cx, bottom - fh + headR), headR, p);
    final body = Path()
      ..moveTo(cx - shoulder, bottom - fh * 0.78)
      ..lineTo(cx + shoulder, bottom - fh * 0.78)
      ..lineTo(cx + waist, bottom)
      ..lineTo(cx - waist, bottom)
      ..close();
    c.drawPath(body, p);
  }

  @override
  void paint(Canvas c, Size s) {
    const n = 6;
    final pw = s.width / n;
    final tints = movie ? _mv : _sr;
    final rnd = math.Random(movie ? 11 : 23);
    final dark = Paint()..color = const Color(0xEE05070A);

    for (int i = 0; i < n; i++) {
      final r = Rect.fromLTWH(i * pw, 0, pw, s.height);
      final t = tints[i];
      c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(t, Colors.white, 0.18)!, t, Colors.black],
          ).createShader(r),
      );
      final glowC = Offset(r.center.dx, s.height * 0.32);
      c.drawCircle(
        glowC,
        pw * 0.8,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
          ).createShader(Rect.fromCircle(center: glowC, radius: pw * 0.8)),
      );

      if (!movie && i.isOdd) {
        // Şehir silueti
        const cols = 6;
        final bw = pw / cols;
        for (int k = 0; k < cols; k++) {
          final bh = s.height * (0.18 + rnd.nextDouble() * 0.38);
          c.drawRect(
              Rect.fromLTWH(i * pw + k * bw, s.height - bh, bw + 1, bh), dark);
        }
      } else if (movie && i == 3) {
        // Uzay gemisi
        final p = Path()
          ..moveTo(i * pw + pw * 0.15, s.height * 0.42)
          ..lineTo(i * pw + pw * 0.85, s.height * 0.30)
          ..lineTo(i * pw + pw * 0.55, s.height * 0.46)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xCCB9C4D0));
        _figure(c, r.center.dx, s.height, s.height * 0.42, dark);
      } else {
        final count = (i % 3 == 0) ? 3 : (i % 2 == 0 ? 2 : 1);
        for (int k = 0; k < count; k++) {
          final fx = r.left + pw * (count == 1 ? 0.5 : (0.2 + 0.6 * k / (count - 1)));
          final fh = s.height * (0.40 + rnd.nextDouble() * 0.18);
          _figure(c, fx, s.height, fh, dark);
        }
      }

      // Afişler arası ince ayırıcı
      c.drawRect(Rect.fromLTWH(i * pw, 0, 1.5, s.height),
          Paint()..color = const Color(0x66000000));
    }
  }

  @override
  bool shouldRepaint(covariant _PostersPainter old) => old.movie != movie;
}

// ------------------------------------------------- GÖRSEL ÖNBELLEĞİ (ana ekran)
// Ana ekrandaki afiş/logo görselleri bir kez indirilir, cihazın önbellek
// klasörüne yazılır; sonraki açılışlarda internet gerekmez. İndirmeler aynı
// anda en fazla 2 tane çalışır ve ilk açılış animasyonu bittikten sonra başlar.

class HomeImgCache {
  static final Map<String, Future<File?>> _pending = {};
  static int _running = 0;
  static final List<Completer<void>> _waiters = [];
  static Future<void>? _gate;

  static Future<void> _acquire() async {
    while (_running >= 2) {
      final c = Completer<void>();
      _waiters.add(c);
      await c.future;
    }
    _running++;
  }

  static void _release() {
    _running--;
    if (_waiters.isNotEmpty) _waiters.removeAt(0).complete();
  }

  static String _hash(String s) {
    var h1 = 0x811c9dc5;
    var h2 = 0x2166136;
    for (final u in s.codeUnits) {
      h1 = ((h1 ^ u) * 0x01000193) & 0xFFFFFFFF;
      h2 = ((h2 + u) * 0x5bd1e995) & 0xFFFFFFFF;
      h2 ^= h2 >> 13;
    }
    return '${h1.toRadixString(16)}${h2.toRadixString(16)}';
  }

  static Future<File?> get(String url) {
    final f = _pending.putIfAbsent(url, () => _fetch(url));
    f.then((v) {
      if (v == null) _pending.remove(url); // başarısızsa sonra tekrar denenebilsin
    });
    return f;
  }

  static Future<File?> _fetch(String url) async {
    try {
      final d = await getTemporaryDirectory();
      final f = File('${d.path}/home_art_${_hash(url)}.img');
      if (await f.exists() && await f.length() > 0) return f;
      _gate ??= Future.delayed(const Duration(milliseconds: 1500));
      await _gate;
      await _acquire();
      try {
        final res =
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
        if (res.statusCode != 200) return null;
        final n = res.bodyBytes.length;
        if (n == 0 || n > 8 * 1024 * 1024) return null; // çok büyük görseli atla
        await f.writeAsBytes(res.bodyBytes);
        return f;
      } finally {
        _release();
      }
    } catch (_) {
      return null;
    }
  }
}

class HomeImg extends StatefulWidget {
  final String url;
  final int cacheWidth;
  final BoxFit fit;
  final bool translucent;
  const HomeImg({
    super.key,
    required this.url,
    required this.cacheWidth,
    this.fit = BoxFit.cover,
    this.translucent = false,
  });
  @override
  State<HomeImg> createState() => _HomeImgState();
}

class _HomeImgState extends State<HomeImg> {
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeImg old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _file = null;
      _load();
    }
  }

  Future<void> _load() async {
    final url = widget.url;
    final f = await HomeImgCache.get(url);
    if (!mounted || url != widget.url || f == null) return;
    setState(() => _file = f);
  }

  @override
  Widget build(BuildContext context) {
    final f = _file;
    if (f == null) return const SizedBox.shrink();
    return Image.file(
      f,
      fit: widget.fit,
      cacheWidth: widget.cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      color: widget.translucent ? const Color(0x99FFFFFF) : null,
      colorBlendMode: widget.translucent ? BlendMode.modulate : null,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}

// Çizimleri bir kez küçük bir resme (boyutun ~1/4'ü) çevirir ve onu gösterir.
// Büyütülünce yumuşak/bulanık görünür; çalışma anında bulanıklık filtresi
// ya da yeniden çizim yoktur.
class _BakedArt extends StatefulWidget {
  final CustomPainter painter;
  const _BakedArt({required this.painter});
  @override
  State<_BakedArt> createState() => _BakedArtState();
}

class _BakedArtState extends State<_BakedArt> {
  ui.Image? _img;
  String _key = '';
  int _token = 0;

  Future<void> _bake(int w, int h) async {
    final my = ++_token;
    try {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      widget.painter.paint(c, Size(w.toDouble(), h.toDouble()));
      final pic = rec.endRecording();
      final img = await pic.toImage(w, h);
      pic.dispose();
      if (!mounted || my != _token) {
        img.dispose();
        return;
      }
      final old = _img;
      setState(() => _img = img);
      old?.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    _token++;
    _img?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth / 4).round().clamp(40, 360);
      final h = (box.maxHeight / 4).round().clamp(40, 360);
      final k = '$w' 'x' '$h';
      if (k != _key) {
        _key = k;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _bake(w, h);
        });
      }
      final img = _img;
      if (img == null) return const ColoredBox(color: Color(0xFF0B1220));
      return SizedBox.expand(
        child: RawImage(
          image: img,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        ),
      );
    });
  }
}
