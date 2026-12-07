part of 'main.dart';

// ======================================================================
//  CAM (LIGHT GLASS) TEMASI
//  Standart arayüzün yeni görünümü: pastel mavi-lavanta zemin, yarı saydam cam paneller,
//  koyu mürekkep yazı, mavi vurgu. 'neon' temasına DOKUNMAZ (ayrı dosya).
//
//  Nasıl çalışır?
//   - Açık cam görünümü yalnızca [GlassScope] içinde geçerlidir (ana ekran, ayarlar, profil,
//     oynatma listesi ekleme). Orada Theme açık renge çevrilir ve [Text] içindeki beyazımsı
//     renkler otomatik koyu mürekkebe eşlenir.
//   - Beyaz yazının doğru olduğu yerler (mavi düğme, rozet) [OnAccent] ile korunur.
//   - Rehber/film/dizi listeleri, ayrıntı ve oynatıcı gibi koyu ekranlar OLDUĞU GİBİ kalır;
//     ana çerçevede [GlassIsland] (koyu cam ada) içinde gösterilirler.
//   - Bulanıklık (BackdropFilter) YOK: eski TV kutularında GPU'yu yormasın.
// ======================================================================

bool get isGlass => curTheme.id == 'glass';

const Color kGlassInk = Color(0xFF1B2440); // ana yazı / simge
const Color kGlassBlue1 = Color(0xFF59B4FF);
const Color kGlassBlue2 = Color(0xFF2F6BFF);
const Color kGlassDark = Color(0xF2101830); // koyu ada zemini

// Mavi vurgulu seçili öğe zemini (menü, Premium, sekme).
const LinearGradient kGlassBlue = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [kGlassBlue1, kGlassBlue2],
);

// Cam yüzey dolgusu (açık zeminde beyaz, yarı saydam).
LinearGradient glassFill({int a = 150, int b = 90}) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Colors.white.withAlpha(a), Colors.white.withAlpha(b)],
    );

// ------------------------------------------------------------------ KAPSAM

class _GlassLight extends InheritedWidget {
  const _GlassLight({required super.child});
  @override
  bool updateShouldNotify(_GlassLight old) => false;
}

class _OnAccent extends InheritedWidget {
  const _OnAccent({required super.child});
  @override
  bool updateShouldNotify(_OnAccent old) => false;
}

/// Bu bağlam açık cam bölgesinde mi? (Tema 'glass' + [GlassScope] altında + [OnAccent] dışında.)
bool glassOn(BuildContext c) {
  if (!isGlass) return false;
  if (c.getInheritedWidgetOfExactType<_GlassLight>() == null) return false;
  return c.getInheritedWidgetOfExactType<_OnAccent>() == null;
}

/// Açık cam bölgesinde kalmak ama bu alt ağaçta beyaz yazıyı korumak için (mavi düğme vb.).
class OnAccent extends StatelessWidget {
  final Widget child;
  const OnAccent({super.key, required this.child});
  @override
  Widget build(BuildContext context) =>
      isGlass ? _OnAccent(child: child) : child;
}

/// Beyazımsı bir rengi açık cam bölgesinde okunur koyu mürekkebe çevirir (renkliler aynen kalır).
Color glassInk(Color c) {
  final lum = c.computeLuminance();
  if (lum <= 0.45) return c;
  final k = lum > 0.85 ? 1.0 : 0.72;
  return kGlassInk.withAlpha((c.alpha * k).round().clamp(0, 255));
}

/// Açık cam bölgesinde, koyu temanın beyazımsı simge rengini okunur mürekkebe çevirir.
Color gic(BuildContext c, Color dark) => glassOn(c) ? glassInk(dark) : dark;

ThemeData? _glassThemeCache; // her çizimde yeniden kurulmasın

ThemeData _glassLightTheme() => _glassThemeCache ??= _buildGlassTheme();

