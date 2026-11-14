part of 'main.dart';

class Profile {
  final String id;
  String name;
  int avatar;
  Profile({required this.id, required this.name, required this.avatar});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar};
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        avatar: (j['avatar'] ?? 0) as int,
      );
}

class AvatarDef {
  final String emoji;
  final Color a;
  final Color b;
  const AvatarDef(this.emoji, this.a, this.b);
}

const kAvatars = [
  AvatarDef('🐱', Color(0xFFFFB347), Color(0xFFFF5F6D)),
  AvatarDef('🐶', Color(0xFFD4A373), Color(0xFF8D6E63)),
  AvatarDef('🦊', Color(0xFFFF9A44), Color(0xFFE8590C)),
  AvatarDef('🦉', Color(0xFF8E6BD8), Color(0xFF4A3F9F)),
  AvatarDef('🐧', Color(0xFF4FC3F7), Color(0xFF1565C0)),
  AvatarDef('🐼', Color(0xFF66BB6A), Color(0xFF1B5E20)),
  AvatarDef('🤖', Color(0xFF7C83FF), Color(0xFF3A3FBF)),
  AvatarDef('👽', Color(0xFF26D0CE), Color(0xFF1A2980)),
  AvatarDef('🚀', Color(0xFFFF5F6D), Color(0xFF7B2FF7)),
  AvatarDef('🎬', Color(0xFFFFD54F), Color(0xFFF57C00)),
];

Widget avatarView(int i, double size) {
  final d = kAvatars[i % kAvatars.length];
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [d.a, d.b],
      ),
      borderRadius: BorderRadius.circular(size * 0.22),
    ),
    child: Text(d.emoji, style: TextStyle(fontSize: size * 0.5)),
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
        borderRadius: BorderRadius.circular(18),
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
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
                    widget.face ?? avatarView(widget.avatar, widget.size),
                    if (widget.badge != null)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: CircleAvatar(
                          radius: 13,
                          backgroundColor: Colors.black87,
                          child: Icon(widget.badge,
                              size: 15, color: Colors.white),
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
                        fontSize: 15,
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
      listenable: app,
      builder: (context, _) {
        const spinner = Bg(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(child: CircularProgressIndicator()),
          ),
        );
        if (!app.ready) return spinner;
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
                            fontSize: 30, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 32),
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
                                  color: const Color(0xFF2B2B3F),
                                  borderRadius: BorderRadius.circular(21),
                                  border: Border.all(color: kBorder),
                                ),
                                child: const Icon(Icons.add, size: 44),
                              ),
                              onTap: () => _push(const ProfileEditPage()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      if (!empty)
                        OutlinedButton(
                          onPressed: () => setState(() => _manage = !_manage),
                          child: Text(_manage ? 'Bitti' : 'Profilleri yönet'),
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

class ProfileEditPage extends StatefulWidget {
  final Profile? edit;
  const ProfileEditPage({super.key, this.edit});
  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late int _av = widget.edit?.avatar ?? 0;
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
        content: Text('"${widget.edit!.name}" ve favorileri silinsin mi?'),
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

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(
            widget.edit == null ? 'Profil ekle' : 'Profili düzenle'),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(child: avatarView(_av, 120)),
                const SizedBox(height: 20),
                TextField(
                  controller: _name,
                  maxLength: 16,
                  decoration: const InputDecoration(
                    labelText: 'Profil adı',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (int i = 0; i < kAvatars.length; i++)
                      AvatarTile(
                        avatar: i,
                        size: 60,
                        selected: _av == i,
                        onTap: () => setState(() => _av = i),
                      ),
                  ],
                ),
                if (_err != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_err!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _save,
                  child: Text(widget.edit == null ? 'Oluştur' : 'Kaydet'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('İptal'),
                ),
                if (widget.edit != null)
                  TextButton(
                    onPressed: _delete,
                    child: const Text('Profili sil',
                        style: TextStyle(color: Colors.redAccent)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
