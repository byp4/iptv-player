part of 'main.dart';

// ======================================================================
//  CAM TEMASI ('glass')  — neon temasından bağımsız, ayrı bir tema.
//  Koyu lacivert-gri düz zemin, düz cam kartlar, ince kenarlıklar.
//  Işıma / blur / gölge / görsel YOK -> zayıf TV kutularında akıcı.
//  Ayarlar > Arayüz > Standart stil > Tema rengi'nden "Cam" seçilir.
// ======================================================================

bool get isGlass => curTheme.id == 'glass';

class GlassBackdrop extends StatelessWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    // Zemin hazır görsel (assets/Gen/glass_bg.webp): çalışma anında gradyan/shader
    // hesabı yok, tek doku çizimi. Neon zemini ile aynı yöntem.
    if (isBlack) return BlackBackdrop(child: child);
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(
          child: Image(
            image: ResizeImage(AssetImage('assets/Gen/glass_bg.webp'), width: 1280),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
            gaplessPlayback: true,
            errorBuilder: _glassBgFallback,
          ),
        ),
        child,
      ],
    );
  }
}

Widget _glassBgFallback(BuildContext c, Object e, StackTrace? s) =>
    const ColoredBox(color: Color(0xFF0C121D));

/// Ana ekran kartı: ikon kutusu, başlık, alt başlık ve etiket hapları.
///
/// Performans (neon ile aynı ilke): odak değişimi ANİMASYONSUZ ve ucuz.
///  - Kart gövdesi (dolgu + yazılar + etiketler) RepaintBoundary içinde, odakta
///    yeniden çizilmez; sadece üstüne ince bir beyaz çerçeve katmanı eklenir/kalkar.
///  - AnimatedContainer / gradyan geçişi / Transform ölçekleme yok.
///  - Yazı boyutu LayoutBuilder ile baştan hesaplanır (FittedBox ile küçültme yok).
class GlassHomeTile extends StatefulWidget {
  final String id; // live | movie | series
  final double u;
  final int count; // kanal sayısı (0 = bilinmiyor)
  final bool autofocus;
  final VoidCallback onTap;
  const GlassHomeTile({
    super.key,
    required this.id,
    required this.u,
    this.count = 0,
    this.autofocus = false,
    required this.onTap,
  });
  @override
  State<GlassHomeTile> createState() => _GlassHomeTileState();
}

class _GlassHomeTileState extends State<GlassHomeTile> {
  bool _f = false;

  Widget _body(double s) {
    final IconData icon;
    final String title;
    final String sub;
    final List<String> chips;
    switch (widget.id) {
      case 'live':
        icon = Icons.tv_rounded;
        title = 'Canlı TV';
        sub = widget.count > 0
            ? 'Canlı Yayınlar\n${kfmt(widget.count)} Kanal • Yayın Akışı'
            : 'Canlı Yayınlar\nYayın Akışı';
        chips = const ['Tümü', 'Haber', 'Spor', 'Belgesel'];
        break;
      case 'movie':
        icon = Icons.movie_creation_rounded;
        title = 'Filmler';
        sub = 'Tüm Filmler • Kategoriler • 4K Ultra HD';
        chips = const ['Aksiyon', 'Komedi', 'Dram', 'Bilim Kurgu'];
        break;
      default:
        icon = Icons.video_library_rounded;
        title = 'Diziler';
        sub = 'Diziler • Sezonlar • Yeni Eklenenler';
        chips = const ['Yerli', 'Yabancı', 'Popüler', 'Suç'];
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 84 * s,
          height: 84 * s,
          decoration: BoxDecoration(
            color: const Color(0x38FFFFFF),
            borderRadius: BorderRadius.circular(26 * s),
            border: Border.all(color: const Color(0x4DFFFFFF)),
          ),
          child: Icon(icon, size: 46 * s, color: const Color(0xFFF1F4FA)),
        ),
        SizedBox(height: 18 * s),
        Text(title,
            maxLines: 1,
            style: TextStyle(
                fontSize: 42 * s,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: Colors.white)),
        SizedBox(height: 6 * s),
        Text(sub,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 17 * s,
                height: 1.35,
                color: const Color(0xFFC3CCDB))),
        SizedBox(height: 16 * s),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < chips.length; i++) ...[
              if (i > 0) SizedBox(width: 10 * s),
              Container(
                padding:
                    EdgeInsets.symmetric(horizontal: 16 * s, vertical: 8 * s),
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(22 * s),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Text(chips[i],
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 15 * s,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFFE3E8F1))),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final r = 28 * u;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Statik gövde: odak değişince yeniden çizilmez.
        RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(r),
              border: Border.all(color: const Color(0x33FFFFFF), width: 1.2),
            ),
            child: LayoutBuilder(builder: (context, box) {
              // İçerik ~430u x 262u; karta sığacak şekilde baştan ölçekle.
              final kw = (box.maxWidth - 28 * u) / (430 * u);
              final kh = (box.maxHeight - 28 * u) / (262 * u);
              final k = math.max(0.3, math.min(1.0, math.min(kw, kh)));
              return Center(child: _body(u * k));
            }),
          ),
        ),
        // Odak katmanı: yalnızca ince çerçeve + hafif aydınlatma.
        if (_f)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(r),
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
          ),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(r),
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              autofocus: widget.autofocus,
              onFocusChange: (v) => setState(() => _f = v),
              onTap: widget.onTap,
            ),
          ),
        ),
      ],
    );
  }
}

/// Üst çubuk düğmesi: düz slate dolgu + ince kenarlık, odakta beyaz çerçeve.
class GlassPill extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final Color fill;
  final Color border;
  final bool autofocus;
  const GlassPill({
    super.key,
    required this.onTap,
    required this.child,
    required this.radius,
    this.padding = EdgeInsets.zero,
    this.fill = const Color(0xFF263247),
    this.border = const Color(0x4DFFFFFF),
    this.autofocus = false,
  });
  @override
  State<GlassPill> createState() => _GlassPillState();
}

class _GlassPillState extends State<GlassPill> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final plain = isBlack && widget.fill == const Color(0xFF263247);
    final premium = isBlack && widget.fill == const Color(0xFF22A559);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: plain
            ? kBlackCard
            : premium ? const Color(0xFF1C1C1C) : widget.fill,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
            color: _f
                ? Colors.white
                : plain
                    ? kBlackLine
                    : premium
                        ? kBlackGlow
                        : widget.border,
            width: _f ? 3 : 1.2),
      ),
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
    );
  }
}
