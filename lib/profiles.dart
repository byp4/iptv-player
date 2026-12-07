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

// ------------------------------------------------------------ CAM (LIGHT GLASS)
// Bulanıklık (BackdropFilter) KULLANILMAZ: eski TV kutularında GPU'yu yorar. Cam görünümü
// yarı saydam degrade + ince çizgi + yumuşak parıltıyla verilir.
const Color _kGlow = Color(0xFF38E8FF); // seçili / odaktaki öğenin neon rengi
const Color _kCoral = Color(0xFFFF5A4F);
const Color _kViolet = Color(0xFF8B6CFF);

BoxDecoration _glass({double radius = 22, int fill = 26, int line = 40}) =>
    BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withAlpha(fill + 14),
          Colors.white.withAlpha(fill - 12)
        ],
      ),
      border: Border.all(color: Colors.white.withAlpha(line)),
    );

/// Avatarın arka plansız hâli (yalnızca simge / harf).
Widget avatarGlyph(int i, double size, {String name = ''}) {
  if (i < 0 || i >= kAvatars.length) {
    final t = name.trim();
    final letter =
        t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Text(letter,
            style: TextStyle(
                fontSize: size * 0.8,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
      ),
    );
  }
  return Image.asset(
    'assets/avatars/$i.png',
    width: size,
    height: size,
    cacheWidth: (size * 3).round(),
    fit: BoxFit.contain,
    errorBuilder: (_, __, ___) => SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        child: Text(kAvatars[i].emoji, style: TextStyle(fontSize: size * 0.8)),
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
  final bool dimIdle; // odakta olmayan avatarı hafif kısar (profil seçim ekranı)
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
    this.dimIdle = false,
  });
  @override
  State<AvatarTile> createState() => _AvatarTileState();
}

class _AvatarTileState extends State<AvatarTile> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final on = _f || widget.selected;
    final hasLabel = widget.label.isNotEmpty;
    final r = widget.size * 0.22;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        autofocus: widget.autofocus,
        borderRadius: BorderRadius.circular(26),
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.all(hasLabel ? 8 : 4),
          decoration: hasLabel && _f
              ? _glass(radius: 26, fill: 40, line: 70)
              : BoxDecoration(borderRadius: BorderRadius.circular(26)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(r + 5),
                  border: Border.all(
                      color: on ? _kGlow : Colors.transparent, width: 2.5),
                  boxShadow: on
                      ? [
                          BoxShadow(
                              color: _kGlow.withAlpha(110),
                              blurRadius: 20,
                              spreadRadius: 1)
                        ]
                      : const [],
                ),
                child: Stack(
                  children: [
                    widget.face ??
                        avatarView(widget.avatar, widget.size,
                            name: widget.label),
                    if (widget.dimIdle && !on)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(95),
                              borderRadius: BorderRadius.circular(r),
                            ),
                          ),
                        ),
                      ),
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
              if (hasLabel) ...[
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
                        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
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

/// Parıltılı kapsül düğme ("Profilleri yönet").
class _GlowPill extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _GlowPill({required this.label, required this.onTap});
  @override
  State<_GlowPill> createState() => _GlowPillState();
}

class _GlowPillState extends State<_GlowPill> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const StadiumBorder(),
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            color: Colors.white.withAlpha(glassOn(context)
                ? (_f ? 230 : 140)
                : (_f ? 40 : 14)),
            border: Border.all(
                color: _f
                    ? (glassOn(context) ? kGlassBlue2 : Colors.white)
                    : (glassOn(context)
                        ? Colors.white.withAlpha(220)
                        : const Color(0xFF9B7BFF)),
                width: 2),
            boxShadow: [
              BoxShadow(
                  color: _kViolet.withAlpha(_f ? 170 : 90),
                  blurRadius: _f ? 26 : 16)
            ],
          ),
          child: Text(widget.label,
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: Colors.white)),
        ),
      ),
    );
  }
}

/// Mercan renkli ana düğme ("Kaydet" / "Oluştur").
class _CoralButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _CoralButton({required this.label, required this.onTap});
  @override
  State<_CoralButton> createState() => _CoralButtonState();
}

