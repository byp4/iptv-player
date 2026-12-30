part of 'main.dart';

// Tüm ekranların arka planı siyah.
class Bg extends StatelessWidget {
  final Widget child;
  const Bg({super.key, required this.child});
  @override
  Widget build(BuildContext context) => isNeon
      ? NeonBackdrop(child: child)
      : GlassBackdrop(child: child);
}

class FocusCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool autofocus;
  final double radius;
  final EdgeInsets padding;
  final VoidCallback? onFocus; // odak bu karta gelince (kumanda ile gezerken)
  final FocusNode? focusNode;
  const FocusCard({
    super.key,
    required this.child,
    required this.onTap,
    this.onFocus,
    this.focusNode,
    this.autofocus = false,
    this.radius = 20,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: isBlack
            ? (_f ? const Color(0xFF1C1C1C) : kBlackCard)
            : isNeon
            ? (_f ? const Color(0xFF1B2170) : const Color(0xFF10143F))
            : (_f ? const Color(0xFF24242D) : const Color(0xFF14141A)),
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
            color: _f
                ? kAccent
                : (isNeon ? const Color(0x553D4FFF) : kBorder),
            width: _f ? 3 : 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          borderRadius: BorderRadius.circular(widget.radius),
          onFocusChange: (v) {
            setState(() => _f = v);
            if (v) widget.onFocus?.call();
          },
          onTap: widget.onTap,
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}

/// Kumandada Tamam/Select tuşunu hem kısa basma hem basılı tutma olarak ayırır.
/// Normalde Select tuşu basıldığı anda tıklama sayılır; basılı tutmayı
/// yakalamak için tuşu burada karşılıyor, bırakınca [onTap]'ı çağırıyoruz.
/// [onLong] null ise tuşlara karışmaz (dokunmatikte hiçbir etkisi yoktur).
class LongSelect extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLong;
  const LongSelect({
    super.key,
    required this.child,
    required this.onTap,
    this.onLong,
  });
  @override
  State<LongSelect> createState() => _LongSelectState();
}

class _LongSelectState extends State<LongSelect> {
  bool _down = false;
  bool _fired = false;

  static bool _isSelect(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.select ||
      k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter ||
      k == LogicalKeyboardKey.gameButtonA;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, e) {
        if (widget.onLong == null || !_isSelect(e.logicalKey)) {
          return KeyEventResult.ignored;
        }
        if (e is KeyDownEvent) {
          _down = true;
          _fired = false;
        } else if (e is KeyRepeatEvent) {
          if (_down && !_fired) {
            _fired = true;
            widget.onLong!();
          }
        } else if (e is KeyUpEvent) {
          final tap = _down && !_fired;
          _down = false;
          if (tap) widget.onTap();
        }
        return KeyEventResult.handled;
      },
      child: widget.child,
    );
  }
}

/// Kumandayla odaklanabilen yuvarlak simge düğmesi (kartın yanında ayrı durur).
class FocusIconBtn extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
  const FocusIconBtn({
    super.key,
    required this.icon,
    required this.onTap,
    this.danger = false,
  });
  @override
  State<FocusIconBtn> createState() => _FocusIconBtnState();
}

class _FocusIconBtnState extends State<FocusIconBtn> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _f ? const Color(0xFF24242D) : const Color(0xFF14141A),
        shape: BoxShape.circle,
        border: Border.all(color: _f ? kAccent : kBorder, width: _f ? 3 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Icon(widget.icon,
                color: widget.danger && _f ? Colors.redAccent : Colors.white),
          ),
        ),
      ),
    );
  }
}

class FocusTile extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Gradient gradient;
  final bool autofocus;
  final double radius;
  final VoidCallback? onFocus; // odak bu kutucuğa gelince
  final FocusNode? focusNode;
  const FocusTile({
    super.key,
    required this.child,
    required this.onTap,
    required this.gradient,
    this.autofocus = false,
    this.radius = 24,
    this.onFocus,
    this.focusNode,
  });
  @override
  State<FocusTile> createState() => _FocusTileState();
}

class _FocusTileState extends State<FocusTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _f ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 150),
      child: Container(
        decoration: BoxDecoration(
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
              color: _f
                  ? kAccent
                  : (isNeon ? const Color(0x553D4FFF) : Colors.transparent),
              width: 3),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            focusNode: widget.focusNode,
            borderRadius: BorderRadius.circular(widget.radius),
            onFocusChange: (v) {
              setState(() => _f = v);
              if (v) widget.onFocus?.call();
            },
            onTap: widget.onTap,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Logosu olmayan (veya yüklenemeyen) kanallar için standart TV görseli.
/// Düz dolgu + ince kenarlık: liste satırlarında bile ucuz.
Widget tvLogoFallback(double size, {double? radius}) {
  return SizedBox(
    width: size,
    height: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF222D42),
        borderRadius: BorderRadius.circular(radius ?? size * 0.22),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Center(
        child: Icon(Icons.tv_rounded,
            size: size * 0.58, color: const Color(0xFFE3E9F4)),
      ),
    ),
  );
}

