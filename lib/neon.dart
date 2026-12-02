part of 'main.dart';

// ======================================================================
//  NEON TASARIM SİSTEMİ
//  Ana ekran görseli referans alındı: koyu lacivert-mor zemin, mor→mavi cam
//  paneller, neon kenar ışıması, sarı "DENEME" rozeti, kırmızı hediye/profil
//  düğmesi. Tema olarak 'neon' seçiliyken (varsayılan) kullanılır.
// ======================================================================

const kNeonSpace = Color(0xFF04051A);
const kNeonViolet = Color(0xFFA855F7);
const kNeonIndigo = Color(0xFF6366F1);
const kNeonBlue = Color(0xFF3B82F6);
const kNeonCyan = Color(0xFF22D3EE);
const kNeonLilac = Color(0xFFB9A8FF);
const kNeonMuted = Color(0xFF9AA3D6);

bool get isNeon => curTheme.id == 'neon';

// Cam yüzey dolguları ve kenarlıkları
const kNeonGlass = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF151A4E), Color(0xFF0C0F33)],
);
const kNeonGlassFocus = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF232A7A), Color(0xFF151A55)],
);
const kNeonEdge = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0x886D4BFF), Color(0x883B82F6)],
);
const kNeonEdgeFocus = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFFFFFFF), Color(0xFFB9C8FF)],
);

// ------------------------------------------------------------------ ZEMİN

class NeonBackdrop extends StatelessWidget {
  final Widget child;
  const NeonBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF05061E), Color(0xFF070826), Color(0xFF0A0624)],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-0.85, -0.9),
                      radius: 0.95,
                      colors: [Color(0x401E4FFF), Color(0x001E4FFF)],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.9, 1.05),
                      radius: 0.95,
                      colors: [Color(0x40A020F0), Color(0x00A020F0)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

// ------------------------------------------------- YÜZEY + GRADYAN KENARLIK

class _NeonStroke extends CustomPainter {
  final double radius;
  final double width;
  final Gradient gradient;
  const _NeonStroke(this.radius, this.width, this.gradient);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(
        rect.deflate(width / 2), Radius.circular(radius));
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..shader = gradient.createShader(rect));
    // İnce iç parlama: cam kenarı hissi
    final inner = radius > width + 1 ? radius - width - 1 : 0.0;
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(width + 1), Radius.circular(inner)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x18FFFFFF));
  }

  @override
  bool shouldRepaint(_NeonStroke o) =>
      o.radius != radius || o.width != width || o.gradient != gradient;
}

class NeonSurface extends StatelessWidget {
  final double radius;
  final Gradient fill;
  final Gradient border;
  final double borderWidth;
  final Color? glow;
  final double glowBlur;
  final Widget? child;
  const NeonSurface({
    super.key,
    required this.radius,
    required this.fill,
    required this.border,
    this.borderWidth = 1.6,
    this.glow,
    this.glowBlur = 18,
    this.child,
  });
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: fill,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: glow == null
            ? null
            : [BoxShadow(color: glow!, blurRadius: glowBlur)],
      ),
      child: CustomPaint(
        foregroundPainter: _NeonStroke(radius, borderWidth, border),
        child: child,
      ),
    );
  }
}

/// Odaklanabilir neon düğme (üst çubuk hapları, profil, yapay zeka, deneme rozeti).
class NeonButton extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final Gradient fill;
  final Gradient border;
  final Color? glow;
  final EdgeInsets padding;
  final bool autofocus;
  const NeonButton({
    super.key,
    required this.onTap,
    required this.child,
    required this.radius,
    required this.fill,
    required this.border,
    this.glow,
    this.padding = EdgeInsets.zero,
    this.autofocus = false,
  });
  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _f ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 120),
      child: NeonSurface(
        radius: widget.radius,
        fill: widget.fill,
        border: _f ? kNeonEdgeFocus : widget.border,
        borderWidth: _f ? 3 : 1.6,
        glow: _f ? const Color(0x99B9C8FF) : widget.glow,
        glowBlur: _f ? 22 : 14,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            borderRadius: BorderRadius.circular(widget.radius),
            onFocusChange: (v) => setState(() => _f = v),
            onTap: widget.onTap,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ ANA SAYFA KARTI

class _TileSpec {
  final Gradient fill;
  final Gradient border;
  final Color glow;
  final CustomPainter painter;
  const _TileSpec(this.fill, this.border, this.glow, this.painter);
}

_TileSpec _tileSpec(String id) {
  switch (id) {
    case 'live':
      return const _TileSpec(
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7B2FF2), Color(0xFF3B2BC4), Color(0xFF1B3FD0)],
        ),
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC084FC), Color(0xFF6366F1), Color(0xFF38BDF8)],
        ),
        Color(0x667C3AED),
        _LiveArtPainter(),
      );
    case 'movie':
      return const _TileSpec(
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF123A9A), Color(0xFF1E2A8C), Color(0xFF2A1A7A)],
        ),
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF38BDF8), Color(0xFF3B82F6), Color(0xFF6366F1)],
        ),
        Color(0x553B82F6),
        _MovieArtPainter(),
      );
    default:
      return const _TileSpec(
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4B1E9E), Color(0xFF5B21B6), Color(0xFF3A1670)],
        ),
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC084FC), Color(0xFFA855F7), Color(0xFF6366F1)],
        ),
        Color(0x66A855F7),
        _SeriesArtPainter(),
      );
  }
}

