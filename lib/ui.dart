part of 'main.dart';

// Projedeki tüm TextField bunu kullanır: kumandada aşağı/yukarı alan değiştirir.
class TextField extends StatelessWidget {
  final TextEditingController? controller;
  final bool autofocus;
  final bool obscureText;
  final TextInputType? keyboardType;
  final int? maxLength;
  final int? maxLines;
  final InputDecoration? decoration;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  const TextField({
    super.key,
    this.controller,
    this.autofocus = false,
    this.obscureText = false,
    this.keyboardType,
    this.maxLength,
    this.maxLines = 1,
    this.decoration,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    _watchLang(context);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
          FocusScope.of(context).focusInDirection(TraversalDirection.down);
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
          FocusScope.of(context).focusInDirection(TraversalDirection.up);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: fm.TextField(
        controller: controller,
        autofocus: autofocus,
        obscureText: obscureText,
        keyboardType: keyboardType,
        maxLength: maxLength,
        maxLines: maxLines,
        style: style,
        decoration: decoration?.copyWith(
          hintText: decoration?.hintText == null ? null : tr(decoration!.hintText!),
          labelText:
              decoration?.labelText == null ? null : tr(decoration!.labelText!),
          helperText:
              decoration?.helperText == null ? null : tr(decoration!.helperText!),
        ),
        onChanged: onChanged,
        textInputAction: textInputAction ?? TextInputAction.next,
        onSubmitted: (v) {
          onSubmitted?.call(v);
          FocusScope.of(context).nextFocus();
        },
      ),
    );
  }
}

String kfmt(int n) {
  if (n < 1000) return '$n';
  final s = (n / 1000).toStringAsFixed(1);
  final t = s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  return '${t.replaceAll('.', ',')}K';
}

String foldTr(String s) {
  const m = {
    'ı': 'i', 'İ': 'i', 'ş': 's', 'Ş': 's', 'ğ': 'g', 'Ğ': 'g',
    'ü': 'u', 'Ü': 'u', 'ö': 'o', 'Ö': 'o', 'ç': 'c', 'Ç': 'c',
  };
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    b.write(m[ch] ?? ch.toLowerCase());
  }
  return b.toString();
}

final Expando<String> _foldName = Expando<String>();
final Expando<String> _foldGroup = Expando<String>();
String foldedName(Channel c) => _foldName[c] ??= foldTr(c.name);
String foldedGroup(Channel c) => _foldGroup[c] ??= foldTr(groupOf(c));

Widget appLogo(double size) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.24),
    child: Image.asset(
      'assets/gen/logo.png',
      width: size,
      height: size,
      cacheWidth: (size * 3).round(),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: size,
        height: size,
        color: const Color(0xFF1B1B25),
        child: const Icon(Icons.live_tv, color: Color(0xFFFFC107)),
      ),
    ),
  );
}

class ProBadge extends StatelessWidget {
  const ProBadge({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF22A559),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text('PREMIUM',
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 1.5)),
    );
  }
}

// TMDB afişleri çoğu panelde "original" boyutta gelir (1-3 MB). Izgara için w342 yeter.
final RegExp _tmdbBig =
    RegExp(r'(image\.tmdb\.org/t/p/)(original|w1280|w780|w500)/');

// Büyük görsel bilgisi sonradan gelen içeriğin adresi: ilgili afiş kartı yenilensin.
final ValueNotifier<String> cmArrived = ValueNotifier<String>('');

// [fallbacks]: ilk adres boşsa ya da açılmazsa sırayla denenir.
Widget posterImg(String? url,
    {int cacheWidth = 240, List<String?> fallbacks = const []}) {
  final ph = Container(
    color: const Color(0xFF1B1B25),
    child: const Center(
        child: Icon(Icons.movie_outlined, color: Colors.white24, size: 36)),
  );
  Widget next() => fallbacks.isEmpty
      ? ph
      : posterImg(fallbacks.first,
          cacheWidth: cacheWidth, fallbacks: fallbacks.sublist(1));
  if (url == null || url.isEmpty) return next();
  final u = cacheWidth <= 400 ? url.replaceFirstMapped(_tmdbBig, (m) => '${m[1]}w342/') : url;
  return _IdlePoster(
      key: ValueKey('$u@$cacheWidth'),
      image: ResizeImage(DiskImage(u), width: cacheWidth), // küçük doku = daha az GPU/bellek
      placeholder: ph,
      onError: fallbacks.isEmpty ? null : next);
}

/// Afişi ancak kart ekranda 200 ms kalırsa çözer: hızlı gezinirken geçilen
/// kartlar hiç yüklenmez. Bellekte hazır olan afiş beklemeden çizilir.
class _IdlePoster extends StatefulWidget {
  final ImageProvider image;
  final Widget placeholder;
  final Widget Function()? onError; // yedek görsel
  const _IdlePoster(
      {super.key,
      required this.image,
      required this.placeholder,
      this.onError});
  @override
  State<_IdlePoster> createState() => _IdlePosterState();
}

