part of 'main.dart';

class Profile {
  final String id;
  String name;
  int avatar; // -1 = harf avatarı
  String pin; // sha256(id:şifre); boş = şifresiz
  bool kids; // çocuk modu
  String lastWatched; // profil kartında "Son İzlenen"
  Profile({
    required this.id,
    required this.name,
    required this.avatar,
    this.pin = '',
    this.kids = false,
    this.lastWatched = '',
  });
  bool get locked => pin.isNotEmpty;
  static String hashPin(String id, String pin) =>
      sha256.convert(utf8.encode('$id:$pin')).toString();
  bool checkPin(String v) => pin.isNotEmpty && pin == hashPin(id, v);
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatar': avatar,
        if (pin.isNotEmpty) 'pin': pin,
        if (kids) 'kids': true,
        if (lastWatched.isNotEmpty) 'last': lastWatched,
      };
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        avatar: (j['avatar'] ?? -1) as int,
        pin: (j['pin'] ?? '') as String,
        kids: j['kids'] == true,
        lastWatched: (j['last'] ?? '') as String,
      );
}

class AvatarDef {
  final String emoji;
  final int cat;
  final Color a;
  final Color b;
  const AvatarDef(this.emoji, this.cat, this.a, this.b);
}

const kAvatarCats = [
  'Hayvanlar',
  'Karakterler',
  'Medya & Oyun',
  'Doğa & Elementler',
  'Thumbs',
  'Portreler',
];

// İlk 10 sıra eski sürümle aynı kalmalı.
const kAvatars = [
  AvatarDef('🐱', 0, Color(0xFFFFB347), Color(0xFFFF5F6D)),
  AvatarDef('🐶', 0, Color(0xFFD4A373), Color(0xFF8D6E63)),
  AvatarDef('🦊', 0, Color(0xFFFF9A44), Color(0xFFE8590C)),
  AvatarDef('🦉', 0, Color(0xFF8E6BD8), Color(0xFF4A3F9F)),
  AvatarDef('🐧', 0, Color(0xFF4FC3F7), Color(0xFF1565C0)),
  AvatarDef('🐼', 0, Color(0xFF66BB6A), Color(0xFF1B5E20)),
  AvatarDef('🤖', 1, Color(0xFF7C83FF), Color(0xFF3A3FBF)),
  AvatarDef('👽', 1, Color(0xFF26D0CE), Color(0xFF1A2980)),
  AvatarDef('🚀', 2, Color(0xFFFF5F6D), Color(0xFF7B2FF7)),
  AvatarDef('🎬', 2, Color(0xFFFFD54F), Color(0xFFF57C00)),
  AvatarDef('🐻', 0, Color(0xFFA1887F), Color(0xFF5D4037)),
  AvatarDef('🐨', 0, Color(0xFF90A4AE), Color(0xFF455A64)),
  AvatarDef('🐭', 0, Color(0xFFB39DDB), Color(0xFF5E35B1)),
  AvatarDef('🐬', 0, Color(0xFF4DD0E1), Color(0xFF01579B)),
  AvatarDef('🐙', 0, Color(0xFFF48FB1), Color(0xFFAD1457)),
  AvatarDef('🦋', 0, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🐢', 0, Color(0xFF81C784), Color(0xFF2E7D32)),
  AvatarDef('🦝', 0, Color(0xFF9E9E9E), Color(0xFF424242)),
  AvatarDef('🦔', 0, Color(0xFFBCAAA4), Color(0xFF6D4C41)),
  AvatarDef('👻', 1, Color(0xFF9FA8DA), Color(0xFF3949AB)),
  AvatarDef('🥸', 1, Color(0xFFFFCC80), Color(0xFFEF6C00)),
  AvatarDef('💀', 1, Color(0xFF9E9E9E), Color(0xFF212121)),
  AvatarDef('👾', 1, Color(0xFF7E57C2), Color(0xFF1A237E)),
  AvatarDef('😎', 1, Color(0xFFFFB74D), Color(0xFFE65100)),
  AvatarDef('🤩', 1, Color(0xFFFFD54F), Color(0xFFFF6F00)),
  AvatarDef('😇', 1, Color(0xFFFFE082), Color(0xFFFFA000)),
  AvatarDef('🤫', 1, Color(0xFFFFCA28), Color(0xFFF57F17)),
  AvatarDef('🎃', 1, Color(0xFFFF9800), Color(0xFFBF360C)),
  AvatarDef('👹', 1, Color(0xFFEF5350), Color(0xFF7F0000)),
  AvatarDef('👺', 1, Color(0xFFE57373), Color(0xFFB71C1C)),
  AvatarDef('🥶', 1, Color(0xFF81D4FA), Color(0xFF0277BD)),
  AvatarDef('🤯', 1, Color(0xFFFFB74D), Color(0xFFD84315)),
  AvatarDef('🍿', 2, Color(0xFFFF8A80), Color(0xFFC62828)),
  AvatarDef('🎮', 2, Color(0xFF7C4DFF), Color(0xFF311B92)),
  AvatarDef('⭐', 2, Color(0xFFFFEE58), Color(0xFFF9A825)),
  AvatarDef('🔥', 2, Color(0xFFFF7043), Color(0xFFBF360C)),
  AvatarDef('🎥', 2, Color(0xFF78909C), Color(0xFF263238)),
  AvatarDef('📷', 2, Color(0xFF90A4AE), Color(0xFF37474F)),
  AvatarDef('🎭', 2, Color(0xFFBA68C8), Color(0xFF4A148C)),
  AvatarDef('🎨', 2, Color(0xFFFFB74D), Color(0xFF8D6E63)),
  AvatarDef('💎', 2, Color(0xFF4FC3F7), Color(0xFF01579B)),
  AvatarDef('🧩', 2, Color(0xFF81C784), Color(0xFF1B5E20)),
  AvatarDef('🎳', 2, Color(0xFF9575CD), Color(0xFF311B92)),
  AvatarDef('🎯', 2, Color(0xFFEF5350), Color(0xFF880E4F)),
  AvatarDef('🎧', 2, Color(0xFF64B5F6), Color(0xFF0D47A1)),
  AvatarDef('🌸', 3, Color(0xFFF8BBD0), Color(0xFFC2185B)),
  AvatarDef('🌻', 3, Color(0xFFFFEE58), Color(0xFFF57F17)),
  AvatarDef('🌈', 3, Color(0xFF80DEEA), Color(0xFF7B1FA2)),
  AvatarDef('🌙', 3, Color(0xFF7986CB), Color(0xFF1A237E)),
  AvatarDef('☀️', 3, Color(0xFFFFD54F), Color(0xFFEF6C00)),
  AvatarDef('⚡', 3, Color(0xFFFFEE58), Color(0xFF6A1B9A)),
  AvatarDef('🍀', 3, Color(0xFF81C784), Color(0xFF1B5E20)),
  AvatarDef('🌵', 3, Color(0xFFAED581), Color(0xFF33691E)),
  AvatarDef('🌊', 3, Color(0xFF4FC3F7), Color(0xFF01579B)),
  AvatarDef('❄️', 3, Color(0xFFB3E5FC), Color(0xFF0288D1)),
  AvatarDef('🍄', 3, Color(0xFFEF9A9A), Color(0xFFB71C1C)),
  AvatarDef('🌴', 3, Color(0xFF66BB6A), Color(0xFF004D40)),
  AvatarDef('🪐', 3, Color(0xFFCE93D8), Color(0xFF4A148C)),
  AvatarDef('🌋', 3, Color(0xFFFF8A65), Color(0xFF3E2723)),
  // 59-66: DiceBear Thumbs, 67-74: DiceBear Lorelei (tools/avatars.mjs).
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 4, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
  AvatarDef('🙂', 5, Color(0xFF7986CB), Color(0xFF283593)),
];

List<int> avatarIndexes(int cat) => [
      for (int i = 0; i < kAvatars.length; i++)
        if (kAvatars[i].cat == cat) i
    ];

Widget avatarView(int i, double size,
    {String name = '', double decode = 3, int? cacheW}) {
  final r = BorderRadius.circular(size * 0.22);
  if (i < 0 || i >= kAvatars.length) {
    final t = name.trim();
    final letter =
        t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE50914), Color(0xFFB20710)],
        ),
        borderRadius: r,
      ),
      child: Text(letter,
          style: TextStyle(
              fontSize: size * 0.5,
              fontWeight: FontWeight.bold,
              color: Colors.white)),
    );
  }
  final d = kAvatars[i];
  final full = d.cat >= 4; // DiceBear resimleri kutuyu tam doldurur.
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    padding: EdgeInsets.all(full ? 0 : size * 0.13),
    clipBehavior: full ? Clip.antiAlias : Clip.none,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [d.a, d.b],
      ),
      borderRadius: r,
    ),
    child: Image.asset(
      'assets/avatars/$i.png',
      // Boyutu animasyonla değişen yerlerde cacheW sabit verilir: yoksa her
      // karede resim yeniden çözülür ve avatar bir an kaybolur.
      cacheWidth: cacheW ?? (size * decode).round(),
      gaplessPlayback: true,
      width: full ? size : null,
      height: full ? size : null,
      fit: full ? BoxFit.cover : BoxFit.contain,
      errorBuilder: (_, __, ___) => FittedBox(
        child: Text(d.emoji, style: TextStyle(fontSize: size * 0.5)),
      ),
    ),
  );
}

