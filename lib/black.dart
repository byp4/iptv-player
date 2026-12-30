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
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: CustomPaint(painter: _SwooshPainter(), child: child),
      );
}

class _SwooshPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final path = Path()
      ..moveTo(w * .12, h * .26)
      ..cubicTo(w * .30, h * .21, w * .34, h * .10, w * .43, 0);
    for (final l in const [(18.0, 0x187B2CFF), (7.0, 0x337B2CFF), (1.5, 0xAA7B2CFF)]) {
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = l.$1
            ..color = Color(l.$2));
    }
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => false;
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
    final r = BorderRadius.circular(34);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: kBlackCard,
        borderRadius: r,
        border: Border.all(
            color: _f ? kBlackGlow : kBlackLine, width: _f ? 3 : 1.2),
        boxShadow: _f
            ? const [BoxShadow(color: Color(0x887B2CFF), blurRadius: 22)]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: r,
          autofocus: widget.autofocus,
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Center(child: FittedBox(child: _body())),
        ),
      ),
    );
  }
}