class NeonHomeTile extends StatefulWidget {
  final String id; // live | movie | series
  final String label;
  final double u;
  final bool big;
  final bool autofocus;
  final VoidCallback onTap;
  const NeonHomeTile({
    super.key,
    required this.id,
    required this.label,
    required this.u,
    required this.big,
    required this.autofocus,
    required this.onTap,
  });
  @override
  State<NeonHomeTile> createState() => _NeonHomeTileState();
}

class _NeonHomeTileState extends State<NeonHomeTile> {
  bool _f = false;

  // İsteğe bağlı özel görsel: assets/Gen/neon_live.png, neon_movie.png, neon_series.png
  // (yazısız arka plan görseli). Dosya yoksa kodla çizilen genel şekiller kullanılır.
  static final Map<String, bool> _artCache = {};

  @override
  void initState() {
    super.initState();
    if (_artCache[widget.id] == null) {
      rootBundle
          .load('assets/Gen/neon_${widget.id}.png')
          .then<bool>((_) => true, onError: (_) => false)
          .then((v) {
        _artCache[widget.id] = v;
        if (mounted && v) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final spec = _tileSpec(widget.id);
    final r = 30 * u;
    final live = widget.id == 'live';
    final labelStyle = TextStyle(
      fontSize: (live ? 46 : 36) * u,
      fontWeight: FontWeight.w700,
      color: Colors.white,
      shadows: const [
        Shadow(color: Color(0xAA4F7DFF), blurRadius: 18),
        Shadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2)),
      ],
    );
    return AnimatedScale(
      scale: _f ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 150),
      child: NeonSurface(
        radius: r,
        fill: spec.fill,
        border: _f ? kNeonEdgeFocus : spec.border,
        borderWidth: _f ? 4 : 2.4,
        glow: _f ? const Color(0xAAB9C8FF) : spec.glow,
        glowBlur: _f ? 30 : 22,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(r),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Sabit çizim: yalnızca boyut değişince yeniden çizilir.
              RepaintBoundary(
                child: SizedBox.expand(
                  child: _artCache[widget.id] == true
                      ? Image.asset(
                          'assets/Gen/neon_${widget.id}.png',
                          fit: BoxFit.cover,
                          cacheWidth: 1000,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) =>
                              CustomPaint(painter: spec.painter),
                        )
                      : CustomPaint(painter: spec.painter),
                ),
              ),
              // Alt kısımda yazı okunaklı olsun
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x59000010)],
                      stops: [0.45, 1.0],
                    ),
                  ),
                ),
              ),
              if (live)
                Positioned(
                  top: 18 * u,
                  right: 20 * u,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 12 * u, vertical: 5 * u),
                    decoration: BoxDecoration(
                      color: const Color(0x8806061E),
                      borderRadius: BorderRadius.circular(20 * u),
                      border: Border.all(color: const Color(0x66FF4D6D)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 11 * u,
                          height: 11 * u,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF2D55),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Color(0xAAFF2D55), blurRadius: 8)
                            ],
                          ),
                        ),
                        SizedBox(width: 7 * u),
                        Text('LIVE',
                            style: TextStyle(
                                fontSize: 15 * u,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              Align(
                alignment: live
                    ? const Alignment(0, 0.80)
                    : const Alignment(0.02, 0.66),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12 * u),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(widget.label, maxLines: 1, style: labelStyle),
                  ),
                ),
              ),
              if (!live)
                Positioned(
                  right: 18 * u,
                  bottom: 16 * u,
                  child: Container(
                    width: 46 * u,
                    height: 46 * u,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x3306061E),
                      border: Border.all(
                          color: widget.id == 'movie'
                              ? const Color(0xFF5AA2FF)
                              : const Color(0xFFC084FC),
                          width: 1.8),
                    ),
                    child: Icon(Icons.arrow_forward_rounded,
                        size: 24 * u, color: Colors.white),
                  ),
                ),
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    autofocus: widget.autofocus,
                    onFocusChange: (v) => setState(() => _f = v),
                    onTap: widget.onTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- ÇİZİMLER