class _CoralButtonState extends State<_CoralButton> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const StadiumBorder(),
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onFocusChange: (v) => setState(() => _f = v),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: const LinearGradient(
                colors: [Color(0xFFFF6B5A), Color(0xFFFF4A55)]),
            border: Border.all(
                color: _f ? Colors.white : Colors.transparent, width: 3),
            boxShadow: [
              BoxShadow(
                  color: _kCoral.withAlpha(_f ? 190 : 120),
                  blurRadius: _f ? 30 : 22,
                  offset: const Offset(0, 6))
            ],
          ),
          child: OnAccent(
            child: Text(widget.label,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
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
          glass: true,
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
      glass: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: app,
            builder: (context, _) {
              final empty = app.profiles.isEmpty;
              // İçerik hangi ekran boyutunda olursa olsun SIĞAR: gerekirse bütün blok
              // (yazı, avatarlar, düğme) orantılı küçülür; kaydırmaya gerek kalmaz.
              return LayoutBuilder(
                builder: (context, box) => Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: math.max(320.0, box.maxWidth - 40)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Hoş geldiniz',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.6,
                          color: Colors.white.withAlpha(190),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        empty
                            ? 'Profil oluştur'
                            : (_manage ? 'Profilleri yönet' : 'Kim izliyor?'),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          shadows: glassOn(context)
                              ? null
                              : [
                                  Shadow(
                                      color: _kGlow.withAlpha(90),
                                      blurRadius: 18),
                                ],
                        ),
                      ),
                      const SizedBox(height: 28),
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
                              dimIdle: true,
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
                                decoration:
                                    _glass(radius: 21, fill: 22, line: 46),
                                child: Icon(Icons.add,
                                    size: 44,
                                    color: glassOn(context)
                                        ? kGlassInk
                                        : Colors.white),
                              ),
                              onTap: () => _push(const ProfileEditPage()),
                            ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      if (!empty)
                        _GlowPill(
                          label: _manage ? 'Bitti' : 'Profilleri yönet',
                          onTap: () => setState(() => _manage = !_manage),
                        ),
                    ],
                        ),
                      ),
                    ),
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
  final ScrollController _sc = ScrollController();
  String? _err;

  @override
  void dispose() {
    _sc.dispose();
    _name.dispose();
    super.dispose();
  }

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

  // Büyük önizleme: mor-pembe cam kare + parlayan mercan halka.
  Widget _preview(double s, String name) {
    final ring = s * 0.80;
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s * 0.22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9B2FD6), Color(0xFFD13A6E)],
        ),
        border: Border.all(color: Colors.white.withAlpha(50)),
        boxShadow: [
          BoxShadow(color: _kCoral.withAlpha(90), blurRadius: 26),
        ],
      ),
      child: Container(
        width: ring,
        height: ring,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _kCoral, width: 3),
          boxShadow: [
            BoxShadow(color: _kCoral.withAlpha(150), blurRadius: 14),
          ],
        ),
        child: avatarGlyph(_av, s * 0.46, name: name),
      ),
    );
  }

  Widget _head(double previewSize) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.edit == null ? 'Profil Ekle' : 'Profili Düzenle',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
        const SizedBox(height: 18),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _name,
          builder: (_, v, __) => _preview(previewSize, v.text),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _name,
          maxLength: 16,
          style: const TextStyle(fontSize: 17),
          decoration: InputDecoration(
            hintText: 'Profil adı',
            counterText: '',
            filled: true,
            fillColor: Colors.white.withAlpha(glassOn(context) ? 150 : 22),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                  color: Colors.white.withAlpha(glassOn(context) ? 220 : 55)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                  color: Colors.white.withAlpha(glassOn(context) ? 220 : 55)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                  color: glassOn(context) ? kGlassBlue2 : _kGlow, width: 1.6),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CoralButton(
          label: widget.edit == null ? 'Oluştur' : 'Kaydet',
          onTap: _save,
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal',
                  style: TextStyle(fontSize: 16, color: Colors.white70)),
            ),
            if (widget.edit != null)
              TextButton(
                onPressed: _delete,
                child: const Text('Profili sil',
                    style: TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _glowLine() => Container(
        height: 2,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Colors.transparent, _kCoral, Colors.transparent]),
          boxShadow: [BoxShadow(color: _kCoral.withAlpha(150), blurRadius: 10)],
        ),
      );

  // Avatarlar: kategori başlıkları altında, panel genişliğine göre AŞAĞI doğru satırlanır
  // (Wrap). Yatay kaydırma yok; panel içinde dikey kaydırma çubuğu var. Kumanda ok
  // tuşlarıyla gezilir, odaklanan avatar kendiliğinden görünür alana kayar.
  Widget _panel({required bool scroll}) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int c = 0; c < kAvatarCats.length; c++) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(6, c == 0 ? 2 : 14, 6, 8),
            child: Text(kAvatarCats[c],
                style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFFB9B5DD),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6)),
          ),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              if (c == 0)
                AvatarTile(
                  size: 64,
                  selected: _av == -1,
                  autofocus: _av == -1,
                  face: Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: _glass(radius: 14, fill: 30, line: 55),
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
                  autofocus: _av == i,
                  onTap: () => setState(() => _av = i),
                ),
            ],
          ),
        ],
      ],
    );
    final body = scroll
        ? Scrollbar(
            controller: _sc,
            thumbVisibility: true,
            thickness: 5,
            radius: const Radius.circular(3),
            child: SingleChildScrollView(
              controller: _sc,
              padding: const EdgeInsets.fromLTRB(16, 12, 22, 20),
              child: SizedBox(width: double.infinity, child: content),
            ),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: content,
          );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: glassOn(context)
              ? [Colors.white.withAlpha(165), Colors.white.withAlpha(105)]
              : [Colors.white.withAlpha(34), Colors.white.withAlpha(16)],
        ),
        border: Border.all(
            color: Colors.white.withAlpha(glassOn(context) ? 210 : 48)),
        boxShadow: [BoxShadow(color: _kViolet.withAlpha(70), blurRadius: 32)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            scroll ? Positioned.fill(child: body) : body,
            Positioned(top: 0, left: 30, right: 30, child: _glowLine()),
            Positioned(bottom: 0, left: 30, right: 30, child: _glowLine()),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      glass: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth >= 700) {
                final small = box.maxHeight < 460; // yatay telefon: önizleme küçülür
                return Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: LayoutBuilder(
                        builder: (context, lb) => Center(
                          // Sol kolon da ekrana sığar (gerekirse orantılı küçülür).
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  maxWidth: math.min(380.0, lb.maxWidth - 32)),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _head(small ? 96 : 128),
                                    const SizedBox(height: 12),
                                    _buttons(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 16, 24, 16),
                        child: _panel(scroll: true),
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
                  const SizedBox(height: 16),
                  _panel(scroll: false),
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