bool _hasLogo(String? l) => l != null && l.trim().isNotEmpty;

Widget logoBox(String? logo, double size) {
  if (!_hasLogo(logo)) return tvLogoFallback(size);
  return SizedBox(
    width: size,
    height: size,
    child: Image(
      image: ResizeImage(DiskImage(logo!.trim()), width: 96),
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => tvLogoFallback(size),
    ),
  );
}

/// Oynatıcı üst çubuğundaki logo: kanalın kendi logosu varsa zeminsiz
/// (şeffaf) gösterilir; yoksa / yüklenemezse standart TV görseli çıkar
/// (eskiden beyaz kutu içinde beyaz ikon görünmez oluyordu).
Widget channelLogoPlate(String? logo, double size, double radius, double pad) {
  if (!_hasLogo(logo)) return tvLogoFallback(size, radius: radius);
  return SizedBox(
    width: size,
    height: size,
    child: Image(
      image: ResizeImage(DiskImage(logo!.trim()), width: 192),
      fit: BoxFit.contain,
      frameBuilder: (context, child, frame, sync) {
        if (frame == null && !sync) return tvLogoFallback(size, radius: radius);
        // Beyaz zemin yok: sadece kanal logosu görünür.
        return Padding(padding: EdgeInsets.all(pad), child: child);
      },
      errorBuilder: (_, __, ___) => tvLogoFallback(size, radius: radius),
    ),
  );
}

PreferredSizeWidget transparentBar(String title) {
  return AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    title: Text(title),
  );
}

// ------------------------------------------------------------- PIN VE DIYALOGLAR

// ---- PIN diyalogları: oynatıcı temasıyla aynı cam görünüm, ama lacivert yerine SİYAH.
// (yarı saydam degrade dolgu, ince beyaz kenar, beyaz halkalı cam düğmeler)

Future<bool> askPin(BuildContext context, {String title = 'PIN gir'}) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      void submit() => Navigator.pop(ctx, ctrl.text == app.pin);
      return GlassPinDialog(
        title: title,
        children: [
          GlassPinField(
            controller: ctrl,
            hint: 'PIN',
            autofocus: true,
            onSubmitted: (_) => submit(),
          ),
        ],
        actions: [
          GlassBtn(label: 'Vazgeç', onTap: () => Navigator.pop(ctx, false)),
          GlassBtn(label: 'Tamam', primary: true, onTap: submit),
        ],
      );
    },
  );
  if (ok == false && ctrl.text.isNotEmpty && ctrl.text != app.pin) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Yanlış PIN')));
    }
  }
  return ok == true;
}

Future<String?> newPinDialog(BuildContext context) {
  final a = TextEditingController();
  final b = TextEditingController();
  String? err;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) {
        void submit() {
          if (a.text.length < 4) {
            setSt(() => err = 'En az 4 rakam gir');
            return;
          }
          if (a.text != b.text) {
            setSt(() => err = "PIN'ler aynı değil");
            return;
          }
          Navigator.pop(ctx, a.text);
        }

        return GlassPinDialog(
          title: 'Yeni PIN',
          children: [
            GlassPinField(
              controller: a,
              hint: 'PIN (4-6 rakam)',
              autofocus: true,
              onSubmitted: (_) => FocusScope.of(ctx).nextFocus(),
            ),
            const SizedBox(height: 12),
            GlassPinField(
              controller: b,
              hint: 'PIN tekrar',
              onSubmitted: (_) => submit(),
            ),
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(err!,
                    style: const TextStyle(
                        color: Colors.redAccent, fontSize: 15)),
              ),
          ],
          actions: [
            GlassBtn(label: 'Vazgeç', onTap: () => Navigator.pop(ctx)),
            GlassBtn(label: 'Kaydet', primary: true, onTap: submit),
          ],
        );
      },
    ),
  );
}

