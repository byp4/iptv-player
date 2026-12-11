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
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0A0F18), Color(0xFF0F1725), Color(0xFF0C121D)],
              ),
            ),
            child: SizedBox.expand(),
          ),
        ),
        child,
      ],
    );
  }
}

/// Ana ekran kartı: ikon kutusu, başlık, alt başlık ve etiket hapları.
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

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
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
    final r = 28 * u;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _f
              ? const [Color(0xFF2E3D56), Color(0xFF243249)]
              : const [Color(0xFF212D41), Color(0xFF192335)],
        ),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
          color: _f ? Colors.white : const Color(0x33FFFFFF),
          width: _f ? 3 : 1.2,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(14 * u),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84 * u,
                      height: 84 * u,
                      decoration: BoxDecoration(
                        color: const Color(0x38FFFFFF),
                        borderRadius: BorderRadius.circular(26 * u),
                        border: Border.all(color: const Color(0x4DFFFFFF)),
                      ),
                      child: Icon(icon,
                          size: 46 * u, color: const Color(0xFFF1F4FA)),
                    ),
                    SizedBox(height: 18 * u),
                    Text(title,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 42 * u,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            color: Colors.white)),
                    SizedBox(height: 6 * u),
                    Text(sub,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 17 * u,
                            height: 1.35,
                            color: const Color(0xFFC3CCDB))),
                    SizedBox(height: 16 * u),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < chips.length; i++) ...[
                          if (i > 0) SizedBox(width: 10 * u),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 16 * u, vertical: 8 * u),
                            decoration: BoxDecoration(
                              color: const Color(0x26FFFFFF),
                              borderRadius: BorderRadius.circular(22 * u),
                              border:
                                  Border.all(color: const Color(0x1FFFFFFF)),
                            ),
                            child: Text(chips[i],
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: 15 * u,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFFE3E8F1))),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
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
      ),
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.fill,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
            color: _f ? Colors.white : widget.border, width: _f ? 3 : 1.2),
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