class AvatarTile extends StatefulWidget {
  final int avatar;
  final Widget? face;
  final String label;
  final double size;
  final VoidCallback onTap;
  final bool autofocus;
  final bool selected;
  final IconData? badge;
  const AvatarTile({
    super.key,
    this.avatar = 0,
    this.face,
    this.label = '',
    this.size = 96,
    required this.onTap,
    this.autofocus = false,
    this.selected = false,
    this.badge,
  });
  @override
  State<AvatarTile> createState() => _AvatarTileState();
}

class _AvatarTileState extends State<AvatarTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final on = _f || widget.selected;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        autofocus: widget.autofocus,
        borderRadius: BorderRadius.circular(22),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _f && widget.label.isNotEmpty
                ? const Color(0x24FFFFFF)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.size * 0.22 + 5),
                  border: Border.all(
                      color: on ? Colors.white : Colors.transparent, width: 3),
                ),
                child: Stack(
                  children: [
                    widget.face ??
                        avatarView(widget.avatar, widget.size,
                            name: widget.label),
                    if (widget.badge != null)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: Colors.black87,
                          child:
                              Icon(widget.badge, size: 15, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.label.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  width: widget.size + 10,
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        color: on ? Colors.white : Colors.white70),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ GIRIS KAPISI

class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key});
  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  bool _auto = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, lic]),
      builder: (context, _) {
        const spinner = Bg(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(child: CircularProgressIndicator()),
          ),
        );
        if (!app.ready || !lic.loaded) return spinner;
        // Deneme bitti ve Premium yok: profil / liste ekranına geçilmez.
        if (!lic.allowed) return const PremiumScreen(locked: true);
        if (app.profileId != null) return const Shell();
        if (!_auto) {
          _auto = true;
          if (app.b('skip_profile') && app.lastProfileId != null) {
            Profile? found;
            for (final p in app.profiles) {
              if (p.id == app.lastProfileId) found = p;
            }
            if (found != null && !found.locked) {
              final f = found;
              scheduleMicrotask(() => app.selectProfile(f));
              return spinner;
            }
          }
        }
        return const ProfilePicker();
      },
    );
  }
}

const Color _kCyan = Color(0xFF63D2FF);