/// Siyah cam diyalog yüzeyi (oynatıcı menüleriyle aynı yapı, lacivert yerine siyah).
class GlassPinDialog extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  const GlassPinDialog({
    super.key,
    required this.title,
    required this.children,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final u = math.max(_glassUnit(context), 0.9);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 460 * u),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24 * u),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCC000000), Color(0xE6000000)],
            ),
            border: Border.all(color: const Color(0x33FFFFFF), width: 1.3),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(26 * u, 24 * u, 26 * u, 22 * u),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 24 * u,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  SizedBox(height: 18 * u),
                  ...children,
                  SizedBox(height: 22 * u),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) SizedBox(width: 12 * u),
                        actions[i],
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// PIN giriş alanı: cam kutu; kumandada yön tuşlarıyla alandan çıkılabilir.
class GlassPinField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  const GlassPinField({
    super.key,
    required this.controller,
    required this.hint,
    this.autofocus = false,
    this.onSubmitted,
  });
  @override
  State<GlassPinField> createState() => _GlassPinFieldState();
}

class _GlassPinFieldState extends State<GlassPinField> {
  late final FocusNode _fn = FocusNode(onKeyEvent: _key);

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final c = widget.controller;
    final sel = c.selection;
    final atStart = !sel.isValid || (sel.isCollapsed && sel.baseOffset <= 0);
    final atEnd =
        !sel.isValid || (sel.isCollapsed && sel.baseOffset >= c.text.length);
    TraversalDirection? d;
    if (k == LogicalKeyboardKey.arrowDown) {
      d = TraversalDirection.down;
    } else if (k == LogicalKeyboardKey.arrowUp) {
      d = TraversalDirection.up;
    } else if (k == LogicalKeyboardKey.arrowRight && atEnd) {
      d = TraversalDirection.right;
    } else if (k == LogicalKeyboardKey.arrowLeft && atStart) {
      d = TraversalDirection.left;
    }
    if (d == null) return KeyEventResult.ignored;
    node.focusInDirection(d);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _fn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = math.max(_glassUnit(context), 0.9);
    OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14 * u),
          borderSide: BorderSide(color: c, width: w),
        );
    return fm.TextField(
      controller: widget.controller,
      focusNode: _fn,
      autofocus: widget.autofocus,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      onSubmitted: widget.onSubmitted,
      style: TextStyle(fontSize: 22 * u, color: Colors.white, letterSpacing: 3),
      decoration: InputDecoration(
        hintText: tr(widget.hint),
        hintStyle: TextStyle(
            fontSize: 19 * u, color: const Color(0x80FFFFFF), letterSpacing: 0),
        counterText: '',
        filled: true,
        fillColor: const Color(0x1AFFFFFF),
        contentPadding:
            EdgeInsets.symmetric(horizontal: 18 * u, vertical: 14 * u),
        border: b(const Color(0x33FFFFFF), 1.2),
        enabledBorder: b(const Color(0x33FFFFFF), 1.2),
        focusedBorder: b(Colors.white, 2.4),
      ),
    );
  }
}

/// Oynatıcıdaki yuvarlak cam düğmelerin hap biçimi: yarı saydam dolgu + beyaz halka,
/// kumanda odağında kalın beyaz halka.
class GlassBtn extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;
  const GlassBtn({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
  });
  @override
  State<GlassBtn> createState() => _GlassBtnState();
}

class _GlassBtnState extends State<GlassBtn> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = math.max(_glassUnit(context), 0.9);
    final r = BorderRadius.circular(40 * u);
    final p = widget.primary;
    return Transform.scale(
      scale: _f ? 1.06 : 1.0,
      child: InkWell(
        borderRadius: r,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 12 * u),
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _f
                  ? const [Color(0x59FFFFFF), Color(0x33FFFFFF)]
                  : (p
                      ? const [Color(0x40FFFFFF), Color(0x1FFFFFFF)]
                      : const [Color(0x1FFFFFFF), Color(0x0FFFFFFF)]),
            ),
            border: Border.all(
              color: _f
                  ? Colors.white
                  : (p ? const Color(0x8CFFFFFF) : const Color(0x55FFFFFF)),
              width: _f ? 2.6 : 1.5,
            ),
          ),
          child: Text(widget.label,
              style: TextStyle(
                  fontSize: 19 * u,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      ),
    );
  }
}

Future<void> chooseOption(BuildContext context, String title, String key,
    Map<String, String> opts, String def,
    {bool reload = false, bool glass = false}) async {
  final cur = app.s(key, def);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) {
      final items = <Widget>[
        for (final e in opts.entries)
          ListTile(
            title: Text(e.value),
            trailing:
                e.key == cur ? Icon(Icons.check, color: kAccent) : null,
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ];
      return _GlassDialog(title: Text(title), children: items);
    },
  );
  if (v != null && v != cur) {
    await app.setS(key, v);
    if (reload) app.load();
  }
}