// Hepsi genel (telifsiz) nesneler: TV, film makarası, çekim tahtası, patlamış
// mısır, afiş silüetleri. Bilinen karakter/oyuncu görseli kullanılmaz.

void _filmStrip(Canvas c, Offset from, Offset to, double thick) {
  final d = to - from;
  final len = d.distance;
  c.save();
  c.translate(from.dx, from.dy);
  c.rotate(d.direction);
  c.drawRect(Rect.fromLTWH(0, -thick / 2, len, thick),
      Paint()..color = const Color(0x3304061E));
  final hole = Paint()..color = const Color(0x40A5B4FF);
  final step = thick * 0.5;
  for (double x = step / 2; x < len - step; x += step) {
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, -thick / 2 + thick * 0.08, step * 0.5, thick * 0.17),
            const Radius.circular(2)),
        hole);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, thick / 2 - thick * 0.25, step * 0.5, thick * 0.17),
            const Radius.circular(2)),
        hole);
  }
  c.restore();
}

/// Genel afiş silüeti: baş + omuzlar.
void _figure(Canvas c, Rect box, Color tone) {
  final p = Paint()..color = tone;
  final headR = box.width * 0.20;
  final cx = box.center.dx;
  c.drawCircle(Offset(cx, box.top + box.height * 0.34), headR, p);
  final sh = Path()
    ..moveTo(box.left + box.width * 0.10, box.bottom)
    ..quadraticBezierTo(box.left + box.width * 0.12,
        box.top + box.height * 0.58, cx, box.top + box.height * 0.58)
    ..quadraticBezierTo(box.right - box.width * 0.12,
        box.top + box.height * 0.58, box.right - box.width * 0.10, box.bottom)
    ..close();
  c.drawPath(sh, p);
}

void _poster(Canvas c, Rect r, List<Color> cols, {double tilt = 0}) {
  c.save();
  c.translate(r.center.dx, r.center.dy);
  c.rotate(tilt);
  final box = Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height);
  final rr = RRect.fromRectAndRadius(box, Radius.circular(r.width * 0.10));
  c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cols,
        ).createShader(box));
  c.save();
  c.clipRRect(rr);
  _figure(c, box.deflate(box.width * 0.06), const Color(0x66000010));
  // üstten ışık
  c.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [Color(0x33FFFFFF), Color(0x00FFFFFF)],
        ).createShader(box));
  c.restore();
  c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x44FFFFFF));
  c.restore();
}

void _clapper(Canvas c, Rect body, {double tilt = 0, List<Color>? cols}) {
  final colors = cols ?? const [Color(0xFF2E2A6E), Color(0xFF141238)];
  c.save();
  c.translate(body.center.dx, body.center.dy);
  c.rotate(tilt);
  final b = Rect.fromCenter(
      center: Offset.zero, width: body.width, height: body.height);
  final rr = RRect.fromRectAndRadius(b, Radius.circular(b.width * 0.06));
  c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(b));
  c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0x66B9C8FF));
  // üst şerit (diyagonal çizgiler)
  final bar = Rect.fromLTWH(b.left, b.top, b.width, b.height * 0.26);
  c.save();
  c.clipRRect(rr);
  c.drawRect(bar, Paint()..color = const Color(0xFF0B0B26));
  final w = Paint()..color = const Color(0xFFF1F5FF);
  final sw = bar.width / 7;
  for (int i = -1; i < 8; i += 2) {
    final x = bar.left + i * sw;
    final p = Path()
      ..moveTo(x, bar.bottom)
      ..lineTo(x + sw * 0.9, bar.bottom)
      ..lineTo(x + sw * 1.4, bar.top)
      ..lineTo(x + sw * 0.5, bar.top)
      ..close();
    c.drawPath(p, w);
  }
  c.restore();
  c.restore();
}

void _playTriangle(Canvas c, Offset center, double size, List<Color> cols) {
  final p = Path()
    ..moveTo(center.dx - size * 0.38, center.dy - size * 0.5)
    ..lineTo(center.dx + size * 0.55, center.dy)
    ..lineTo(center.dx - size * 0.38, center.dy + size * 0.5)
    ..close();
  final r = Rect.fromCenter(center: center, width: size, height: size);
  c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cols,
        ).createShader(r));
}

