part of 'main.dart';

// SİYAH TEMA: saf siyah zemin, mor ışımalı kenarlar.
bool get isBlack => curTheme.id == 'black';

const kBlackCard = Color(0xFF08080B);
const kBlackLine = Color(0x26FFFFFF);
const kBlackGlow = Color(0xFF8B45FF);
const kBlackGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF8A14E0), Color(0xFF3A10B8)],
);

Future<void> showThemePicker(BuildContext context) async {
  final id = await showDialog<String>(
    context: context,
    builder: (ctx) => _GlassDialog(
      title: const Text('Temalar'),
      children: [
        for (final t in kThemes)
          ListTile(
            autofocus: t.id == curTheme.id,
            leading: CircleAvatar(radius: 9, backgroundColor: t.accent),
            title: Text(t.name),
            trailing: t.id == curTheme.id
                ? Icon(Icons.check, color: kAccent)
                : null,
            onTap: () => Navigator.pop(ctx, t.id),
          ),
      ],
    ),
  );
  if (id != null) await setTheme(id);
}

class BlackBackdrop extends StatelessWidget {
  final Widget child;
  const BlackBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(
            child: ColoredBox(
              color: Colors.black,
              child: Image(
                image: AssetImage('assets/Gen/black_bg.webp'),
                fit: BoxFit.cover,
                alignment: Alignment.topLeft,
                gaplessPlayback: true,
              ),
            ),
          ),
          child,
        ],
      );
}

/// Tasarım görselinden alınan kenar ışıması; [w], [h] kartın o görseldeki ölçüsü.
/// Çocuğun 16 görsel pikseli dışına taşarak çizilir.
class _Rim extends StatelessWidget {
  final String name;
  final double w, h;
  const _Rim(this.name, this.w, this.h);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final dx = c.maxWidth * 16 / w, dy = c.maxHeight * 16 / h;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -dx,
            top: -dy,
            right: -dx,
            bottom: -dy,
            child: IgnorePointer(
              child: Image.asset('assets/Gen/black_${name}_rim.webp',
                  fit: BoxFit.fill, gaplessPlayback: true),
            ),
          ),
        ]);
      });
}

/// Ana ekran kartı (tasarım ölçüleriyle çizilir, karta oranlı sığdırılır).
class BlackHomeTile extends StatefulWidget {
  final String id;
  final int count;
  final bool autofocus;
  final VoidCallback onTap;
  const BlackHomeTile(
      {super.key,
      required this.id,
      required this.count,
      required this.autofocus,
      required this.onTap});
  @override
  State<BlackHomeTile> createState() => _BlackHomeTileState();
}

class _BlackHomeTileState extends State<BlackHomeTile> {
  bool _f = false;

  Widget _art(double w) => Image.asset('assets/Gen/black_${widget.id}.webp',
      width: w, fit: BoxFit.contain);