Future<void> launchExternal(String url, String which) async {
  String? pkg;
  if (which == 'vlc') pkg = 'org.videolan.vlc';
  if (which == 'mx') pkg = 'com.mxtech.videoplayer.ad';
  try {
    await AndroidIntent(
      action: 'action_view',
      data: Uri.encodeFull(url),
      type: 'video/*',
      package: pkg,
    ).launch();
  } catch (_) {}
}

/// Kilitli kategorideyse PIN sorar; devam edilebilirse true döner.
Future<bool> checkChannelPin(BuildContext context, Channel c) async {
  final g = groupOf(c);
  if (app.pin.isNotEmpty && app.locked.contains(g) && !app.unlocked.contains(g)) {
    final ok = await askPin(context);
    if (!ok) return false;
    app.unlocked.add(g);
  }
  return true;
}

Future<void> openChannel(BuildContext context, List<Channel> list, int i) async {
  final c = list[i];
  if (!await checkChannelPin(context, c)) return;
  if (!context.mounted) return;
  final ext = app.s('ext_player', 'internal');
  if (ext != 'internal') {
    app.addRecent(c.url);
    await launchExternal(c.url, ext);
    return;
  }
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PlayerPage(channels: list, index: i)),
  );
}

void showAccountSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: app,
        builder: (_, __) => ListView(
          shrinkWrap: true,
          children: [
            for (final a in app.accounts)
              ListTile(
                leading: Icon(
                  a.id == app.activeId
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: a.id == app.activeId ? kAccent : null,
                ),
                title: Text(a.name),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Align(
                      alignment: Alignment.centerLeft, child: AccBadge(a.type)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(a);
                },
              ),
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: const Text('QR ile liste yükle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const QrUploadPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Oynatma listesi ekle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountEditPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('Oynatma listesini yönet'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountsPage()));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Ayarlar pencereleri: oynatıcı menüleriyle aynı cam panel, ekranın sağında.
class _SetDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final bool scrollable; // içerik zaten her zaman kaydırılabilir
  const _SetDialog(
      {this.title, this.content, this.actions, this.scrollable = false});

  @override
  Widget build(BuildContext context) {
    final u = _glassUnit(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      alignment: Alignment.centerRight,
      insetPadding: const EdgeInsets.fromLTRB(40, 24, 12, 24),
      child: _GlassSurface(
        radius: 24 * u,
        child: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
                  child: DefaultTextStyle(
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w600),
                      child: title!),
                ),
              if (content != null)
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
                    child: content!,
                  ),
                ),
              if (actions != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: actions!,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


// Premium ikonu: taçlı elmas + iki parıltı. Premium'un geçtiği her yerde bu kullanılır.
class PremiumGem extends StatelessWidget {
  final double size;
  final Color color;
  const PremiumGem({super.key, this.size = 24, this.color = Colors.white});
  @override
  Widget build(BuildContext context) => SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GemPainter(color)));
}

class _GemPainter extends CustomPainter {
  final Color color;
  const _GemPainter(this.color);

  // 4 köşeli parıltı (24x24 uzayında).
  Path _sparkle(double cx, double cy, double r) {
    final k = r * 0.22;
    return Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx + k, cy - k, cx + r, cy)
      ..quadraticBezierTo(cx + k, cy + k, cx, cy + r)
      ..quadraticBezierTo(cx - k, cy + k, cx - r, cy)
      ..quadraticBezierTo(cx - k, cy - k, cx, cy - r)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    // Elmas gövdesi
    canvas.drawPath(
        Path()
          ..moveTo(3.5, 10.5)
          ..lineTo(7, 7.2)
          ..lineTo(17, 7.2)
          ..lineTo(20.5, 10.5)
          ..lineTo(12, 21)
          ..close(),
        fill);
    // Taç
    canvas.drawPath(
        Path()
          ..moveTo(8.8, 5.6)
          ..lineTo(8.2, 2.2)
          ..lineTo(10.4, 3.9)
          ..lineTo(12, 1.6)
          ..lineTo(13.6, 3.9)
          ..lineTo(15.8, 2.2)
          ..lineTo(15.2, 5.6)
          ..close(),
        fill);
    // Parıltılar
    canvas.drawPath(_sparkle(21.2, 4.6, 2.0), fill);
    canvas.drawPath(_sparkle(2.8, 19.2, 1.7), fill);
    // Yüzey çizgileri (oyuk)
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawPath(
        Path()
          ..moveTo(3.8, 10.5)
          ..lineTo(20.2, 10.5)
          ..moveTo(7.4, 7.6)
          ..lineTo(9.6, 10.5)
          ..lineTo(12, 20.2)
          ..lineTo(14.4, 10.5)
          ..lineTo(16.6, 7.6),
        cut);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GemPainter old) => old.color != color;
}

