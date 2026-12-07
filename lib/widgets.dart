part of 'main.dart';

// Ekran arka planı: Neon temasında neon zemin; Cam temasında yalnızca [glass] verilen
// (açık cam görünümlü) ekranlarda pastel cam zemin + açık tema kapsamı; diğerlerinde siyah.
// scope=false: yalnızca zemin çizilir, açık kapsam çağıran tarafından parça parça verilir.
class Bg extends StatelessWidget {
  final Widget child;
  final bool glass;
  final bool scope;
  const Bg({super.key, required this.child, this.glass = false, this.scope = true});
  @override
  Widget build(BuildContext context) {
    if (isNeon) return NeonBackdrop(child: child);
    if (isGlass && glass) {
      return GlassBackdrop(child: scope ? GlassScope(child: child) : child);
    }
    return ColoredBox(color: Colors.black, child: child);
  }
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
    final g = glassOn(context); // açık cam bölgesinde mi?
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: g
            ? null
            : (isNeon
                ? (_f ? const Color(0xFF1B2170) : const Color(0xFF10143F))
                : (_f ? const Color(0xFF24242D) : const Color(0xFF14141A))),
        gradient: g
            ? glassFill(a: _f ? 235 : 150, b: _f ? 205 : 105)
            : null,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
            color: _f
                ? (g ? kGlassBlue2 : kAccent)
                : (g
                    ? Colors.white.withAlpha(190)
                    : (isNeon ? const Color(0x553D4FFF) : kBorder)),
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
    final g = glassOn(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: g
            ? Colors.white.withAlpha(_f ? 235 : 150)
            : (_f ? const Color(0xFF24242D) : const Color(0xFF14141A)),
        shape: BoxShape.circle,
        border: Border.all(
            color: _f
                ? (g ? kGlassBlue2 : kAccent)
                : (g ? Colors.white.withAlpha(190) : kBorder),
            width: _f ? 3 : 1),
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
                color: widget.danger && _f
                    ? Colors.redAccent
                    : (g ? kGlassInk : Colors.white)),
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
  const FocusTile({
    super.key,
    required this.child,
    required this.onTap,
    required this.gradient,
    this.autofocus = false,
    this.radius = 24,
    this.onFocus,
  });
  @override
  State<FocusTile> createState() => _FocusTileState();
}

class _FocusTileState extends State<FocusTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final g = glassOn(context);
    return AnimatedScale(
      scale: _f ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 150),
      child: Container(
        decoration: BoxDecoration(
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
              color: _f
                  ? (g ? kGlassBlue2 : kAccent)
                  : (g
                      ? Colors.white.withAlpha(190)
                      : (isNeon ? const Color(0x553D4FFF) : Colors.transparent)),
              width: _f ? 3 : (g ? 1.4 : 3)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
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

Widget logoBox(String? logo, double size) {
  return SizedBox(
    width: size,
    height: size,
    child: logo == null
        ? const Icon(Icons.tv)
        : Image.network(
            logo,
            fit: BoxFit.contain,
            cacheWidth: 96,
            errorBuilder: (_, __, ___) => const Icon(Icons.tv),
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

Future<bool> askPin(BuildContext context, {String title = 'PIN gir'}) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 6,
        decoration: const InputDecoration(counterText: ''),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text == app.pin),
            child: const Text('Tamam')),
      ],
    ),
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
      builder: (ctx, setSt) => AlertDialog(
        title: const Text('Yeni PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: a,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                  labelText: 'PIN (4-6 rakam)', counterText: ''),
            ),
            TextField(
              controller: b,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                  labelText: 'PIN tekrar', counterText: ''),
            ),
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(err!,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (a.text.length < 4) {
                setSt(() => err = 'En az 4 rakam gir');
                return;
              }
              if (a.text != b.text) {
                setSt(() => err = "PIN'ler aynı değil");
                return;
              }
              Navigator.pop(ctx, a.text);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
}

Future<void> chooseOption(BuildContext context, String title, String key,
    Map<String, String> opts, String def,
    {bool reload = false}) async {
  final cur = app.s(key, def);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        for (final e in opts.entries)
          ListTile(
            title: Text(e.value),
            trailing:
                e.key == cur ? Icon(Icons.check, color: kAccent) : null,
            onTap: () => Navigator.pop(ctx, e.key),
          ),
      ],
    ),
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
                subtitle: Text(a.type == 'xtream'
                    ? 'Xtream'
                    : (a.type == 'stalker' ? 'Stalker' : 'M3U')),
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