String _upTr(String s) => isEn
    ? s.toUpperCase()
    : s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Şifreli profile girerken şifre sorar; doğruysa true.
Future<bool> askProfilePin(BuildContext context, Profile p) async {
  final ctrl = TextEditingController();
  // Ebeveyn PIN'i de açar: unutulan profil şifresine karşı yedek anahtar.
  bool good(String v) => p.checkPin(v) || (app.pin.isNotEmpty && v == app.pin);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      void submit() => Navigator.pop(ctx, good(ctrl.text));
      return GlassPinDialog(
        title: '${p.name} · ${tr('Profil şifresi')}',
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
  if (ok == false && ctrl.text.isNotEmpty && !good(ctrl.text)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('Yanlış şifre'))));
    }
  }
  return ok == true;
}

class ProfilePicker extends StatefulWidget {
  const ProfilePicker({super.key});
  @override
  State<ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<ProfilePicker> {
  bool _manage = false;
  int _lastCard = 0;
  final Map<int, FocusNode> _nodes = {};
  FocusNode _node(int i) =>
      _nodes.putIfAbsent(i, () => FocusNode(debugLabel: 'pcard_$i'));
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _push(Widget p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));

  Future<void> _open(Profile p) async {
    if (_manage) {
      _push(ProfileEditPage(edit: p)); // şifre/ebeveyn kontrolünü sayfa kendisi sorar
      return;
    }
    if (p.locked && !await askProfilePin(context, p)) return;
    if (!mounted) return;
    app.selectProfile(p);
  }

  Future<void> _parental() async {
    if (app.pin.isNotEmpty && !await askPin(context, title: 'Ebeveyn PIN')) {
      return;
    }
    if (mounted) _push(const ParentalPage());
  }

  void _settings() => _push(const _PickerSettingsPage());