void _ring(Canvas c, Offset center, double w, double h, double angle) {
  final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  final sweep = const SweepGradient(
    colors: [Color(0xFF22D3EE), Color(0xFF6366F1), Color(0xFFC084FC), Color(0xFF22D3EE)],
  ).createShader(rect);
  c.save();
  c.translate(center.dx, center.dy);
  c.rotate(angle);
  c.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.10
        ..shader = sweep
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
  c.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.035
        ..shader = sweep);
  c.restore();
}

class _LiveArtPainter extends CustomPainter {
  const _LiveArtPainter();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final u = w < h ? w : h; // kısa kenara göre ölçek

    // arka plan film şeritleri
    _filmStrip(c, Offset(-0.05 * w, 0.30 * h), Offset(0.62 * w, 0.14 * h), 0.10 * u);
    _filmStrip(c, Offset(0.40 * w, 0.84 * h), Offset(1.05 * w, 0.60 * h), 0.10 * u);

    // merkez ışıması
    final cx = 0.47 * w, cy = 0.44 * h;
    c.drawCircle(
        Offset(cx, cy),
        0.45 * u,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x553B82F6), Color(0x003B82F6)],
          ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: 0.45 * u)));

    // yörünge halkası (arka kısım)
    _ring(c, Offset(cx, cy + 0.07 * u), 0.98 * u, 0.30 * u, -0.30);

    // anten
    final tvW = 0.50 * u, tvH = 0.42 * u;
    final tv = Rect.fromCenter(center: Offset(cx, cy), width: tvW, height: tvH);
    final ant = Paint()
      ..color = const Color(0xFFA78BFA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.014 * u
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(cx - 0.06 * u, tv.top), Offset(cx - 0.14 * u, tv.top - 0.15 * u), ant);
    c.drawLine(Offset(cx + 0.05 * u, tv.top), Offset(cx + 0.12 * u, tv.top - 0.17 * u), ant);
    final knob = Paint()..color = const Color(0xFF818CF8);
    c.drawCircle(Offset(cx - 0.14 * u, tv.top - 0.15 * u), 0.026 * u, knob);
    c.drawCircle(Offset(cx + 0.12 * u, tv.top - 0.17 * u), 0.026 * u, knob);

    // TV gövdesi
    final body = RRect.fromRectAndRadius(tv, Radius.circular(0.09 * u));
    c.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB69CFF), Color(0xFF7C3AED), Color(0xFF4C1D95)],
          ).createShader(tv));
    c.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x66FFFFFF));
    final scr = tv.deflate(0.045 * u);
    final scrR = RRect.fromRectAndRadius(scr, Radius.circular(0.06 * u));
    c.drawRRect(
        scrR,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A2680), Color(0xFF0F0D33)],
          ).createShader(scr));
    _playTriangle(c, scr.center, 0.17 * u,
        const [Color(0xFFFFFFFF), Color(0xFFC4B5FD)]);

    // yörünge halkası (ön kısım: alt yarı)
    c.save();
    c.clipRect(Rect.fromLTWH(0, cy + 0.07 * u + 0.02 * u, w, h));
    _ring(c, Offset(cx, cy + 0.07 * u), 0.98 * u, 0.30 * u, -0.30);
    c.restore();

    // çekim tahtası
    _clapper(c, Rect.fromLTWH(0.34 * w, 0.62 * h, 0.30 * u, 0.22 * u), tilt: -0.10);

    // patlamış mısır kovası
    final bx = 0.64 * w, by = 0.60 * h, bw = 0.24 * u, bh = 0.26 * u;
    final bucket = Path()
      ..moveTo(bx, by)
      ..lineTo(bx + bw, by)
      ..lineTo(bx + bw * 0.84, by + bh)
      ..lineTo(bx + bw * 0.16, by + bh)
      ..close();
    c.save();
    c.clipPath(bucket);
    c.drawRect(Rect.fromLTWH(bx, by, bw, bh), Paint()..color = const Color(0xFFF8FAFF));
    final red = Paint()..color = const Color(0xFFE11D48);
    for (int i = 0; i < 6; i += 2) {
      c.drawRect(Rect.fromLTWH(bx + i * bw / 6, by, bw / 6, bh), red);
    }
    c.restore();
    final corn = Paint()..color = const Color(0xFFFFF1B8);
    final cornEdge = Paint()
      ..color = const Color(0xFFF2C14E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final o in const [
      Offset(0.10, -0.03), Offset(0.30, -0.07), Offset(0.52, -0.04),
      Offset(0.74, -0.07), Offset(0.90, -0.02), Offset(0.20, 0.02),
      Offset(0.62, 0.01), Offset(0.45, -0.10),
    ]) {
      final p = Offset(bx + o.dx * bw, by + o.dy * bh);
      c.drawCircle(p, 0.034 * u, corn);
      c.drawCircle(p, 0.034 * u, cornEdge);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _MovieArtPainter extends CustomPainter {
  const _MovieArtPainter();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;

    // film makarası
    final r = 0.34 * h;
    final rc = Offset(0.17 * w, 0.50 * h);
    // film şeridi kuyruğu
    final tail = Path()
      ..moveTo(rc.dx + r * 0.4, rc.dy + r * 0.8)
      ..quadraticBezierTo(rc.dx + r * 1.6, rc.dy + r * 1.7, rc.dx + r * 2.6, rc.dy + r * 0.9);
    c.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.30
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF0E1236));
    c.drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0x66B9C8FF));
    // makara dış ışıma
    c.drawCircle(
        rc,
        r * 1.12,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.06
          ..color = const Color(0xAA38BDF8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    final reel = Rect.fromCircle(center: rc, radius: r);
    c.drawCircle(
        rc,
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE5EDFF), Color(0xFF7C8CC9), Color(0xFF2B3470)],
          ).createShader(reel));
    final hole = Paint()..color = const Color(0xFF0B0F33);
    for (int i = 0; i < 6; i++) {
      final a = i * 3.14159265 / 3;
      c.drawCircle(
          rc + Offset(r * 0.56 * _cos(a), r * 0.56 * _sin(a)), r * 0.20, hole);
    }
    c.drawCircle(rc, r * 0.14, hole);
    c.drawCircle(
        rc,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0x88FFFFFF));

    // afişler
    final top = 0.10 * h, ph = 0.80 * h, pw = 0.165 * w;
    final xs = [0.37, 0.52, 0.67, 0.82];
    const cols = [
      [Color(0xFF6B4A3A), Color(0xFF1A1016)],
      [Color(0xFF2E7BFF), Color(0xFF0B1E5E)],
      [Color(0xFFD64530), Color(0xFF3A0B0B)],
      [Color(0xFF4A4E5E), Color(0xFF0C0D14)],
    ];
    for (int i = 0; i < 4; i++) {
      _poster(c, Rect.fromLTWH(xs[i] * w, top, pw, ph), cols[i],
          tilt: (i - 1.5) * 0.02);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _SeriesArtPainter extends CustomPainter {
  const _SeriesArtPainter();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;

    // büyük çekim tahtası + oynat
    final cb = Rect.fromLTWH(0.04 * w, 0.30 * h, 0.22 * w, 0.46 * h);
    c.drawRRect(
        RRect.fromRectAndRadius(cb.inflate(6), const Radius.circular(18)),
        Paint()
          ..color = const Color(0x667C3AED)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    _clapper(c, cb,
        tilt: -0.22,
        cols: const [Color(0xFF3B2F9E), Color(0xFF1B1550)]);
    _playTriangle(c, cb.center + Offset(0, cb.height * 0.10), cb.width * 0.38,
        const [Color(0xFFFFFFFF), Color(0xFFC4B5FD)]);

    // iki büyük afiş
    final top = 0.10 * h, ph = 0.80 * h;
    _poster(c, Rect.fromLTWH(0.32 * w, top, 0.16 * w, ph),
        const [Color(0xFFC9A227), Color(0xFF2A1A05)], tilt: -0.02);
    _poster(c, Rect.fromLTWH(0.49 * w, top, 0.16 * w, ph),
        const [Color(0xFF3C4A6B), Color(0xFF0B0E1E)], tilt: 0.01);

    // topluluk afişi: küçük silüetler
    final grp = Rect.fromLTWH(0.67 * w, top, 0.30 * w, ph);
    final rr = RRect.fromRectAndRadius(grp, const Radius.circular(14));
    c.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4A2A6E), Color(0xFF12081F)],
          ).createShader(grp));
    c.save();
    c.clipRRect(rr);
    const tones = [
      Color(0x77000010), Color(0x66201040), Color(0x77000010),
      Color(0x66301050), Color(0x77000010),
    ];
    final fw = grp.width * 0.40;
    for (int i = 0; i < 5; i++) {
      final fx = grp.left + (i * 0.14 + 0.02) * grp.width;
      final fh = grp.height * (i.isEven ? 0.62 : 0.54);
      _figure(c, Rect.fromLTWH(fx, grp.bottom - fh, fw, fh), tones[i]);
    }
    c.restore();
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0x44FFFFFF));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

double _cos(double a) => math.cos(a);
double _sin(double a) => math.sin(a);