class _IdlePosterState extends State<_IdlePoster> {
  bool _go = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    widget.image.obtainKey(ImageConfiguration.empty).then((k) {
      if (PaintingBinding.instance.imageCache.containsKey(k)) _go = true;
    });
    if (!_go) {
      _t = Timer(const Duration(milliseconds: 200), () {
        if (mounted) setState(() => _go = true);
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ph = widget.placeholder;
    if (!_go) return ph;
    return Image(
    image: widget.image,
    fit: BoxFit.cover,
    filterQuality: FilterQuality.low,
    gaplessPlayback: true,
    errorBuilder: (_, __, ___) => widget.onError?.call() ?? ph,
    frameBuilder: (c, child, frame, sync) =>
        (frame == null && !sync) ? ph : child,
    );
  }
}

/// Kategori açılınca ekranın hemen altındaki afişleri arka planda diske indirir.
void prefetchPosters(List<Channel> l, {int from = 12, int to = 44, int cacheWidth = 300}) {
  for (var i = from; i < to && i < l.length; i++) {
    final url = l[i].logo;
    if (url == null || url.isEmpty) continue;
    final u = cacheWidth <= 400
        ? url.replaceFirstMapped(_tmdbBig, (m) => '${m[1]}w342/')
        : url;
    DiskImageCache.prefetch(u);
  }
}

class PosterCard extends StatefulWidget {
  final Channel item;
  final VoidCallback onTap;
  final int? rank;
  final bool showTitle;
  final double? progress; // 0-1: "devam et" kartlarında alt çubuk
  final FocusNode? focusNode;
  final VoidCallback? onFocus; // odak bu karta gelince (kumanda ile gezerken)
  final KeyEventResult Function(FocusNode, KeyEvent)? onKey;
  final bool autofocus;
  final int cacheWidth; // afiş doku genişliği (büyük afişler için artırılır)
  // false: Cinemeta araması yapılmaz (yalnızca önbellekteki afiş/puan kullanılır).
  final bool fetchMeta;
  const PosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.rank,
    this.showTitle = true,
    this.progress,
    this.focusNode,
    this.onFocus,
    this.onKey,
    this.autofocus = false,
    this.cacheWidth = 240,
    this.fetchMeta = true,
  });
  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  bool _f = false;
  int _rtries = 0; // Cinemeta aramasını yeniden deneme sayacı
  double _rate = 0; // Cinemeta IMDb puanı
  String? _poster; // Cinemeta afişi (yoksa listedeki afiş)

  @override
  void initState() {
    super.initState();
    cmArrived.addListener(_onArrived);
    _loadMeta();
  }

  @override
  void dispose() {
    cmArrived.removeListener(_onArrived);
    super.dispose();
  }

  void _onArrived() {
    if (mounted && cmArrived.value == widget.item.url) setState(() {});
  }

  // Sıra: Cinemeta afişi, listedeki afiş, en son büyük arka plan görseli.
  Widget _art(Channel c) {
    final m = cmCached(c);
    final p = _poster ?? m?.poster;
    return posterImg(p == null || p.isEmpty ? null : cmPoster(p, 'medium'),
        cacheWidth: widget.cacheWidth,
        fallbacks: [c.logo, m?.background]);
  }

  @override
  void didUpdateWidget(PosterCard old) {
    super.didUpdateWidget(old);
    if (old.item.url != widget.item.url) _loadMeta();
  }

  // Afiş ve puan tek kaynaktan (Cinemeta) gelir. İstek yalnızca ekranda görünen
  // (oluşturulmuş) kartlar için, kart hâlâ ekrandaysa yapılır: hızlı kaydırmada istek birikmez.
  void _loadMeta() {
    final c = widget.item;
    _rate = ratingCached(c);
    _poster = cmPosterCached(c);
    if (c.kind == Kind.live || !widget.fetchMeta) return;
    if (cmKnown(c) && cmCached(c) != null) return;
    if (cmKnown(c)) return; // Cinemeta'da yok: listedeki afiş kullanılır
    // Hızlı kaydırmada ekrandan geçen kartlar için istek atılmaz.
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted || widget.item.url != c.url) return;
      cmLite(c, alive: () => mounted && widget.item.url == c.url).then((m) {
        if (!mounted || widget.item.url != c.url) return;
        if (m != null) {
          setState(() {
            if (m.rating > 0) _rate = m.rating;
            if (m.poster.isNotEmpty) _poster = m.poster;
          });
        } else if (!cmKnown(c) && _rtries++ < 1) {
          Future.delayed(const Duration(seconds: 8), () {
            if (mounted && widget.item.url == c.url) _loadMeta();
          });
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.item;
    final rate = _rate > 0 ? _rate : (c.rating < 10 ? c.rating : 0.0);
    return RepaintBoundary(
      child: Material(
      color: Colors.transparent,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: widget.onKey,
        child: InkWell(
        borderRadius: BorderRadius.circular(16),
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onFocusChange: (v) {
          setState(() => _f = v);
          if (v) widget.onFocus?.call();
        },
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: _f ? kAccent : Colors.transparent, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  clipBehavior: Clip.hardEdge,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _art(c),
                      if (widget.rank != null)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: kAccent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('${widget.rank}',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: kOnAccent,
                                    fontSize: 15)),
                          ),
                        ),
                      if (widget.progress != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(
                            value: widget.progress,
                            minHeight: 5,
                            backgroundColor: const Color(0x99000000),
                            color: kAccent,
                          ),
                        ),
                      // Sağ alt: IMDb puanı
                      if (rate > 0 && widget.progress == null)
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xCC000000),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('★ ${rate.toStringAsFixed(1)}',
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFFFFD54F))),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.showTitle)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
                child: Text(c.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
              ),
          ],
        ),
      ))),
    );
  }
}