  // Alttaki düğmelerden YUKARI: geometriye bırakmadan son seçili karta dön.
  KeyEventResult _pillKey(FocusNode n, KeyEvent e) {
    if (e is KeyUpEvent || e.logicalKey != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    final fn = _nodes[_lastCard];
    if (fn == null || !fn.canRequestFocus) return KeyEventResult.ignored;
    fn.requestFocus();
    return KeyEventResult.handled;
  }

  Widget _profileFace(Profile p, bool f, double u) {
    final s = (f ? 176 : 162) * u;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: EdgeInsets.all(f ? 4 * u : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(s * 0.22 + 6 * u),
            border: Border.all(
                color: f ? kAccent : Colors.transparent, width: 3),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: s),
            duration: const Duration(milliseconds: 160),
            builder: (_, v, __) => avatarView(p.avatar, v,
                name: p.name, cacheW: (176 * u * 3).round()),
          ),
        ),
        if (_manage)
          Positioned(
            right: 2 * u,
            bottom: 2 * u,
            child: CircleAvatar(
              radius: 15 * u,
              backgroundColor: Colors.black87,
              child: Icon(Icons.edit, size: 17 * u, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _profileContent(Profile p, bool f, double u) {
    final muted = TextStyle(fontSize: 15.5 * u, color: const Color(0xFF9AA6C0));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _profileFace(p, f, u),
        SizedBox(height: 16 * u),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * u),
          child: Text(p.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: (f ? 26 : 24) * u,
                  fontWeight: FontWeight.w700,
                  color: Colors.white)),
        ),
        SizedBox(height: 6 * u),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12 * u),
          child: p.kids
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_outlined,
                        size: 18 * u, color: _kCyan),
                    SizedBox(width: 6 * u),
                    Flexible(
                        child: Text('Çocuk Modu Aktif',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted)),
                  ],
                )
              : (p.lastWatched.isEmpty
                  ? Text('Henüz izlenen yok',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Son İzlenen: ', style: muted),
                        Flexible(
                          child: Text(p.lastWatched,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted.copyWith(color: kAccent)),
                        ),
                      ],
                    )),
        ),
        if (p.locked) ...[
          SizedBox(height: 10 * u),
          Icon(Icons.lock_outline_rounded,
              size: 24 * u, color: const Color(0xFF9AA6C0)),
        ],
      ],
    );
  }

  Widget _addContent(bool f, double u) {
    final s = 162 * u;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _GlassBox(
          radius: s * 0.22,
          width: s,
          height: s,
          strong: true,
          child: Icon(Icons.add_rounded,
              size: 76 * u, color: const Color(0xE6FFFFFF)),
        ),
        SizedBox(height: 18 * u),
        Text('Profil Ekle',
            style: TextStyle(
                fontSize: 24 * u,
                fontWeight: FontWeight.w700,
                color: f ? Colors.white : const Color(0xFF8A94AB))),
      ],
    );
  }

  Widget _topRight(double u) {
    final hh = _now.hour.toString().padLeft(2, '0');
    final mm = _now.minute.toString().padLeft(2, '0');
    const c = Color(0xFFB4BED3);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        fm.Text('$hh:$mm',
            style: TextStyle(fontSize: 24 * u, color: c, letterSpacing: 0.5)),
        SizedBox(width: 22 * u),
        Icon(Icons.wifi_rounded, size: 30 * u, color: c),
        SizedBox(width: 20 * u),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 6 * u, vertical: 2 * u),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5 * u),
                border: Border.all(color: c, width: 1.6),
              ),
              child: fm.Text('IPTV',
                  style: TextStyle(
                      fontSize: 11.5 * u,
                      fontWeight: FontWeight.w800,
                      color: c,
                      height: 1.15)),
            ),
            SizedBox(height: 2.5 * u),
            Container(width: 16 * u, height: 2 * u, color: c),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: app,
            builder: (context, _) => LayoutBuilder(builder: (context, box) {
              final u = math
                  .min(box.maxWidth / 1344, box.maxHeight / 756)
                  .clamp(0.5, 1.7)
                  .toDouble();
              final profiles = app.profiles;
              final empty = profiles.isEmpty;
              final canAdd = profiles.length < 6;
              var focusIdx =
                  profiles.indexWhere((p) => p.id == app.lastProfileId);
              if (focusIdx < 0) focusIdx = 0;
              if (_lastCard > profiles.length) _lastCard = focusIdx;

              final title = empty
                  ? 'Profil oluştur'
                  : (_manage ? 'Profilleri yönet' : 'Kim izliyor?');
              final sub = empty
                  ? 'Başlamak için ilk profilini ekle'
                  : (_manage
                      ? 'Düzenlemek istediğin profili seç'
                      : 'İzlemeye devam etmek için bir profil seçin');

              final cards = <Widget>[
                for (int i = 0; i < profiles.length; i++)
                  _PCard(
                    key: ValueKey('pc_${profiles[i].id}'),
                    u: u,
                    node: _node(i),
                    autofocus: i == focusIdx,
                    onFocusChanged: (v) {
                      if (v) _lastCard = i;
                    },
                    onTap: () => _open(profiles[i]),
                    builder: (f) => _profileContent(profiles[i], f, u),
                  ),
                if (canAdd)
                  _PCard(
                    key: const ValueKey('pc_add'),
                    u: u,
                    dashed: true,
                    node: _node(profiles.length),
                    autofocus: empty,
                    onFocusChanged: (v) {
                      if (v) _lastCard = profiles.length;
                    },
                    onTap: () => _push(const ProfileEditPage()),
                    builder: (f) => _addContent(f, u),
                  ),
              ];

              return Stack(
                children: [
                  Positioned(
                      top: 24 * u, right: 44 * u, child: _topRight(u)),
                  Column(
                    children: [
                      SizedBox(height: 82 * u),
                      fm.Text(_upTr(tr(title)),
                          style: TextStyle(
                              fontSize: 48 * u,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: Colors.white)),
                      SizedBox(height: 10 * u),
                      Text(sub,
                          style: TextStyle(
                              fontSize: 22 * u,
                              color: const Color(0xFF8C98B3))),
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < cards.length; i++) ...[
                                  if (i > 0) SizedBox(width: 14 * u),
                                  cards[i],
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      Focus(
                        canRequestFocus: false,
                        skipTraversal: true,
                        onKeyEvent: _pillKey,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!empty) ...[
                              _PPill(
                                u: u,
                                icon: _manage
                                    ? Icons.check_rounded
                                    : Icons.edit_outlined,
                                label: _manage ? 'Bitti' : 'Profilleri Yönet',
                                onTap: () =>
                                    setState(() => _manage = !_manage),
                              ),
                              SizedBox(width: 18 * u),
                            ],
                            _PPill(
                              u: u,
                              icon: Icons.lock_outline_rounded,
                              label: 'Ebeveyn Kontrolü',
                              onTap: _parental,
                            ),
                            SizedBox(width: 18 * u),
                            _PPill(
                              u: u,
                              icon: Icons.settings_outlined,
                              label: 'Ayarlar',
                              onTap: _settings,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 40 * u),
                    ],
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

// Profil seçilmeden önce açılan ayarlar sayfası (dil, oynatıcı vb. genel ayarlar için).
class _PickerSettingsPage extends StatelessWidget {
  const _PickerSettingsPage();
  @override
  Widget build(BuildContext context) => const Bg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: SettingsView()),
        ),
      );
}

// Kart: odakta büyür, açık mavi parlak çerçeve alır. dashed = "Profil Ekle" kartı.
class _PCard extends StatefulWidget {
  final double u;
  final FocusNode node;
  final bool autofocus;
  final bool dashed;
  final VoidCallback onTap;
  final ValueChanged<bool>? onFocusChanged;
  final Widget Function(bool focused) builder;
  const _PCard({
    super.key,
    required this.u,
    required this.node,
    required this.onTap,
    required this.builder,
    this.autofocus = false,
    this.dashed = false,
    this.onFocusChanged,
  });
  @override
  State<_PCard> createState() => _PCardState();
}

class _PCardState extends State<_PCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final r = 30 * u;
    final w = (_f ? 273 : 258) * u;
    final h = (_f ? 366 : 312) * u;
    final inner = Center(child: widget.builder(_f));
    return SizedBox(
      width: 273 * u,
      height: 366 * u,
      child: Center(
        child: InkWell(
          focusNode: widget.node,
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(r),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          onFocusChange: (v) {
            setState(() => _f = v);
            widget.onFocusChanged?.call(v);
          },
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r),
              color: widget.dashed
                  ? Color(_f ? 0x1AFFFFFF : 0x0AFFFFFF)
                  : null,
              gradient: widget.dashed
                  ? null
                  // Kart dolgusu seçili temayı izler (siyah temada siyah).
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isBlack
                          ? const [Color(0xF2161616), Color(0xF2050505)]
                          : [kSoft.withOpacity(0.85), kSheet.withOpacity(0.85)],
                    ),
              border: widget.dashed
                  ? null
                  : Border.all(
                      color: _f ? kAccent : const Color(0x26FFFFFF),
                      width: _f ? 3 : 1.5),
            ),
            child: widget.dashed
                ? CustomPaint(
                    painter: _DashedRRect(
                        _f ? kAccent : const Color(0x66FFFFFF), r, 2.2),
                    child: inner)
                : inner,
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  final Color color;
  final double radius;
  final double width;
  const _DashedRRect(this.color, this.radius, this.width);
  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
            Offset.zero & size, Radius.circular(radius))
        .deflate(width / 2);
    final path = Path()..addRRect(rr);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final dash = width * 5, gap = width * 4;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRect o) =>
      o.color != color || o.radius != radius || o.width != width;
}

// Alttaki hap şeklindeki düğmeler.
class _PPill extends StatefulWidget {
  final double u;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PPill(
      {required this.u,
      required this.icon,
      required this.label,
      required this.onTap});
  @override
  State<_PPill> createState() => _PPillState();
}

