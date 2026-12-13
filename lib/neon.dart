part of 'main.dart';

// ======================================================================
//  NEON TASARIM SİSTEMİ
//  Ana ekran görseli referans alındı: koyu lacivert-mor zemin, mor→mavi cam
//  paneller, neon kenar ışıması, sarı "DENEME" rozeti, kırmızı hediye/profil
//  düğmesi. Tema olarak 'neon' seçiliyken (varsayılan) kullanılır.
// ======================================================================

const kNeonSpace = Color(0xFF04051A);
const kNeonLilac = Color(0xFFB9A8FF);
const kNeonMuted = Color(0xFF9AA3D6);

bool get isNeon => curTheme.id == 'neon';

// Cam yüzey dolgusu
const kNeonGlass = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF151A4E), Color(0xFF0C0F33)],
);

// ------------------------------------------------------------------ ZEMİN
// Arka plan tek bir hazır görsel (assets/Gen/neon_bg.webp): sol üstte mavi ışık çizgileri,
// altta zemin ışıması. Çalışma anında blur/gradyan hesabı yok -> zayıf TV kutularında ucuz.

class NeonBackdrop extends StatelessWidget {
  final Widget child;
  const NeonBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: _NeonBgImage()),
        child,
      ],
    );
  }
}

class _NeonBgImage extends StatelessWidget {
  const _NeonBgImage();
  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/Gen/neon_bg.webp',
      fit: BoxFit.cover,
      cacheWidth: 1280,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const ColoredBox(color: kNeonSpace),
    );
  }
}

// ----------------------------------------------------------- YÜZEY / DÜĞME
// Performans: blur'lu gölge (BoxShadow), ışıma ve gradyan kenarlık YOK. Düz dolgu + düz kenarlık.

class NeonSurface extends StatelessWidget {
  final double radius;
  final Gradient? fill;
  final Color? color;
  final Color border;
  final double borderWidth;
  final Widget? child;
  const NeonSurface({
    super.key,
    required this.radius,
    this.fill,
    this.color,
    required this.border,
    this.borderWidth = 1.6,
    this.child,
  });
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill == null ? color : null,
        gradient: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: borderWidth),
      ),
      child: child,
    );
  }
}

/// Odaklanabilir neon düğme (üst çubuk hapları, profil, yapay zeka, deneme rozeti).
class NeonButton extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final Gradient fill;
  final Color border;
  final EdgeInsets padding;
  final bool autofocus;
  const NeonButton({
    super.key,
    required this.onTap,
    required this.child,
    required this.radius,
    required this.fill,
    required this.border,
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
    return NeonSurface(
      radius: widget.radius,
      fill: widget.fill,
      border: _f ? Colors.white : widget.border,
      borderWidth: _f ? 3.2 : 1.6,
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

// ------------------------------------------------------------ ANA SAYFA KARTI

/// Ana ekran kartı (tasarım görselinden kesilmiş: kart + yansıma tek görselde).
/// Odaklanınca kartın şeklini izleyen beyaz çerçeve (pic_<id>_focus.webp) çizilir.
class NeonPicTile extends StatefulWidget {
  final String id; // live | movie | series
  final bool autofocus;
  final bool wide; // telefon (geniş ekran) varyantı: pic_<id>_w*.webp
  final VoidCallback onTap;
  const NeonPicTile({
    super.key,
    required this.id,
    this.autofocus = false,
    this.wide = false,
    required this.onTap,
  });
  @override
  State<NeonPicTile> createState() => _NeonPicTileState();
}

class _NeonPicTileState extends State<NeonPicTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    _watchLang(context);
    // Kart görsellerindeki yazılar resmin içinde; İngilizce için _en sürümü kullanılır.
    final en = isEn ? '_en' : '';
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Image.asset(
            'assets/Gen/pic_${widget.id}${widget.wide ? '_w' : ''}$en.webp',
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
        if (_f)
          IgnorePointer(
            child: Image.asset(
              'assets/Gen/pic_${widget.id}${widget.wide ? '_w' : ''}_focus.webp',
              fit: BoxFit.fill,
              gaplessPlayback: true,
              filterQuality: FilterQuality.low,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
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

/// Ana ekran kartının altındaki yansıma şeridi (pic_<id>_refl.webp).
class NeonPicRefl extends StatelessWidget {
  final String id;
  final bool wide;
  const NeonPicRefl(this.id, {super.key, this.wide = false});
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Image.asset(
        'assets/Gen/pic_${id}${wide ? '_w' : ''}_refl.webp',
        fit: BoxFit.fill,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}