  Widget _chips(List<String> list, {bool first = false}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < list.length; i++)
            Container(
              margin: EdgeInsets.only(left: i == 0 ? 0 : 16),
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              decoration: BoxDecoration(
                gradient: first && i == 0 ? kBlackGrad : null,
                color: const Color(0x12FFFFFF),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                    color: first && i == 0 ? kBlackGlow : kBlackLine),
              ),
              child: Text(list[i],
                  style: const TextStyle(fontSize: 16, color: Colors.white)),
            ),
        ],
      );

  Widget _title(String t, double size) => Text(t,
      style: TextStyle(
          fontSize: size, fontWeight: FontWeight.w800, color: Colors.white));

  Widget _sub(String t) =>
      Text(t, style: const TextStyle(fontSize: 19, color: Color(0xFFAEB0BA)));

  Widget _body() {
    if (widget.id == 'live') {
      return SizedBox(
        width: 558,
        height: 632,
        child: Column(children: [
          _art(546),
          const SizedBox(height: 16),
          _title('Canlı TV', 62),
          _sub('Canlı Yayınlar'),
          const SizedBox(height: 12),
          _sub(widget.count > 0
              ? '${kfmt(widget.count)} Kanal • Yayın Akışı'
              : 'Yayın Akışı'),
          const SizedBox(height: 40),
          _chips(const ['Tümü', 'Haber', 'Spor', 'Belgesel'], first: true),
        ]),
      );
    }
    final movie = widget.id == 'movie';
    return SizedBox(
      width: 854,
      height: 300,
      child: Row(children: [
        const SizedBox(width: 16),
        _art(300),
        const SizedBox(width: 26),
        Container(width: 3, height: 112, color: kAccent),
        const SizedBox(width: 32),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(movie ? 'Filmler' : 'Diziler', 46),
              const SizedBox(height: 8),
              _sub(movie
                  ? 'Tüm Filmler • Kategoriler • 4K Ultra HD'
                  : 'Diziler • Sezonlar • Yeni Eklenenler'),
              const SizedBox(height: 24),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _chips(movie
                    ? const ['Aksiyon', 'Komedi', 'Dram', 'Bilim Kurgu']
                    : const ['Yerli', 'Yabancı', 'Popüler', 'Suç']),
              ),
            ],
          ),
        ),
        const CircleAvatar(
            radius: 28,
            backgroundColor: Color(0x14FFFFFF),
            child: Icon(Icons.chevron_right, size: 34, color: Colors.white)),
        const SizedBox(width: 24),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    _watchLang(context);
    final live = widget.id == 'live';
    final movie = widget.id == 'movie';
    final double w = live ? 559 : 853;
    final double h = live ? 632 : (movie ? 308 : 286);
    final card = LayoutBuilder(builder: (context, box) {
      final radius = box.maxWidth * 46 / w;
      final r = BorderRadius.circular(radius);
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: kBlackCard, borderRadius: r),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: r,
                focusColor: Colors.transparent,
                autofocus: widget.autofocus,
                onFocusChange: (v) => setState(() => _f = v),
                onTap: widget.onTap,
                child: Padding(
                  // Canlı TV içeriği çerçevenin içinde kalsın.
                  padding: EdgeInsets.all(live ? box.maxWidth * .03 : 0),
                  child: Center(child: FittedBox(child: _body())),
                ),
              ),
            ),
          ),
          // Canlı TV'nin ışıması görselde zaten var; odak dışında sade çizgi kalır.
          if (live)
            // Hazır çerçeve: 591x664 görsel, çizgisi kenardan 5 piksel içeride.
            Positioned(
              left: -box.maxWidth * 5 / 581,
              right: -box.maxWidth * 5 / 581,
              top: -box.maxHeight * 5 / 655,
              bottom: -box.maxHeight * 5 / 655,
              child: IgnorePointer(
                child: Opacity(
                  opacity: _f ? 1 : .45,
                  child: Image.asset('assets/Gen/black_live_rim.webp',
                      fit: BoxFit.fill, gaplessPlayback: true),
                ),
              ),
            )
          else if (!live && !_f)
            _Rim(widget.id, w, h)
          else
            IgnorePointer(
              child: CustomPaint(painter: _EdgeGlowPainter(_f, radius)),
            ),
        ],
      );
    });
    if (!live) return card;
    // Çerçevenin en boy oranı korunur; kutu alanın %94'ü kadar.
    return Center(
      child: FractionallySizedBox(
        widthFactor: .94,
        heightFactor: .94,
        child: Center(child: AspectRatio(aspectRatio: 581 / 655, child: card)),
      ),
    );
  }
}

class _EdgeGlowPainter extends CustomPainter {
  final bool on;
  final double radius;
  _EdgeGlowPainter(this.on, this.radius);
  @override
  void paint(Canvas c, Size s) {
    final rect = Offset.zero & s;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    // Cam kenarı: ince, saydam çizgi ve köşede hafif yansıma. Kalın ışık yok.
    RadialGradient light(Alignment at, double radius, Color color) =>
        RadialGradient(
            center: at,
            radius: radius,
            colors: [color, color.withOpacity(0)]);
    c.drawRRect(
        rr,
        line(1)
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x40FFFFFF), Color(0x14FFFFFF)],
          ).createShader(rect));
    if (!on) return;
    // köşeden içeri yayılan çok soluk mor yansıma
    c.drawRRect(
        rr,
        Paint()
          ..shader = light(Alignment.bottomLeft, .75, const Color(0x2E7B2CFF))
              .createShader(rect));
    final rim = const RadialGradient(
      center: Alignment.bottomLeft,
      radius: 1.1,
      colors: [Color(0xFFC79BFF), Color(0xD99A55FF), Color(0x007B2CFF)],
      stops: [0, .5, 1],
    ).createShader(rect);
    c.drawRRect(
        rr,
        line(3)
          ..shader = rim
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5));
    c.drawRRect(rr, line(1.6)..shader = rim);
    // sol üstte ince parlama
    c.drawRRect(
        rr,
        line(1.4)
          ..shader = light(Alignment.topLeft, .7, const Color(0xCCE6DCFF))
              .createShader(rect));
  }

  @override
  bool shouldRepaint(_EdgeGlowPainter old) => old.on != on;
}

class _RailPainter extends CustomPainter {
  final double u;
  _RailPainter(this.u);
  @override
  void paint(Canvas c, Size s) {
    final rr = RRect.fromLTRBR(
        2 * u, -4 * u, s.width - 2 * u, s.height + 4 * u, Radius.circular(18 * u));
    c.drawRRect(rr, Paint()..color = kBlackCard);
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = kBlackLine);
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.u != u;
}
