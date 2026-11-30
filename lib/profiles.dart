part of 'main.dart';

class Profile {
  final String id;
  String name;
  int avatar; // -1 = harf avatarı
  Profile({required this.id, required this.name, required this.avatar});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar};
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        avatar: (j['avatar'] ?? -1) as int,
      );
}

class AvatarDef {
  final String emoji;
  final int cat;
  final Color a;
  final Color b;
  const AvatarDef(this.emoji, this.cat, this.a, this.b);
}

const kAvatarCats = ['Hayvanlar', 'Karakterler', 'Medya', 'Doğa'];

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
];

List<int> avatarIndexes(int cat) => [
      for (int i = 0; i < kAvatars.length; i++)
        if (kAvatars[i].cat == cat) i
    ];

Widget avatarView(int i, double size, {String name = ''}) {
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
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    padding: EdgeInsets.all(size * 0.13),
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
      cacheWidth: (size * 3).round(),
      fit: BoxFit.contain,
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
            if (found != null) {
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

class ProfilePicker extends StatefulWidget {
  const ProfilePicker({super.key});
  @override
  State<ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<ProfilePicker> {
  bool _manage = false;

  void _push(Widget p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: app,
            builder: (context, _) {
              final empty = app.profiles.isEmpty;
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        empty
                            ? 'Profil oluştur'
                            : (_manage ? 'Profilleri yönet' : 'Kim izliyor?'),
                        style: const TextStyle(
                            fontSize: 34, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 36),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (int i = 0; i < app.profiles.length; i++)
                            AvatarTile(
                              avatar: app.profiles[i].avatar,
                              label: app.profiles[i].name,
                              autofocus: i == 0,
                              badge: _manage ? Icons.edit : null,
                              onTap: () {
                                final p = app.profiles[i];
                                if (_manage) {
                                  _push(ProfileEditPage(edit: p));
                                } else {
                                  app.selectProfile(p);
                                }
                              },
                            ),
                          if (app.profiles.length < 6)
                            AvatarTile(
                              label: 'Profil ekle',
                              autofocus: empty,
                              face: Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E26),
                                  borderRadius: BorderRadius.circular(21),
                                  border: Border.all(color: kBorder),
                                ),
                                child: const Icon(Icons.add, size: 44),
                              ),
                              onTap: () => _push(const ProfileEditPage()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 40),
                      if (!empty)
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF8E7BFF),
                            side: const BorderSide(color: Colors.white, width: 1.5),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 26, vertical: 16),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => setState(() => _manage = !_manage),
                          child: Text(_manage ? 'Bitti' : 'Profilleri yönet',
                              style: const TextStyle(fontSize: 19)),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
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
  String? _err;

  Future<void> _save() async {
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _err = 'Bir isim yaz');
      return;
    }
    if (widget.edit == null) {
      final p = await app.addProfile(n, _av);
      if (!mounted) return;
      Navigator.pop(context);
      if (app.profiles.length == 1) app.selectProfile(p);
    } else {
      await app.updateProfile(widget.edit!, n, _av);
      if (!mounted) return;
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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

  Widget _head(double previewSize) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.edit == null ? 'Profil Ekle' : 'Profili Düzenle',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
        const SizedBox(height: 22),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _name,
          builder: (_, v, __) => avatarView(_av, previewSize, name: v.text),
        ),
        const SizedBox(height: 22),
        TextField(
          controller: _name,
          maxLength: 16,
          decoration: const InputDecoration(
            hintText: 'Profil adı',
            counterText: '',
            filled: true,
            fillColor: Color(0xFF1E1E24),
            contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (_err != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child:
                Text(_err!, style: const TextStyle(color: Colors.redAccent)),
          ),
      ],
    );
  }

  Widget _buttons() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE50914),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(54),
          ).copyWith(
            // Kumandayla üstüne gelince beyaz çerçeve.
            side: WidgetStateProperty.resolveWith((st) =>
                st.contains(WidgetState.focused)
                    ? const BorderSide(color: Colors.white, width: 3)
                    : null),
          ),
          onPressed: _save,
          child: Text(widget.edit == null ? 'Oluştur' : 'Kaydet',
              style: const TextStyle(fontSize: 18)),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54)),
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal', style: TextStyle(fontSize: 18)),
        ),
        if (widget.edit != null)
          TextButton(
            onPressed: _delete,
            child: const Text('Profili sil',
                style: TextStyle(color: Colors.redAccent)),
          ),
      ],
    );
  }

  Widget _rows() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int c = 0; c < kAvatarCats.length; c++) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
            child: Text(kAvatarCats[c],
                style: const TextStyle(
                    fontSize: 17,
                    color: Colors.white54,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1)),
          ),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (c == 0)
                  AvatarTile(
                    size: 64,
                    selected: _av == -1,
                    face: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E24),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('Aa',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white70)),
                    ),
                    onTap: () => setState(() => _av = -1),
                  ),
                for (final i in avatarIndexes(c))
                  AvatarTile(
                    avatar: i,
                    size: 64,
                    selected: _av == i,
                    onTap: () => setState(() => _av = i),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth >= 700) {
                return Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _head(140),
                                const SizedBox(height: 18),
                                _buttons(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
                        child: _rows(),
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _head(120),
                    ),
                  ),
                  _rows(),
                  const SizedBox(height: 16),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _buttons(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