class _PPillState extends State<_PPill> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    return AnimatedScale(
      scale: _f ? 1.05 : 1.0,
      duration: const Duration(milliseconds: 120),
      child: InkWell(
        borderRadius: BorderRadius.circular(40 * u),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: _GlassBox(
          radius: 40 * u,
          ring: _f,
          padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 15 * u),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon,
                  size: 24 * u, color: _f ? Colors.white : Colors.white70),
              SizedBox(width: 12 * u),
              Text(widget.label,
                  style: TextStyle(
                      fontSize: 21 * u,
                      fontWeight: FontWeight.w500,
                      color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- iOS tarzı buzlu cam: sol üstte beyaz ışık, sağ altta yumuşak parıltı, ince degrade kenar ----
const double _kGlassBlur = 0.0; // 0 yaparsan blur kapanır (zayıf cihazlarda daha akıcı)

class _GlassBox extends StatelessWidget {
  final double radius;
  final bool strong; // true: "+" karesi (daha parlak), false: alt düğmeler (daha yumuşak)
  final bool ring; // odakta ince mavi halka
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final Widget child;
  const _GlassBox({
    required this.radius,
    required this.child,
    this.strong = false,
    this.ring = false,
    this.width,
    this.height,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final paint = Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _GlassPainter(radius, strong)),
        ),
      ),
    );
    final Widget content = (width != null && height != null)
        ? SizedBox(
            width: width,
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [paint, Center(child: child)],
            ),
          )
        : Stack(
            children: [
              paint,
              Padding(padding: padding ?? EdgeInsets.zero, child: child),
            ],
          );
    final body = Container(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: strong
              ? const [Color(0x4DFFFFFF), Color(0x1AFFFFFF)]
              : const [Color(0x2EFFFFFF), Color(0x0F9FB4FF)],
        ),
      ),
      foregroundDecoration: ring
          ? BoxDecoration(
              borderRadius: r, border: Border.all(color: _kCyan, width: 2.2))
          : null,
      child: content,
    );
    return ClipRRect(
      borderRadius: r,
      child: _kGlassBlur > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: _kGlassBlur, sigmaY: _kGlassBlur),
              child: body)
          : body,
    );
  }
}

class _GlassPainter extends CustomPainter {
  final double radius;
  final bool strong;
  const _GlassPainter(this.radius, this.strong);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.restore();
    // degrade kenar: köşelerde parlak, ortada silik
    final w = strong ? 1.8 : 1.3;
    final a1 = strong ? 0.75 : 0.42;
    final a2 = strong ? 0.12 : 0.08;
    final a3 = strong ? 0.5 : 0.28;
    canvas.drawRRect(
      rr.deflate(w / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromRGBO(255, 255, 255, a1),
            Color.fromRGBO(255, 255, 255, a2),
            Color.fromRGBO(255, 255, 255, a2),
            Color.fromRGBO(255, 255, 255, a3),
          ],
          stops: const [0.0, 0.38, 0.62, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GlassPainter o) =>
      o.radius != radius || o.strong != strong;
}

// ----------------------------------------------------------------- PROFIL EKLE

class ProfileEditPage extends StatefulWidget {
  final Profile? edit;
  const ProfileEditPage({super.key, this.edit});
  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late int _av = widget.edit?.avatar ?? -1;
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  int _cat = 0; // odaktaki avatar satırı (sağdaki noktalar)
  final _sc = ScrollController();
  late final FocusNode _nameFocus =
      FocusNode(debugLabel: 'profile_name', onKeyEvent: _nameKey);
  String? _err;
  late bool _hasPin = widget.edit?.locked ?? false;
  late bool _kids = widget.edit?.kids ?? false;
  String? _newPin; // ham şifre yalnızca bellekte; kaydederken hash'lenir
  bool _pinChanged = false;

  @override
  void initState() {
    super.initState();
    // Şifreli veya çocuk profilini düzenlemek için önce şifre / ebeveyn PIN'i sor.
    final p = widget.edit;
    if (p != null && (p.locked || p.kids)) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        var ok = true;
        if (p.locked) ok = await askProfilePin(context, p);
        if (ok && p.kids && app.pin.isNotEmpty && mounted) {
          ok = await askPin(context, title: 'Ebeveyn PIN');
        }
        if (!ok && mounted) Navigator.pop(context);
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _sc.dispose();
    super.dispose();
  }

  // Kumandada yön tuşları yazı alanında takılı kalmasın: alandan çıkıp avatarlara,
  // şifre/çocuk modu satırlarına ve düğmelere geçebilsin.
  KeyEventResult _nameKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final sel = _name.selection;
    final atStart = !sel.isValid || (sel.isCollapsed && sel.baseOffset <= 0);
    final atEnd = !sel.isValid ||
        (sel.isCollapsed && sel.baseOffset >= _name.text.length);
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

  Future<void> _pinFlow() async {
    if (_hasPin) {
      final a = await showDialog<String>(
        context: context,
        builder: (ctx) => _GlassDialog(
          title: const Text('Profil şifresi'),
          children: [
            ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Şifreyi değiştir'),
                onTap: () => Navigator.pop(ctx, 'change')),
            ListTile(
                leading: const Icon(Icons.lock_open),
                title: const Text('Şifreyi kaldır'),
                onTap: () => Navigator.pop(ctx, 'remove')),
          ],
        ),
      );
      if (a == 'remove') {
        setState(() {
          _newPin = '';
          _pinChanged = true;
          _hasPin = false;
        });
      }
      if (a != 'change') return;
    }
    if (!mounted) return;
    final p = await newPinDialog(context);
    if (p == null || !mounted) return;
    setState(() {
      _newPin = p;
      _pinChanged = true;
      _hasPin = true;
    });
  }

