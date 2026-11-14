part of 'main.dart';

Future<void> confirmDelete(BuildContext context, Account a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hesabı sil'),
      content: Text('"${a.name}" silinsin mi?'),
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
  if (ok == true) await app.remove(a);
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Hesaplar'),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AccountEditPage())),
          icon: const Icon(Icons.add),
          label: const Text('Hesap ekle'),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            if (app.accounts.isEmpty) {
              return const Center(child: Text('Henüz hesap yok'));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                for (final a in app.accounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FocusCard(
                      onTap: () {
                        app.switchTo(a);
                        Navigator.pop(context);
                      },
                      child: Row(
                        children: [
                          Icon(
                            a.id == app.activeId
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: a.id == app.activeId ? kAccent : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.name,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold)),
                                Text(
                                  a.type == 'xtream'
                                      ? 'Xtream • ${a.server}'
                                      : 'M3U • ${a.url}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.white54),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => AccountEditPage(edit: a)),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => confirmDelete(context, a),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class AccountEditPage extends StatefulWidget {
  final Account? edit;
  const AccountEditPage({super.key, this.edit});
  @override
  State<AccountEditPage> createState() => _AccountEditPageState();
}

class _AccountEditPageState extends State<AccountEditPage> {
  late String _type = widget.edit?.type ?? 'm3u';
  late final _name = TextEditingController(text: widget.edit?.name ?? '');
  late final _url = TextEditingController(text: widget.edit?.url ?? '');
  late final _server = TextEditingController(text: widget.edit?.server ?? '');
  late final _user = TextEditingController(text: widget.edit?.user ?? '');
  late final _pass = TextEditingController(text: widget.edit?.pass ?? '');
  String? _err;

  void _save() {
    if (_type == 'm3u' && _url.text.trim().isEmpty) {
      setState(() => _err = 'Liste adresini gir');
      return;
    }
    if (_type == 'xtream' &&
        (_server.text.trim().isEmpty ||
            _user.text.trim().isEmpty ||
            _pass.text.trim().isEmpty)) {
      setState(() => _err = 'Sunucu, kullanıcı adı ve şifreyi gir');
      return;
    }
    final name = _name.text.trim();
    final a = Account(
      id: widget.edit?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.isEmpty
          ? (_type == 'xtream' ? _server.text.trim() : 'Listem')
          : name,
      type: _type,
      url: _url.text.trim(),
      server: _server.text.trim(),
      user: _user.text.trim(),
      pass: _pass.text.trim(),
    );
    app.addOrUpdate(a);
    Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String label,
      {bool obscure = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(
            widget.edit == null ? 'Hesap ekle' : 'Hesabı düzenle'),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'm3u', label: Text('M3U')),
                    ButtonSegment(value: 'xtream', label: Text('Xtream')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 16),
                _field(_name, 'Hesap adı (isteğe bağlı)'),
                if (_type == 'm3u')
                  _field(_url, 'M3U liste adresi (URL)',
                      type: TextInputType.url)
                else ...[
                  _field(_server, 'Sunucu (ör. http://ornek.com:8080)',
                      type: TextInputType.url),
                  _field(_user, 'Kullanıcı adı'),
                  _field(_pass, 'Şifre', obscure: true),
                ],
                if (_err != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_err!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                FilledButton(onPressed: _save, child: const Text('Kaydet')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
