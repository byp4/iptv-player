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
        color: const Color(0xFFD4A82E),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text('PRO',
          style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 1.5)),
    );
  }
}

Widget posterImg(String? url) {
  final ph = Container(
    color: const Color(0xFF1B1B25),
    child: const Center(
        child: Icon(Icons.movie_outlined, color: Colors.white24, size: 36)),
  );
  if (url == null) return ph;
  return Image.network(
    url,
    fit: BoxFit.cover,
    cacheWidth: 320,
    errorBuilder: (_, __, ___) => ph,
    loadingBuilder: (c, w, p) => p == null ? w : ph,
  );
}

class PosterCard extends StatefulWidget {
  final Channel item;
  final VoidCallback onTap;
  final int? rank;
  final bool showTitle;
  final double? progress; // 0-1: "devam et" kartlarında alt çubuk
  const PosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.rank,
    this.showTitle = true,
    this.progress,
  });
  @override
  State<PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends State<PosterCard> {
  bool _f = false;
  String _age = '';
  String _desc = ''; // içerik simgeleri (yalnızca önbellekteyse)
  int _rtries = 0; // puan aramasını yeniden deneme sayacı
  int _tries = 0; // geçici hatada yaş/simge aramasını birkaç kez yeniden dener
  double _rate = 0; // listede puan yoksa IMDb'den gelen puan (M3U vb.)

  @override
  void initState() {
    super.initState();
    _loadAge();
  }

  @override
  void didUpdateWidget(PosterCard old) {
    super.didUpdateWidget(old);
    if (old.item.url != widget.item.url) _loadAge();
  }

  void _loadAge() {
    final c = widget.item;
    _rate = ratingCached(c);
    _desc = descCached(c);
    if (c.kind != Kind.live) {
      descFor(c).then((v) {
        if (mounted && v.isNotEmpty && widget.item.url == c.url) {
          setState(() => _desc = v);
        }
      });
    }
    if (_rate <= 0 && c.kind != Kind.live) {
      ratingFor(c).then((v) {
        if (!mounted || widget.item.url != c.url) return;
        if (v > 0) {
          setState(() => _rate = v);
        } else if (_rtries++ < 2) {
          // Geçici hata / ağ yoksa biraz sonra tekrar dene.
          Future.delayed(const Duration(seconds: 30), () {
            if (mounted && widget.item.url == c.url) _loadAge();
          });
        }
      });
    }
    _age = ageCached(c);
    if (_age.isNotEmpty || c.kind == Kind.live) return;
    ageFor(c).then((v) {
      if (!mounted || widget.item.url != c.url) return;
      if (v.isNotEmpty) {
        setState(() => _age = v);
      } else if (_tries++ < 3) {
        // IMDb geçici engellediyse / ağ yoksa: biraz sonra tekrar dene.
        Future.delayed(const Duration(seconds: 30), () {
          if (mounted && widget.item.url == c.url) _loadAge();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.item;
    final rate = c.rating > 0 ? c.rating : _rate;
    final age = c.kind == Kind.live ? '' : (_age.isNotEmpty ? _age : guessAge(c));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: _f ? Colors.white : Colors.transparent, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      posterImg(c.logo),
                      if (widget.rank != null)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B7BFF),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('${widget.rank}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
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
                      // Sağ üst: içerik simgeleri + yaş rozeti (her filmde/dizide var).
                      if (age.isNotEmpty)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_desc.isNotEmpty)
                                descBadges(_desc, size: 8),
                              ageBadge(age, size: 10),
                            ],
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
      ),
    );
  }
}