// Seçici bir kategori satırına gelince, adı kesikse satır hemen sağa doğru açılıp
// tam adı gösterir. Liste kaymaz; odak ayrılınca hemen kapanır.
class CatExpand extends StatefulWidget {
  final bool focused;
  final String label;
  final TextStyle style;
  final double reserved; // satırda ada kalmayan genişlik (boşluk, çizgi, sayı)
  final double radius;
  final Widget child;
  const CatExpand({
    super.key,
    required this.focused,
    required this.label,
    required this.style,
    required this.reserved,
    required this.radius,
    required this.child,
  });
  @override
  State<CatExpand> createState() => _CatExpandState();
}

class _CatExpandState extends State<CatExpand> {
  final LayerLink _link = LayerLink();
  final OverlayPortalController _portal = OverlayPortalController();
  Size _size = Size.zero;

  @override
  void didUpdateWidget(CatExpand old) {
    super.didUpdateWidget(old);
    if (old.focused == widget.focused && old.label == widget.label) return;
    // Çizim sırasında katman değiştirilemez: kare bitince kapat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _portal.isShowing) _portal.hide();
    });
    if (widget.focused) {
      // Odak kaydırması yalnızca iç kutuyu hizalıyor, üst/alt çerçeve birkaç piksel
      // kesiliyordu. Satırın tamamını (çerçevesiyle) görünür yap.
      // Tam ad beklemeden açılır (kapatma geri çağrısından sonra çalışır).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showWhole();
        _open();
      });
    }
  }

  void _showWhole() {
    if (!mounted || !widget.focused) return;
    for (final p in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: p);
    }
  }

  void _open() {
    if (!mounted || !widget.focused) return;
    final size = context.size;
    if (size == null) return;
    final tp = TextPainter(
      text: TextSpan(
          text: widget.label,
          style: DefaultTextStyle.of(context).style.merge(widget.style)),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final cut = tp.width > size.width - widget.reserved;
    tp.dispose();
    if (!cut) return; // ad zaten tam görünüyor
    setState(() => _size = size);
    _portal.show();
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => Positioned(
        left: 0,
        top: 0,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          child: IgnorePointer(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minWidth: _size.width,
                  maxWidth: math.max(_size.width, 420),
                  minHeight: _size.height),
              child: Material(
                color: isNeon
                    ? const Color(0xFF185FA5)
                    : const Color(0xFF2A2A34),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(widget.radius),
                  side: BorderSide(color: kAccent, width: 2.5),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(widget.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: widget.style.copyWith(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child: CompositedTransformTarget(link: _link, child: widget.child),
    );
  }
}

// Oynatma listesi türü rozeti (M3U / Xtream / Stalker).
class AccBadge extends StatelessWidget {
  final String type;
  const AccBadge(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    final (String label, IconData icon, Color bg, Color edge) = switch (type) {
      'xtream' => (
          'Xtream',
          Icons.bolt,
          const Color(0xFF3C3489),
          const Color(0xFFAFA9EC)
        ),
      'stalker' => (
          'Stalker',
          Icons.dns_outlined,
          const Color(0xFF085041),
          const Color(0xFF5DCAA5)
        ),
      _ => (
          'M3U',
          Icons.playlist_play,
          const Color(0xFF0C447C),
          const Color(0xFF85B7EB)
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: edge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ],
      ),
    );
  }
}

// Yükleniyor: dalgalanan beş çubuk (fragman penceresindekiyle aynı).
class LoadingBars extends StatefulWidget {
  final double height;
  const LoadingBars({super.key, this.height = 44});
  @override
  State<LoadingBars> createState() => _LoadingBarsState();
}

class _LoadingBarsState extends State<LoadingBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 1))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.height * 1.43, widget.height),
          painter: _BarsPainter(_c),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  final Animation<double> t;
  _BarsPainter(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 9; // 5 çubuk + 4 boşluk
    final paint = Paint()..color = Colors.white;
    for (var i = 0; i < 5; i++) {
      final phase = (t.value - i * 0.1) % 1.0;
      final h = size.height * (0.675 - 0.325 * math.cos(2 * math.pi * phase));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(i * 2 * w, (size.height - h) / 2, w, h),
              Radius.circular(w / 2)),
          paint);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.t != t;
}