ThemeData _buildGlassTheme() {
  final base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: ColorScheme.light(
      primary: kGlassBlue2,
      onPrimary: Colors.white,
      secondary: kGlassBlue2,
      onSecondary: Colors.white,
      surface: const Color(0xFFEAF0FB),
      onSurface: kGlassInk,
    ),
    textTheme: base.textTheme.apply(bodyColor: kGlassInk, displayColor: kGlassInk),
    iconTheme: const IconThemeData(color: kGlassInk),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: kGlassInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withAlpha(140),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withAlpha(200)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withAlpha(200)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: kGlassBlue2, width: 2),
      ),
    ),
  );
}

/// Alt ağacı açık cam görünümüne alır. Tema 'glass' değilse hiçbir şey yapmaz.
class GlassScope extends StatelessWidget {
  final Widget child;
  const GlassScope({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (!isGlass) return child;
    return _GlassLight(
      child: Theme(data: _glassLightTheme(), child: child),
    );
  }
}

// ------------------------------------------------------------------ ZEMİN

class GlassBackdrop extends StatelessWidget {
  final Widget child;
  const GlassBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: _GlassBgImage()),
        child,
      ],
    );
  }
}

class _GlassBgImage extends StatelessWidget {
  const _GlassBgImage();
  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/Gen/glass_bg.webp',
      fit: BoxFit.cover,
      cacheWidth: 960,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFD6D8F2), Color(0xFFC2D2F2), Color(0xFFA8DAEA)],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- YÜZEYLER

/// Koyu ada: açık cam zemin üzerinde, beyaz yazılı klasik ekranların (rehber, film, dizi
/// listeleri) okunur kalması için yarı saydam koyu bir cam panel.
class GlassIsland extends StatelessWidget {
  final Widget child;
  const GlassIsland({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 12, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: kGlassDark,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withAlpha(120), width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(29),
          child: child,
        ),
      ),
    );
  }
}

/// Odaklanabilir cam hap/düğme (üst çubuk). Odakta mavi çerçeve.
class GlassChip extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final bool autofocus;
  final Gradient? fill; // verilmezse cam
  final bool shadow;
  const GlassChip({
    super.key,
    required this.onTap,
    required this.child,
    required this.radius,
    this.padding = EdgeInsets.zero,
    this.autofocus = false,
    this.fill,
    this.shadow = true,
  });
  @override
  State<GlassChip> createState() => _GlassChipState();
}

class _GlassChipState extends State<GlassChip> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: widget.fill ?? glassFill(a: _f ? 230 : 160, b: _f ? 190 : 100),
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: _f ? kGlassBlue2 : Colors.white.withAlpha(200),
          width: _f ? 2.6 : 1.4,
        ),
        boxShadow: widget.shadow
            ? const [
                BoxShadow(
                    color: Color(0x225B6BA8),
                    blurRadius: 12,
                    offset: Offset(0, 4)),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(widget.radius),
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          highlightColor: Colors.transparent,
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}

/// Ana sayfa kartı: tasarım görselinden kesilmiş (yuvarlak köşeli, saydam kenarlı) resim.
/// Odaklanınca kartı izleyen beyaz çerçeve + mavi ışıma çizilir.
class GlassPicTile extends StatefulWidget {
  final String id; // live | movie | series
  final bool autofocus;
  final BoxFit fit;
  final VoidCallback onTap;
  const GlassPicTile({
    super.key,
    required this.id,
    this.autofocus = false,
    this.fit = BoxFit.fill,
    required this.onTap,
  });
  @override
  State<GlassPicTile> createState() => _GlassPicTileState();
}

class _GlassPicTileState extends State<GlassPicTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final r = math.min(c.maxWidth, c.maxHeight) * 0.11; // köşe yarıçapı ≈ görseldekiyle
      return Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: Image.asset(
              'assets/Gen/glass_${widget.id}.webp',
              fit: widget.fit,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: kGlassBlue,
                  borderRadius: BorderRadius.circular(r),
                ),
              ),
            ),
          ),
          if (_f)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(r),
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: const [
                    BoxShadow(color: Color(0x992F6BFF), blurRadius: 18),
                  ],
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
    });
  }
}
