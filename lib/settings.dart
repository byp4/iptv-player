part of 'main.dart';

const kOnOff = {'on': 'Açık', 'off': 'Kapalı'};
const kSubStyleOpts = {
  'box': 'Arka plan kutulu',
  'bold': 'Kalın',
  'normal': 'Normal'
};
const kSubPosOpts = {'low': 'Alt', 'high': 'Yüksek'};
const kLangOpts = {
  '': 'Varsayılan',
  'tur': 'Türkçe',
  'eng': 'İngilizce',
  'ger,deu': 'Almanca',
  'fre,fra': 'Fransızca',
  'ara': 'Arapça',
  'rus': 'Rusça',
};
const kBufOpts = {'32': '32 MB (varsayılan)', '64': '64 MB', '128': '128 MB'};
const kUaOpts = {
  'default': 'Varsayılan',
  'vlc': 'VLC',
  'chrome': 'Chrome',
  'exo': 'ExoPlayer'
};
const kHwOpts = {'auto': 'Otomatik', 'no': 'Kapalı (yazılım)'};

const _gSel = LinearGradient(colors: [Colors.white, Colors.white]);
const _gUnsel = LinearGradient(colors: [kCard, kCard]);

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});
  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  int _tab = 0;
  static const _names = [
    'Hesaplar',
    'Profiller',
    'IPTV',
    'Oynatma',
    'Dil',
    'Altyazı',
    'Arayüz',
    'Hakkında',
  ];

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Widget _row(IconData icon, String title,
      {String? sub, Widget? trailing, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FocusCard(
        onTap: onTap,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16)),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub,
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.white54)),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing],
          ],
        ),
      ),
    );
  }

  Widget _pill(String t) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 160),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2E2B4F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kBorder),
      ),
      child: Text(t,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }

  Widget _choice(BuildContext c, IconData icon, String title, String sub,
      String key, Map<String, String> opts, String def,
      {bool reload = false}) {
    return _row(
      icon,
      title,
      sub: sub,
      trailing: _pill(opts[app.s(key, def)] ?? ''),
      onTap: () => chooseOption(c, title, key, opts, def, reload: reload),
    );
  }

  Widget _switch(IconData icon, String title, String sub, String key) {
    return _row(
      icon,
      title,
      sub: sub,
      trailing: ExcludeFocus(
        child: IgnorePointer(
          child: Switch(value: app.b(key), onChanged: (_) {}),
        ),
      ),
      onTap: () => app.setB(key, !app.b(key)),
    );
  }

  Future<void> _clear(BuildContext context, String title, Kind k) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Temizle')),
        ],
      ),
    );
    if (ok == true) await app.clearRecent(k);
  }

  Future<void> _wipe(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tüm veriler silinsin mi?'),
        content: const Text(
            'Hesaplar, profiller, favoriler ve ayarlar kalıcı olarak silinir.'),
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
    if (ok == true) await app.wipeAll();
  }

  List<Widget> _content(BuildContext context) {
    switch (_tab) {
      case 0:
        return [
          _row(Icons.playlist_play, 'Oynatma listesi değiştir',
              sub: app.active?.name ?? 'Hesap yok',
              onTap: () => _push(context, const AccountsPage())),
          _row(Icons.playlist_add, 'Liste / portal ekle',
              sub: 'M3U, Xtream veya Stalker (MAC)',
              onTap: () => _push(context, const AccountEditPage())),
          _row(Icons.refresh, 'Verileri yenile',
              sub: 'Aktif listeyi şimdi yeniden yükle',
              onTap: () => app.load()),
          _row(Icons.delete_outline, 'Aktif listeyi sil',
              sub: app.active?.name ?? 'Hesap yok', onTap: () {
            final a = app.active;
            if (a != null) confirmDelete(context, a);
          }),
          _row(Icons.memory, 'Cihaz MAC adresi',
              sub: 'Sağlayıcına kayıt ettirmek için dokun ve kopyala',
              trailing: _pill(app.deviceMac), onTap: () {
            Clipboard.setData(ClipboardData(text: app.deviceMac));
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('MAC adresi kopyalandı')));
          }),
        ];
      case 1:
        return [
          _switch(Icons.account_circle, 'Profil seçimini atla',
              'Son kullanılan profili otomatik yükle', 'skip_profile'),
          _row(Icons.switch_account, 'Profil değiştir',
              sub: 'Şu an: ${app.profile?.name ?? '-'}',
              onTap: () => app.logoutProfile()),
          _row(Icons.edit, 'Profili düzenle',
              sub: 'Ad ve avatarı değiştir', onTap: () {
            final p = app.profile;
            if (p != null) _push(context, ProfileEditPage(edit: p));
          }),
        ];
      case 2:
        return [
          _choice(context, Icons.sensors, 'Canlı yayın formatı',
              'Xtream için TS veya HLS (M3U8)', 'live_format', kFormatOpts, 'ts',
              reload: true),
          _switch(Icons.visibility_off, 'Global kategorileri gizle',
              "Adında 'global' geçen kategorileri gizle", 'hide_global'),
          _row(Icons.visibility_off, 'Canlı kategorilerini gizle',
              sub: '${app.hiddenLive.length} kategori gizli',
              onTap: () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'Canlı kategorilerini gizle', kind: Kind.live))),
          _row(Icons.visibility_off, 'VOD kategorilerini gizle',
              sub: '${app.hiddenMovie.length} kategori gizli',
              onTap: () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'VOD kategorilerini gizle', kind: Kind.movie))),
          _row(Icons.visibility_off, 'Dizi kategorilerini gizle',
              sub: '${app.hiddenSeries.length} kategori gizli',
              onTap: () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'Dizi kategorilerini gizle', kind: Kind.series))),
          _choice(context, Icons.sort_by_alpha, 'Canlı kategori sıralaması',
              'Kategorilerin sırası', 'cat_sort_live', kSortOpts, 'default'),
          _choice(context, Icons.sort_by_alpha, 'Film kategori sıralaması',
              'Kategorilerin sırası', 'cat_sort_movie', kSortOpts, 'default'),
          _choice(context, Icons.sort_by_alpha, 'Dizi kategori sıralaması',
              'Kategorilerin sırası', 'cat_sort_series', kSortOpts, 'default'),
          _choice(context, Icons.sort_by_alpha, 'Canlı yayın sıralama',
              'Kanalların sırası', 'chan_sort', kSortOpts, 'default'),
          _choice(context, Icons.sort_by_alpha, 'Favori kanal sıralaması',
              'Favorilerin sırası', 'fav_sort', kSortOpts, 'default'),
          _row(Icons.family_restroom, 'Ebeveyn kontrolü',
              sub: app.pin.isEmpty ? 'Kapalı' : 'PIN ile korunuyor',
              onTap: () => _push(context, const ParentalPage())),
          _row(Icons.history, 'Geçmiş kanalları temizle',
              onTap: () =>
                  _clear(context, 'Geçmiş kanallar silinsin mi?', Kind.live)),
          _row(Icons.history, 'Geçmiş filmleri temizle',
              onTap: () =>
                  _clear(context, 'Geçmiş filmler silinsin mi?', Kind.movie)),
          _row(Icons.history, 'Geçmiş dizileri temizle',
              onTap: () =>
                  _clear(context, 'Geçmiş diziler silinsin mi?', Kind.series)),
        ];
      case 3:
        return [
          _choice(context, Icons.open_in_new, 'Harici oynatıcı',
              'Yayınları başka bir uygulamada aç', 'ext_player', kExtOpts,
              'internal'),
          _choice(context, Icons.speed, 'Donanım çözücü',
              'Görüntü bozuluyorsa kapatmayı dene', 'hwdec', kHwOpts, 'auto'),
          _choice(context, Icons.storage, 'Tampon boyutu',
              'Büyük değer takılmaları azaltır', 'buffer', kBufOpts, '32'),
          _choice(context, Icons.public, 'User-Agent',
              'Bazı sunucular için gerekebilir', 'ua', kUaOpts, 'default'),
        ];
      case 4:
        return [
          _row(Icons.language, 'Uygulama dili',
              sub: 'Şimdilik yalnızca Türkçe',
              trailing: _pill('Türkçe'),
              onTap: () {}),
          _choice(context, Icons.volume_up, 'Varsayılan ses',
              'Tercih edilen ses parçası', 'alang', kLangOpts, ''),
          _choice(context, Icons.subtitles, 'Varsayılan altyazı',
              'Altyazı dilini otomatik seç', 'slang', kLangOpts, ''),
        ];
      case 5:
        return [
          _choice(context, Icons.text_fields, 'Altyazı boyutu',
              'Altyazılar için metin boyutu', 'sub_size', kSubSizeOpts, 'medium'),
          _choice(context, Icons.palette, 'Altyazı rengi',
              'Altyazılar için metin rengi', 'sub_color', kSubColorOpts, 'white'),
          _choice(context, Icons.format_bold, 'Altyazı stili',
              'Kalın, normal veya arka plan kutulu', 'sub_style', kSubStyleOpts,
              'box'),
          _choice(context, Icons.vertical_align_bottom, 'Altyazı konumu',
              'Ekrandaki dikey konum', 'sub_pos', kSubPosOpts, 'low'),
          _choice(context, Icons.blur_on, 'Stilize kontur',
              'Okunabilirlik için gölge ekler', 'sub_outline', kOnOff, 'on'),
        ];
      case 6:
        return [
          _choice(context, Icons.devices, 'Arayüz modu',
              'TV, tablet veya telefon düzenini zorla', 'device', kDeviceOpts,
              'auto'),
          _switch(Icons.schedule, 'Saati gizle', 'Ana sayfadaki saati gizle',
              'hide_clock'),
          _switch(Icons.visibility_off, 'Canlı sayfayı gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_live'),
          _switch(Icons.visibility_off, 'Film sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_movie'),
          _switch(Icons.visibility_off, 'Dizi sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_series'),
        ];
      default:
        final mq = MediaQuery.of(context);
        final res =
            '${(mq.size.width * mq.devicePixelRatio).round()} x ${(mq.size.height * mq.devicePixelRatio).round()}';
        return [
          _row(Icons.info_outline, 'Sürüm',
              trailing: _pill('0.4'), onTap: () {}),
          _row(Icons.inventory_2_outlined, 'Paket adı',
              sub: 'com.iptvplayer.iptv_player', onTap: () {}),
          _row(Icons.aspect_ratio, 'Ekran çözünürlüğü',
              trailing: _pill(res), onTap: () {}),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 16),
            child: Text(
              'IPTV Player herhangi bir yayın veya medya içeriği barındırmaz, sağlamaz veya dağıtmaz. Yalnızca sizin eklediğiniz playlist ve yayın kaynaklarını oynatır. Eklediğiniz içeriğe erişim için yasal hakkınız olduğundan emin olmak sizin sorumluluğunuzdadır.',
              style: TextStyle(color: Colors.white60, height: 1.4),
            ),
          ),
          _row(Icons.delete_forever, 'Tüm verileri sil',
              sub: 'Hesaplar, profiller, favoriler ve ayarlar silinir',
              onTap: () => _wipe(context)),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Ayarlar',
                    style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              ),
            ),
            SizedBox(
              height: 62,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (int i = 0; i < _names.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FocusTile(
                        gradient: i == _tab ? _gSel : _gUnsel,
                        radius: 26,
                        onTap: () => setState(() => _tab = i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          child: Center(
                            child: Text(
                              _names[i],
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: i == _tab ? Colors.black : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: _content(context),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class CategoryPickerPage extends StatefulWidget {
  final String title;
  final Kind? kind; // null = kilitli kategoriler (tüm türler)
  const CategoryPickerPage({super.key, required this.title, this.kind});
  @override
  State<CategoryPickerPage> createState() => _CategoryPickerPageState();
}

class _CategoryPickerPageState extends State<CategoryPickerPage> {
  late final Set<String> _sel = Set<String>.from(
      widget.kind == null ? app.locked : app.hiddenOf(widget.kind!));
  late final List<String> _groups = _loadGroups();

  List<String> _loadGroups() {
    final seen = <String>{};
    final l = <String>[];
    for (final c in app.channels) {
      if (widget.kind != null && c.kind != widget.kind) continue;
      if (seen.add(groupOf(c))) l.add(groupOf(c));
    }
    l.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(widget.title),
          actions: [
            TextButton(
              onPressed: () => setState(() => _sel.clear()),
              child: const Text('Temizle'),
            ),
            TextButton(
              onPressed: () async {
                if (widget.kind == null) {
                  await app.setLocked(_sel);
                } else {
                  await app.setHidden(widget.kind!, _sel);
                }
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
        body: _groups.isEmpty
            ? const Center(
                child: Text('Kategori yok (liste yüklendi mi?)',
                    style: TextStyle(color: Colors.white60)))
            : ListView.builder(
                itemCount: _groups.length,
                itemBuilder: (context, i) {
                  final g = _groups[i];
                  return CheckboxListTile(
                    value: _sel.contains(g),
                    title: Text(g, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _sel.add(g);
                      } else {
                        _sel.remove(g);
                      }
                    }),
                  );
                },
              ),
      ),
    );
  }
}

class ParentalPage extends StatelessWidget {
  const ParentalPage({super.key});

  Future<void> _setPin(BuildContext context) async {
    final p = await newPinDialog(context);
    if (p != null) await app.setS('pin', p);
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar('Ebeveyn kontrolü'),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final has = app.pin.isNotEmpty;
            Widget tile(IconData icon, String title, VoidCallback onTap) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FocusCard(
                  onTap: onTap,
                  radius: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  child: Row(
                    children: [
                      Icon(icon),
                      const SizedBox(width: 12),
                      Expanded(
                          child:
                              Text(title, style: const TextStyle(fontSize: 16))),
                    ],
                  ),
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!has)
                  tile(Icons.lock_outline, 'PIN belirle', () => _setPin(context))
                else ...[
                  tile(Icons.password, 'PIN değiştir', () async {
                    if (!await askPin(context, title: 'Mevcut PIN')) return;
                    if (!context.mounted) return;
                    await _setPin(context);
                  }),
                  tile(Icons.lock, 'Kilitli kategorileri seç', () async {
                    if (!await askPin(context, title: 'PIN gir')) return;
                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CategoryPickerPage(
                            title: 'Kilitli kategoriler'),
                      ),
                    );
                  }),
                  tile(Icons.lock_open, 'Ebeveyn kontrolünü kapat', () async {
                    if (!await askPin(context, title: 'PIN gir')) return;
                    app.unlocked.clear();
                    await app.setS('pin', '');
                  }),
                ],
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Kilitli kategorilerdeki içerikler açılırken PIN sorulur.',
                    style: TextStyle(color: Colors.white54),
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