// ---------------------------------------------------------------------------
// Boş ekran (hesap yok): camsı TV simgesi + ışıklı gradyan "Oynatma listesi ekle" düğmesi.
// ---------------------------------------------------------------------------
class GlassTvIcon extends StatelessWidget {
  final double size; // genişlik
  const GlassTvIcon({super.key, this.size = 130});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * 0.92,
        child: CustomPaint(painter: _GlassTvPainter()),
      );
}

class _GlassTvPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    const cyan = Color(0xFF5CE1FF);
    const violet = Color(0xFF9B6BFF);
    const pink = Color(0xFFD16BFF);

    // Gövde ölçüleri (üstte anten payı, altta ayak payı).
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.22, w * 0.92, h * 0.64),
        Radius.circular(w * 0.12));
    final screen = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.33, w * 0.68, h * 0.42),
        Radius.circular(w * 0.07));

    // Anten ve ayaklar.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.045
      ..shader = const LinearGradient(colors: [cyan, violet])
          .createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawLine(
        Offset(w * 0.36, h * 0.22), Offset(w * 0.26, h * 0.06), line);
    canvas.drawLine(
        Offset(w * 0.64, h * 0.22), Offset(w * 0.74, h * 0.06), line);
    canvas.drawLine(
        Offset(w * 0.22, h * 0.86), Offset(w * 0.16, h * 0.96), line);
    canvas.drawLine(
        Offset(w * 0.78, h * 0.86), Offset(w * 0.84, h * 0.96), line);

    // Cam gövde.
    canvas.drawRRect(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cyan.withOpacity(0.55),
              const Color(0xFF6C7BFF).withOpacity(0.50),
              pink.withOpacity(0.55),
            ],
          ).createShader(body.outerRect));
    canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.02
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.85),
              Colors.white.withOpacity(0.15),
              Colors.white.withOpacity(0.5),
            ],
          ).createShader(body.outerRect));

    // Ekran.
    canvas.drawRRect(
        screen,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFBDEBFF).withOpacity(0.75),
              const Color(0xFF8C9BFF).withOpacity(0.65),
              const Color(0xFFC77BFF).withOpacity(0.70),
            ],
          ).createShader(screen.outerRect));
    canvas.drawRRect(
        screen,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.012
          ..color = Colors.white.withOpacity(0.55));

    // Üst yansıma.
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.04, h * 0.22)
          ..lineTo(w * 0.55, h * 0.22)
          ..lineTo(w * 0.30, h * 0.52)
          ..lineTo(w * 0.04, h * 0.52)
          ..close(),
        Paint()..color = Colors.white.withOpacity(0.10));
    canvas.restore();

    // Oynat üçgeni (yumuşak parlamalı).
    final c = screen.center;
    final tw = w * 0.17;
    final tri = Path()
      ..moveTo(c.dx - tw * 0.42, c.dy - tw * 0.62)
      ..lineTo(c.dx + tw * 0.70, c.dy)
      ..lineTo(c.dx - tw * 0.42, c.dy + tw * 0.62)
      ..close();
    canvas.drawPath(tri, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class GlowPillButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool autofocus;
  const GlowPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.add,
    this.autofocus = false,
  });

  @override
  State<GlowPillButton> createState() => _GlowPillButtonState();
}

class _GlowPillButtonState extends State<GlowPillButton> {
  bool _f = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      onFocusChange: (v) => setState(() => _f = v),
      onKeyEvent: (node, e) {
        final k = e.logicalKey;
        if (e is KeyDownEvent &&
            (k == LogicalKeyboardKey.select ||
                k == LogicalKeyboardKey.enter ||
                k == LogicalKeyboardKey.numpadEnter ||
                k == LogicalKeyboardKey.gameButtonA)) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: Transform.scale(
          scale: _f ? 1.06 : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              gradient: const LinearGradient(
                colors: [Color(0xFF4FC3FF), Color(0xFF7B61FF), Color(0xFFC044FF)],
              ),
              border: Border.all(
                  color: _f
                      ? Colors.white
                      : const Color(0xFFFFB3F0).withOpacity(0.75),
                  width: _f ? 2.4 : 1.6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, color: Colors.white, size: 24),
                const SizedBox(width: 12),
                Text(widget.label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