  Future<void> _toggleKids() async {
    if (!_kids) {
      if (app.pin.isEmpty) {
        // Çocuk modundan çıkış / Ayarlar için ebeveyn PIN'i gerekir: yoksa şimdi belirle.
        final p = await newPinDialog(context);
        if (p == null) return;
        await app.setS('pin', p);
      }
      if (mounted) setState(() => _kids = true);
    } else {
      if (app.pin.isNotEmpty && !await askPin(context, title: 'Ebeveyn PIN')) {
        return;
      }
      if (mounted) setState(() => _kids = false);
    }
  }

  Future<void> _save() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _err = 'Bir isim yaz');
      return;
    }
    if (widget.edit == null) {
      final p = await app.addProfile(n, _av, pin: _newPin ?? '', kids: _kids);
      if (!mounted) return;
      Navigator.pop(context);
      if (app.profiles.length == 1) app.selectProfile(p);
    } else {
      await app.updateProfile(widget.edit!, n, _av,
          pin: _pinChanged ? (_newPin ?? '') : null, kids: _kids);
      if (!mounted) return;
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _SetDialog(
        title: const Text('Profili sil'),
        content: Text(
            '"${widget.edit!.name}", favorileri ve listeleri silinsin mi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true) return;
    await app.deleteProfile(widget.edit!);
    if (!mounted) return;
    Navigator.pop(context);
  }

  // ---- sol panel parçaları

  Widget _placeholderAvatar(double s, double u) => SizedBox(
        width: s,
        height: s,
        child: CustomPaint(painter: _PlaceholderPainter()),
      );

  Widget _preview(double u) {
    final s = 118 * u;
    return _GlassBox(
      radius: 26 * u,
      width: 187 * u,
      height: 188 * u,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _name,
            builder: (_, v, __) => (_av == -1 && v.text.trim().isEmpty)
                ? _placeholderAvatar(s, u)
                : avatarView(_av, s, name: v.text),
          ),
          SizedBox(height: 10 * u),
          Text('Avatar Seç',
              style: TextStyle(fontSize: 16 * u, color: const Color(0xFFC9D1E3))),
        ],
      ),
    );
  }

  Widget _nameField(double u) {
    OutlineInputBorder b(Color c, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14 * u),
          borderSide: BorderSide(color: c, width: w),
        );
    return SizedBox(
      height: 50 * u,
      child: fm.TextField(
        controller: _name,
        focusNode: _nameFocus,
        maxLength: 16,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) {
          // Klavyede Tamam'a basınca avatar seçimine geç.
          if (!_nameFocus.focusInDirection(TraversalDirection.right)) {
            _nameFocus.nextFocus();
          }
        },
        style: TextStyle(fontSize: 20 * u, color: Colors.white),
        onChanged: (_) {
          if (_err != null) setState(() => _err = null);
        },
        decoration: InputDecoration(
          hintText: tr('Profil adı'),
          hintStyle: TextStyle(fontSize: 20 * u, color: const Color(0x80FFFFFF)),
          counterText: '',
          filled: true,
          fillColor: const Color(0x1AFFFFFF),
          contentPadding:
              EdgeInsets.symmetric(horizontal: 18 * u, vertical: 14 * u),
          border: b(const Color(0x33FFFFFF), 1.2),
          enabledBorder: b(const Color(0x33FFFFFF), 1.2),
          focusedBorder: b(_kCyan, 2.4),
        ),
      ),
    );
  }

  Widget _panel(double u, double h) {
    return RepaintBoundary(
        child: _GlassBox(
      radius: 34 * u,
      width: 360 * u,
      height: h,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(34 * u, 22 * u, 34 * u, 22 * u),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_add_alt_1_outlined,
                    size: 30 * u, color: const Color(0xFFD5DBEA)),
                SizedBox(width: 10 * u),
                Flexible(
                  child: Text(widget.edit == null ? 'Profil Ekle' : 'Profili Düzenle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 32 * u,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ),
              ],
            ),
            SizedBox(height: 14 * u),
            Center(child: _preview(u)),
            SizedBox(height: 14 * u),
            _nameField(u),
            if (_err != null)
              Padding(
                padding: EdgeInsets.only(top: 6 * u),
                child: Text(_err!,
                    style: TextStyle(
                        fontSize: 15 * u, color: Colors.redAccent)),
              ),
            SizedBox(height: 8 * u),
            _PEOption(
              u: u,
              icon: _hasPin ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
              title: 'Profil şifresi',
              sub: _hasPin ? 'Girişte şifre sorulur' : 'Şifre yok',
              trailing: Icon(
                  _hasPin ? Icons.check_circle : Icons.chevron_right_rounded,
                  size: 28 * u,
                  color: _hasPin ? _kCyan : Colors.white54),
              onTap: _pinFlow,
            ),
            SizedBox(height: 8 * u),
            _PEOption(
              u: u,
              icon: Icons.verified_user_outlined,
              title: 'Çocuk modu',
              sub: 'Yetişkin içerik gizlenir, Ayarlar PIN ister',
              trailing: _PESwitch(on: _kids, u: u),
              onTap: _toggleKids,
            ),
            SizedBox(height: 12 * u),
            _PEBtn(
              u: u,
              primary: true,
              label: widget.edit == null ? 'Oluştur' : 'Kaydet',
              onTap: _save,
            ),
            SizedBox(height: 8 * u),
            _PEBtn(
              u: u,
              label: 'İptal',
              onTap: () => Navigator.pop(context),
            ),
            if (widget.edit != null) ...[
              SizedBox(height: 6 * u),
              TextButton(
                onPressed: _delete,
                child: Text('Profili sil',
                    style: TextStyle(
                        fontSize: 17 * u, color: Colors.redAccent)),
              ),
            ],
          ],
        ),
      ),
    ));
  }

  // ---- sağ taraf: avatar ızgarası

  Widget _aaFace(double s) => Container(
        width: s,
        height: s,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF272D40),
          borderRadius: BorderRadius.circular(s * 0.22),
          border: Border.all(color: const Color(0x22FFFFFF), width: 1.2),
        ),
        child: fm.Text('Aa',
            style: TextStyle(
                fontSize: s * 0.38,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFB4BCD0))),
      );

  Widget _category(int c, double u) {
    final s = 88 * u;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 2 * u),
          child: Text(kAvatarCats[c],
              style: TextStyle(
                  fontSize: 23 * u,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFEAEFFA))),
        ),
        SizedBox(height: 14 * u),
        // 8 sütun, fazlası alt satıra iner: hepsi aşağı doğru görünür.
        Wrap(
          spacing: 18 * u,
          runSpacing: 18 * u,
          children: [
            if (c == 0)
              _AvTile(
                size: s,
                u: u,
                selected: _av == -1,
                autofocus: true,
                onFocus: (ctx) => _focusCat(c, ctx, u),
                face: _aaFace(s),
                onTap: () => setState(() => _av = -1),
              ),
            for (final i in avatarIndexes(c))
              _AvTile(
                size: s,
                u: u,
                selected: _av == i,
                onFocus: (ctx) => _focusCat(c, ctx, u),
                face: avatarView(i, s, decode: 2),
                onTap: () => setState(() => _av = i),
              ),
          ],
        ),
        SizedBox(height: 34 * u),
      ],
    );
  }

  void _focusCat(int c, BuildContext ctx, double u) {
    if (_cat != c) setState(() => _cat = c);
    _reveal(ctx, u);
  }

  // Odaktaki avatarı, üstte kategori başlığı ve halka payıyla görünür tutar.
  // (Varsayılan kaydırma avatarı tam kenara yapıştırıp üstünü kesiyordu.)
  void _reveal(BuildContext ctx, double u) {
    if (!_sc.hasClients) return;
    final ro = ctx.findRenderObject();
    if (ro == null || !ro.attached) return;
    final vp = RenderAbstractViewport.maybeOf(ro);
    if (vp == null) return;
    final pos = _sc.position;
    final top = vp.getOffsetToReveal(ro, 0.0).offset;
    final bottom = vp.getOffsetToReveal(ro, 1.0).offset;
    final mt = 64 * u, mb = 30 * u;
    double? target;
    if (pos.pixels > top - mt) {
      target = top - mt;
    } else if (pos.pixels < bottom + mb) {
      target = bottom + mb;
    }
    if (target == null) return;
    final t =
        target.clamp(pos.minScrollExtent, pos.maxScrollExtent).toDouble();
    if ((t - pos.pixels).abs() < 1) return;
    _sc.jumpTo(t);
  }

  Widget _dots(double u) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < kAvatarCats.length; i++)
          Container(
            margin: EdgeInsets.symmetric(vertical: 7 * u),
            width: (i == _cat ? 13 : 9) * u,
            height: (i == _cat ? 13 : 9) * u,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == _cat
                  ? const Color(0xFFE6ECF8)
                  : const Color(0x55FFFFFF),
            ),
          ),
      ],
    );
  }

  Widget _right(double u) {
    const cols = 8;
    final maxW = cols * 88 * u + (cols - 1) * 18 * u + 4 * u;
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 72 * u,
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: 2 * u),
                      child: Text('Avatar Seç',
                          style: TextStyle(
                              fontSize: 36 * u,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ),
                  ),
                  RotatedBox(
                    quarterTurns: 1,
                    child: Icon(Icons.battery_5_bar_rounded,
                        size: 30 * u, color: const Color(0xFF9AA6C0)),
                  ),
                  SizedBox(width: 22 * u),
                  Icon(Icons.account_circle_outlined,
                      size: 36 * u, color: const Color(0xFFC9D1E3)),
                  SizedBox(width: 62 * u),
                ],
              ),
            ),
            Expanded(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: SingleChildScrollView(
                controller: _sc,
                padding: EdgeInsets.fromLTRB(12 * u, 18 * u, 0, 60 * u),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int c = 0; c < kAvatarCats.length; c++)
                        _category(c, u),
                    ],
                  ),
                ),
              )),
            ),
          ],
        ),
        // Sağ kenarda yukarıdan aşağı noktalar (odaktaki kategori büyük).
        Positioned(
          right: 22 * u,
          top: 0,
          bottom: 0,
          width: 26 * u,
          child: IgnorePointer(child: Center(child: _dots(u))),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ms = MediaQuery.of(context);
    // Ölçek, güvenli alana göre (klavye açılınca küçülmesin diye viewInsets hariç).
    final aw = ms.size.width - ms.padding.horizontal;
    final ah = ms.size.height - ms.padding.vertical;
    final u = math.min(aw / 1344, ah / 756).clamp(0.5, 1.7).toDouble();
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final panelH = math.max(box.maxHeight - 72 * u, 160.0);
            return Padding(
              padding: EdgeInsets.fromLTRB(38 * u, 36 * u, 0, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _panel(u, panelH),
                  SizedBox(width: 44 * u),
                  Expanded(
                    child: FocusTraversalGroup(
                      // Varsayılan "kenara yapıştır" kaydırması kapalı; _reveal kendi payıyla kaydırır.
                      policy: ReadingOrderTraversalPolicy(
                        requestFocusCallback: (node,
                            {alignmentPolicy, alignment, duration, curve}) {
                          node.requestFocus();
                        },
                      ),
                      child: _right(u),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

// "?" işaretli turuncu çizgi avatar yer tutucusu (avatar seçilmemişken).
class _PlaceholderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(
        rect.deflate(w * 0.03), Radius.circular(w * 0.2));
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFA48A), Color(0xFFFF6A52)],
    ).createShader(rect);
    canvas.drawRRect(rr, Paint()..color = const Color(0x14FF7A59));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.032
      ..strokeCap = StrokeCap.round
      ..shader = shader;
    canvas.drawRRect(rr, line);
    // baş (içinde büyük, net bir "?" olacak kadar geniş)
    final hc = Offset(w / 2, h * 0.375);
    canvas.drawCircle(hc, w * 0.215, line);
    // omuzlar
    canvas.drawArc(
        Rect.fromLTRB(w * 0.16, h * 0.60, w * 0.84, h * 1.0), math.pi, math.pi,
        false, line);
    // soru işareti
    final tp = TextPainter(
      text: TextSpan(
          text: '?',
          style: TextStyle(
              fontSize: w * 0.30,
              height: 1.0,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFFF9A7A))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, hc - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// Avatar karesi: odakta büyür ve açık mavi parlak halka alır; seçili olan halkalı kalır.
class _AvTile extends StatefulWidget {
  final double size;
  final double u;
  final bool selected;
  final bool autofocus;
  final Widget face;
  final VoidCallback onTap;
  final ValueChanged<BuildContext>? onFocus;
  const _AvTile({
    required this.size,
    required this.u,
    required this.face,
    required this.onTap,
    this.selected = false,
    this.autofocus = false,
    this.onFocus,
  });
  @override
  State<_AvTile> createState() => _AvTileState();
}

class _AvTileState extends State<_AvTile> {
  bool _f = false;
  final FocusNode _node = FocusNode(debugLabel: 'avatar_tile');

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final u = widget.u;
    final ring = _f || widget.selected;
    // Her kare ayrı çizim katmanında: odak değişince diğer avatarlar yeniden çizilmez.
    return RepaintBoundary(
      child: Transform.scale(
      scale: _f ? 1.07 : 1.0,
      child: InkWell(
        focusNode: _node,
        autofocus: widget.autofocus,
        borderRadius: BorderRadius.circular(s * 0.22 + 6 * u),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onFocusChange: (v) {
          setState(() => _f = v);
          if (v) widget.onFocus?.call(context);
        },
        onTap: () {
          _node.requestFocus(); // yazı alanından odağı al, klavye kapansın
          widget.onTap();
        },
        child: SizedBox(
          width: s,
          height: s,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.face,
              Positioned(
                left: -6 * u,
                top: -6 * u,
                right: -6 * u,
                bottom: -6 * u,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(s * 0.22 + 6 * u),
                      border: Border.all(
                          color: ring ? _kCyan : Colors.transparent,
                          width: (_f ? 3.2 : 2.4)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// Sol paneldeki hap düğmeler: Oluştur (kırmızı-pembe parlak) ve İptal (koyu cam).
class _PEBtn extends StatefulWidget {
  final double u;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  const _PEBtn(
      {required this.u,
      required this.label,
      required this.onTap,
      this.primary = false});
  @override
  State<_PEBtn> createState() => _PEBtnState();
}

class _PEBtnState extends State<_PEBtn> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final r = BorderRadius.circular(40 * u);
    return AnimatedScale(
      scale: _f ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 120),
      child: InkWell(
        borderRadius: r,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: Container(
          height: 50 * u,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: widget.primary
                ? const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xFFFF6A5C), Color(0xFFFF3D6E)],
                  )
                : null,
            color: widget.primary ? null : const Color(0xCC2A2F3F),
            border: Border.all(
              color: _f
                  ? (widget.primary ? Colors.white : _kCyan)
                  : (widget.primary
                      ? Colors.transparent
                      : const Color(0x2EFFFFFF)),
              width: _f ? 3 : 1.4,
            ),
          ),
          child: Text(widget.label,
              style: TextStyle(
                  fontSize: 21 * u,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      ),
    );
  }
}

// Profil şifresi / Çocuk modu satırı (koyu lacivert kart, odakta açık mavi çerçeve).
class _PEOption extends StatefulWidget {
  final double u;
  final IconData icon;
  final String title;
  final String sub;
  final Widget trailing;
  final VoidCallback onTap;
  const _PEOption({
    required this.u,
    required this.icon,
    required this.title,
    required this.sub,
    required this.trailing,
    required this.onTap,
  });
  @override
  State<_PEOption> createState() => _PEOptionState();
}

class _PEOptionState extends State<_PEOption> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final r = BorderRadius.circular(18 * u);
    return InkWell(
      borderRadius: r,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      onFocusChange: (v) => setState(() => _f = v),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: EdgeInsets.symmetric(horizontal: 14 * u, vertical: 9 * u),
        decoration: BoxDecoration(
          borderRadius: r,
          color: _f ? const Color(0xE6182062) : const Color(0xCC11154B),
          border: Border.all(
              color: _f ? _kCyan : const Color(0xFF2B34A6),
              width: _f ? 2.6 : 1.4),
        ),
        child: Row(
          children: [
            Icon(widget.icon, size: 26 * u, color: Colors.white),
            SizedBox(width: 12 * u),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18 * u, color: Colors.white)),
                  SizedBox(height: 2 * u),
                  Text(widget.sub,
                      style: TextStyle(
                          fontSize: 12.5 * u,
                          height: 1.25,
                          color: const Color(0xFFA9B2CC))),
                ],
              ),
            ),
            SizedBox(width: 8 * u),
            widget.trailing,
          ],
        ),
      ),
    );
  }
}

// Çocuk modu anahtarı: kapalıyken koyu hap + beyaz çerçeve, açıkken mavi.
class _PESwitch extends StatelessWidget {
  final bool on;
  final double u;
  const _PESwitch({required this.on, required this.u});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 56 * u,
      height: 32 * u,
      padding: EdgeInsets.all(3 * u),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20 * u),
        color: on ? const Color(0xFF3B82F6) : const Color(0xFF15161D),
        border: Border.all(color: Colors.white, width: (2 * u).clamp(1.2, 3.0).toDouble()),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 140),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 22 * u,
          height: 22 * u,
          decoration:
              const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        ),
      ),
    );
  }
}
