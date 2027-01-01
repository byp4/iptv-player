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


// TMDB afişleri çoğu panelde "original" boyutta gelir (1-3 MB). Izgara için w342 yeter.
final RegExp _tmdbBig =
    RegExp(r'(image\.tmdb\.org/t/p/)(original|w1280|w780|w500)/');

// Büyük görsel bilgisi sonradan gelen içeriğin adresi: ilgili afiş kartı yenilensin.
final ValueNotifier<String> cmArrived = ValueNotifier<String>('');

// [fallbacks]: ilk adres boşsa ya da açılmazsa sırayla denenir.
String _posterUrl(String url, int cacheWidth) => cacheWidth <= 400
    ? url.replaceFirstMapped(_tmdbBig, (m) => '${m[1]}w342/')
    : url;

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
  final u = _posterUrl(url, cacheWidth);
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
      _t = Timer(const Duration(milliseconds: 80), () {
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
  bool _logoBad = false; // listedeki afiş açılmadı: Cinemeta'dan aranır
  bool get _hasLogo =>
      !_logoBad && (widget.item.logo ?? '').startsWith('http');
  Timer? _preT; // odak 300 ms kalırsa detay önden yüklenir

  @override
  void initState() {
    super.initState();
    cmArrived.addListener(_onArrived);
    _loadMeta();
  }

  @override
  void dispose() {
    _preT?.cancel();
    cmArrived.removeListener(_onArrived);
    super.dispose();
  }

  void _onArrived() {
    if (mounted && cmArrived.value == widget.item.url) setState(() {});
  }

  // Sıra: Cinemeta afişi, listedeki afiş, en son büyük arka plan görseli.
  // Ekrandaki afiş, yenisi belleğe inmeden değiştirilmez (görsel gidip gelmez).
  String? _shown;
  String? _loading;

  Widget _art(Channel c) {
    final m = cmCached(c);
    final p = _poster ?? m?.poster;
    // Listede afiş varsa o kullanılır; yalnızca yoksa / açılmazsa Cinemeta afişi.
    final want =
        _hasLogo || p == null || p.isEmpty ? c.logo : cmPoster(p, 'medium');
    if (_shown == null || _shown!.isEmpty) {
      _shown = want;
    } else if (want != null && want.isNotEmpty && want != _shown) {
      _swap(want);
    }
    return posterImg(_shown,
        cacheWidth: widget.cacheWidth, fallbacks: [c.logo, m?.background]);
  }

  void _swap(String url) {
    if (_loading == url) return;
    _loading = url;
    final item = widget.item.url;
    var failed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await precacheImage(
          ResizeImage(DiskImage(_posterUrl(url, widget.cacheWidth)),
              width: widget.cacheWidth),
          context,
          onError: (_, __) => failed = true);
      if (!mounted || failed || widget.item.url != item) return;
      setState(() => _shown = url);
    });
  }

  @override
  void didUpdateWidget(PosterCard old) {
    super.didUpdateWidget(old);
    if (old.item.url != widget.item.url) {
      _shown = null;
      _loading = null;
      _logoBad = false;
      _loadMeta();
    }
  }

  void _checkLogo(Channel c) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || widget.item.url != c.url) return;
      var failed = false;
      await precacheImage(
          ResizeImage(DiskImage(_posterUrl(c.logo!, widget.cacheWidth)),
              width: widget.cacheWidth),
          context,
          onError: (_, __) => failed = true);
      if (!failed || !mounted || widget.item.url != c.url) return;
      setState(() {
        _logoBad = true;
        _shown = null;
      });
      _loadMeta();
    });
  }

  // Afiş ve puan tek kaynaktan (Cinemeta) gelir. İstek yalnızca ekranda görünen
  // (oluşturulmuş) kartlar için, kart hâlâ ekrandaysa yapılır: hızlı kaydırmada istek birikmez.
  void _loadMeta() {
    final c = widget.item;
    _rate = ratingCached(c);
    _poster = cmPosterCached(c);
    if (c.kind == Kind.live || !widget.fetchMeta) return;
    if (_hasLogo) {
      _checkLogo(c);
      return;
    }
    if (cmKnown(c) && cmCached(c) != null) return;
    if (cmKnown(c)) return; // Cinemeta'da yok: listedeki afiş kullanılır
    // Hızlı kaydırmada ekrandan geçen kartlar için istek atılmaz.
    Future.delayed(const Duration(milliseconds: 120), () {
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
          _preT?.cancel();
          if (v) {
            widget.onFocus?.call();
            final c = widget.item;
            _preT = Timer(const Duration(milliseconds: 300), () {
              prefetchDetail(c,
                  alive: () => mounted && _f && widget.item.url == c.url);
            });
          }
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
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(c.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                ),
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
  final double size; // genişlik (yörünge halkası dahil)
  const GlassTvIcon({super.key, this.size = 220});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * 0.56,
        child: CustomPaint(painter: _GlassTvPainter()),
      );
}

class _GlassTvPainter extends CustomPainter {
  static Color get _cyan =>
      isBlack ? Colors.white : const Color(0xFF4FC3FF);
  static Color get _blue =>
      isBlack ? const Color(0xFFBDBDBD) : const Color(0xFF1668E8);
  static Color get _violet =>
      isBlack ? Colors.white : const Color(0xFF7A2BF0);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final edge = LinearGradient(colors: [_cyan, _blue, _violet])
        .createShader(Rect.fromLTWH(w * 0.26, 0, w * 0.50, h));

    // Eğik yörünge halkası (TV'nin arkasında).
    canvas.save();
    canvas.translate(w * 0.5, h * 0.56);
    canvas.rotate(-0.22);
    final orbit =
        Rect.fromCenter(center: Offset.zero, width: w * 0.98, height: h * 0.52);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..shader = LinearGradient(
              colors: isBlack
                  ? const [Color(0x66FFFFFF), Color(0x22FFFFFF), Color(0xCCFFFFFF)]
                  : const [Color(0x662F7BFF), Color(0x222F7BFF), Color(0xCC8A2BFF)])
          .createShader(orbit);
    canvas.drawOval(
        orbit,
        ring
          ..strokeWidth = 1.2);
    canvas.restore();

    // Anten ve ayaklar.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.012
      ..shader = edge;
    canvas.drawLine(
        Offset(w * 0.45, h * 0.20), Offset(w * 0.39, h * 0.02), line);
    canvas.drawLine(
        Offset(w * 0.57, h * 0.20), Offset(w * 0.63, h * 0.02), line);
    canvas.drawLine(
        Offset(w * 0.36, h * 0.86), Offset(w * 0.33, h * 0.97), line);
    canvas.drawLine(
        Offset(w * 0.66, h * 0.86), Offset(w * 0.69, h * 0.97), line);

    // Gövde: dolgu ve kenar.
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.20, w * 0.49, h * 0.68),
        Radius.circular(w * 0.045));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A8CF0), Color(0xFF12308F), Color(0xFF3B127A)],
          ).createShader(body.outerRect));
    canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.014
          ..shader = edge);
    canvas.drawRRect(
        body.deflate(w * 0.022),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withOpacity(0.18));

    // Oynat üçgeni.
    final c = body.center;
    final tw = w * 0.085;
    canvas.drawPath(
        Path()
          ..moveTo(c.dx - tw * 0.40, c.dy - tw * 0.62)
          ..lineTo(c.dx + tw * 0.66, c.dy)
          ..lineTo(c.dx - tw * 0.40, c.dy + tw * 0.62)
          ..close(),
        Paint()
          ..color = Colors.white
          ..strokeJoin = StrokeJoin.round);

    // Sağ alttaki "+" rozeti.
    final p = Offset(w * 0.735, h * 0.80);
    final r = w * 0.072;
    canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF4A4C86), Color(0xFF15163A)],
          ).createShader(Rect.fromCircle(center: p, radius: r)));
    canvas.drawCircle(
        p,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF9C9CFF).withOpacity(0.8));
    final plus = Paint()
      ..color = Colors.white
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.012;
    canvas.drawLine(p.translate(-r * 0.42, 0), p.translate(r * 0.42, 0), plus);
    canvas.drawLine(p.translate(0, -r * 0.42), p.translate(0, r * 0.42), plus);

    // Küçük ışık noktaları.
    final dot = Paint()..color = _cyan.withOpacity(0.8);
    canvas.drawCircle(Offset(w * 0.08, h * 0.30), 1.6, dot);
    canvas.drawCircle(Offset(w * 0.91, h * 0.72), 1.4, dot..color = _violet);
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
          scale: _f ? 1.04 : 1.0,
          // Buğulu cam (iOS tarzı): arka plan bulanık, yarı saydam beyaz, ince kenar.
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _f
                        ? const [Color(0x59FFFFFF), Color(0x33FFFFFF)]
                        : const [Color(0x2BFFFFFF), Color(0x14FFFFFF)],
                  ),
                  border: Border.all(
                      color: _f ? Colors.white : const Color(0x40FFFFFF),
                      width: _f ? 1.6 : 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Text(widget.label,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
