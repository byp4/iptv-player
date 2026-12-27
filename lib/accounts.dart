part of 'main.dart';

Future<void> confirmDelete(BuildContext context, Account a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _SetDialog(
      title: const Text('Oynatma listesini sil'),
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

String accountSub(Account a) {
  if (a.type == 'xtream') return 'Xtream • ${a.server}';
  if (a.type == 'stalker') return 'Stalker • ${a.portal}';
  if (a.url.startsWith('file://')) return 'M3U • Yüklenen dosya';
  return 'M3U • ${a.url}';
}

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Oynatma Listeleri'),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AccountEditPage())),
          icon: const Icon(Icons.add),
          label: const Text('Oynatma listesi ekle'),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([app, app.connTick]),
          builder: (context, _) {
            final list = app.accounts;
            if (list.isEmpty) {
              return const Center(child: Text('Bu profilde henüz liste yok'));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                const _ConnPoller(),
                for (final a in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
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
                                  color:
                                      a.id == app.activeId ? kAccent : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(a.name,
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold)),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 3),
                                        child: Row(
                                          children: [
                                            AccBadge(a.type),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                // tür rozette yazıyor; yalnız adres
                                                accountSub(a).substring(
                                                    accountSub(a).indexOf('• ') +
                                                        2),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.white54),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (app.expiryOf(a).isNotEmpty ||
                                          app.connOf(a).isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 2),
                                          child: Wrap(
                                            spacing: 14,
                                            runSpacing: 2,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              if (app.connOf(a).isNotEmpty)
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                        Icons.people_alt_outlined,
                                                        size: 15,
                                                        color: Colors.white54),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                        'Bağlantı: ${app.connOf(a)}',
                                                        style: const TextStyle(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .white54)),
                                                  ],
                                                ),
                                              if (app.expiryOf(a).isNotEmpty)
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                        Icons.event_available,
                                                        size: 15,
                                                        color:
                                                            Color(0xFFFFC107)),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                        'Bitiş: ${app.expiryOf(a)}',
                                                        style: const TextStyle(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .white54)),
                                                  ],
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Düzenle / sil ayrı odak noktaları: kumandada sağ-sol ile geçilir.
                        const SizedBox(width: 8),
                        FocusIconBtn(
                          icon: Icons.edit,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => AccountEditPage(edit: a)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FocusIconBtn(
                          icon: Icons.delete,
                          danger: true,
                          onTap: () => confirmDelete(context, a),
                        ),
                        const SizedBox(width: 8),
                        FocusIconBtn(
                          icon: Icons.refresh,
                          onTap: () {
                            // Listeyi sunucudan yeniden yükle; ilerleme ekranı ana sayfada görünür.
                            Navigator.pop(context);
                            if (a.id == app.activeId) {
                              app.load();
                            } else {
                              app.switchTo(a).then((_) => app.load());
                            }
                          },
                        ),
                      ],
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
  late final _portal = TextEditingController(text: widget.edit?.portal ?? '');
  late final _mac = TextEditingController(
      text: widget.edit?.mac ?? ''); // yeni eklemede boş
  String? _err;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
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
    if (_type == 'stalker') {
      if (_portal.text.trim().isEmpty) {
        setState(() => _err = 'Portal adresini gir');
        return;
      }
      final ok = RegExp(r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$')
          .hasMatch(_mac.text.trim());
      if (!ok) {
        setState(() => _err = 'MAC adresi AA:BB:CC:DD:EE:FF biçiminde olmalı');
        return;
      }
    }
    final name = _name.text.trim();
    final a = Account(
      id: widget.edit?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.isEmpty
          ? (_type == 'xtream'
              ? _server.text.trim()
              : (_type == 'stalker' ? 'Portal' : 'Listem'))
          : name,
      type: _type,
      url: _url.text.trim(),
      server: _server.text.trim(),
      user: _user.text.trim(),
      pass: _pass.text.trim(),
      portal: _portal.text.trim(),
      mac: _mac.text.trim().toUpperCase(),
      profileId: widget.edit?.profileId ?? '',
    );
    // Kaydetmeden önce hesabın gerçekten çalıştığını sına.
    if (!a.url.startsWith('file://')) {
      setState(() {
        _err = null;
        _busy = true;
      });
      final r = await _checkWithDialog(a);
      if (!mounted) return;
      setState(() => _busy = false);
      if (r != null && r.failed) {
        final choice = await AccountChecker.showFail(context, r);
        if (!mounted) return;
        if (choice == 'switch') {
          setState(() {
            if (r.suggestType == 'stalker') {
              final src = _type == 'xtream' ? _server.text : _url.text;
              if (_portal.text.trim().isEmpty) _portal.text = src.trim();
              _type = 'stalker';
            }
            _err = null;
          });
          return;
        }
        if (choice != 'save') return;
      } else if (r != null && r.level == CheckLevel.warn) {
        // Yalnızca uyarı varsa (ör. bağlantı limiti dolu) koyu, kısa bir bildirim göster.
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(r.message, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xE6202028),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ));
      }
    }
    app.addOrUpdate(a);
    Navigator.pop(context);
  }

  // Kontrol sürerken bekleme penceresi gösterir; "Atla" ile kontrol geçilebilir (null döner).
  Future<AccountCheckResult?> _checkWithDialog(Account a) async {
    var skipped = false;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: _SetDialog(
          content: const Row(
            children: [
              SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3)),
              SizedBox(width: 16),
              Expanded(child: Text('Hesap kontrol ediliyor…')),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () {
                  skipped = true;
                  Navigator.pop(ctx);
                },
                child: const Text('Atla')),
          ],
        ),
      ),
    );
    final r = await AccountChecker.run(a);
    if (skipped) return null;
    if (mounted) Navigator.of(context).pop();
    return r;
  }

  Widget _field(TextEditingController c, String label,
      {required IconData icon, bool obscure = false, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          prefixIcon: Icon(icon, size: 20),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 52, minHeight: 38),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // Başlık çubuğu yok: form en üstten başlar, geri oku sol üstte durur.
        body: SafeArea(
          child: Stack(children: [
          Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              // Dar (dikey) ekranda geri okuna yer bırak.
              padding: EdgeInsets.fromLTRB(16,
                  MediaQuery.sizeOf(context).width < 672 ? 52 : 10, 16, 10),
              children: [
                if (widget.edit == null) ...[
                  FocusCard(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const QrUploadPage())),
                    radius: 14,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.qr_code_2, size: 36, color: kAccent),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Telefondan yükle (QR)',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold)),
                              SizedBox(height: 2),
                              Text('QR kodu okut, listeyi telefondan gönder',
                                  style: TextStyle(
                                      fontSize: 13, color: Colors.white54)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SegmentedButton<String>(
                  style: const ButtonStyle(
                    visualDensity: VisualDensity(vertical: -2),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(value: 'm3u', label: Text('M3U')),
                    ButtonSegment(value: 'xtream', label: Text('Xtream')),
                    ButtonSegment(value: 'stalker', label: Text('MAC')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 10),
                _field(_name, 'Hesap adı (isteğe bağlı)',
                    icon: Icons.account_circle_outlined),
                if (_type == 'm3u')
                  _field(_url, 'M3U liste adresi (URL)',
                      icon: Icons.link, type: TextInputType.url)
                else if (_type == 'xtream') ...[
                  _field(_server, 'Sunucu (ör. http://ornek.com:8080)',
                      icon: Icons.dns_outlined, type: TextInputType.url),
                  _field(_user, 'Kullanıcı adı', icon: Icons.person_outline),
                  _field(_pass, 'Şifre', icon: Icons.lock_outline, obscure: true),
                ] else ...[
                  _field(_portal, 'Portal adresi (ör. http://ornek.com/c/)',
                      icon: Icons.link, type: TextInputType.url),
                  _field(_mac, 'MAC adresi', icon: Icons.memory),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _mac.text = app.deviceMac),
                      child: const Text('Bu cihazın MAC adresini kullan'),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Sağlayıcının verdiği MAC adresini gir ya da bu cihazın MAC adresini sağlayıcına kayıt ettir.',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ),
                ],
                if (_err != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_err!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                if (widget.edit == null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0x14FFFFFF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline,
                            size: 18, color: Colors.white60),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Liste eklenirken program rehberi (EPG) de indirilir. Liste büyükse bu işlem birkaç dakika sürebilir; lütfen bekle.',
                            style: TextStyle(
                                color: Colors.white60, fontSize: 12.5, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: const Icon(Icons.save, size: 20),
                    label: const Text('Kaydet')),
              ],
            ),
          ),
          ),
          const Positioned(top: 4, left: 8, child: BackButton()),
          ]),
        ),
      ),
    );
  }
}
