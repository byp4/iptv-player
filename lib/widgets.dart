part of 'main.dart';

class Bg extends StatelessWidget {
  final Widget child;
  const Bg({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kBg1, kBg2],
        ),
      ),
      child: child,
    );
  }
}

class FocusCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool autofocus;
  final double radius;
  final EdgeInsets padding;
  const FocusCard({
    super.key,
    required this.child,
    required this.onTap,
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
        color: _f ? const Color(0xFF2B2656) : kCard,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: _f ? kAccent : kBorder, width: _f ? 3 : 1),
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

class FocusTile extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final Gradient gradient;
  final bool autofocus;
  final double radius;
  const FocusTile({
    super.key,
    required this.child,
    required this.onTap,
    required this.gradient,
    this.autofocus = false,
    this.radius = 24,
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
              color: _f ? Colors.white : Colors.transparent, width: 3),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            borderRadius: BorderRadius.circular(widget.radius),
            onFocusChange: (v) => setState(() => _f = v),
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
                e.key == cur ? const Icon(Icons.check, color: kAccent) : null,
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

Future<void> openChannel(BuildContext context, List<Channel> list, int i) async {
  final c = list[i];
  final g = groupOf(c);
  if (app.pin.isNotEmpty && app.locked.contains(g) && !app.unlocked.contains(g)) {
    final ok = await askPin(context);
    if (!ok) return;
    app.unlocked.add(g);
  }
  if (!context.mounted) return;
  final ext = app.s('ext_player', 'internal');
  if (ext != 'internal') {
    app.addRecent(c.url);
    await launchExternal(c.url, ext);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PlayerPage(channels: list, index: i)),
  );
}

Widget channelTile(BuildContext context, List<Channel> list, int i) {
  final c = list[i];
  final fav = app.isFav(c.url);
  final lock = app.pin.isNotEmpty && app.locked.contains(groupOf(c));
  return ListTile(
    focusColor: kFocus,
    leading: logoBox(c.logo, 44),
    title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: c.group.isEmpty
        ? null
        : Text(c.group, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lock) const Icon(Icons.lock, size: 16, color: Colors.white54),
        IconButton(
          icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? Colors.redAccent : null),
          onPressed: () => app.toggleFav(c.url),
        ),
      ],
    ),
    onTap: () => openChannel(context, list, i),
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
                subtitle: Text(a.type == 'xtream' ? 'Xtream' : 'M3U'),
                onTap: () {
                  Navigator.pop(ctx);
                  app.switchTo(a);
                },
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Hesap ekle'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AccountEditPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('Hesapları yönet'),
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
