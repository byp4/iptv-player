part of 'main.dart';

class _SItem {
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback onTap;
  _SItem(this.icon, this.title, this.value, this.onTap);
}

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Future<void> _confirmClear(
      BuildContext context, String title, Kind? k) async {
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        String onoff(String k) => app.b(k) ? 'Açık' : 'Kapalı';
        String lab(Map<String, String> m, String k, String d) =>
            m[app.s(k, d)] ?? '';
        final items = <_SItem>[
          _SItem(Icons.playlist_play, 'Oynatma listesi değiştir',
              app.active?.name, () => _push(context, const AccountsPage())),
          _SItem(Icons.playlist_add, 'Oynatma listesi ekle', null,
              () => _push(context, const AccountEditPage())),
          _SItem(Icons.refresh, 'Listeyi yenile', null, () => app.load()),
          _SItem(
              Icons.sensors,
              'Canlı yayın formatı (Xtream)',
              lab(kFormatOpts, 'live_format', 'ts'),
              () => chooseOption(context, 'Canlı yayın formatı', 'live_format',
                  kFormatOpts, 'ts',
                  reload: true)),
          _SItem(
              Icons.devices,
              'Cihaz türünü seç',
              lab(kDeviceOpts, 'device', 'auto'),
              () => chooseOption(
                  context, 'Cihaz türü', 'device', kDeviceOpts, 'auto')),
          _SItem(Icons.visibility_off, 'Canlı sayfayı gizle',
              onoff('hide_live'),
              () => app.setB('hide_live', !app.b('hide_live'))),
          _SItem(Icons.visibility_off, 'Film sayfasını gizle',
              onoff('hide_movie'),
              () => app.setB('hide_movie', !app.b('hide_movie'))),
          _SItem(Icons.visibility_off, 'Dizi sayfasını gizle',
              onoff('hide_series'),
              () => app.setB('hide_series', !app.b('hide_series'))),
          _SItem(Icons.schedule, 'Saati gizle', onoff('hide_clock'),
              () => app.setB('hide_clock', !app.b('hide_clock'))),
          _SItem(
              Icons.visibility_off,
              'Canlı kategorilerini gizle',
              '${app.hiddenLive.length} gizli',
              () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'Canlı kategorilerini gizle', kind: Kind.live))),
          _SItem(
              Icons.visibility_off,
              'VOD kategorilerini gizle',
              '${app.hiddenMovie.length} gizli',
              () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'VOD kategorilerini gizle', kind: Kind.movie))),
          _SItem(
              Icons.visibility_off,
              'Dizi kategorilerini gizle',
              '${app.hiddenSeries.length} gizli',
              () => _push(
                  context,
                  const CategoryPickerPage(
                      title: 'Dizi kategorilerini gizle', kind: Kind.series))),
          _SItem(
              Icons.sort_by_alpha,
              'Canlı kategori sıralaması',
              lab(kSortOpts, 'cat_sort_live', 'default'),
              () => chooseOption(context, 'Canlı kategori sıralaması',
                  'cat_sort_live', kSortOpts, 'default')),
          _SItem(
              Icons.sort_by_alpha,
              'Film kategori sıralaması',
              lab(kSortOpts, 'cat_sort_movie', 'default'),
              () => chooseOption(context, 'Film kategori sıralaması',
                  'cat_sort_movie', kSortOpts, 'default')),
          _SItem(
              Icons.sort_by_alpha,
              'Dizi kategori sıralaması',
              lab(kSortOpts, 'cat_sort_series', 'default'),
              () => chooseOption(context, 'Dizi kategori sıralaması',
                  'cat_sort_series', kSortOpts, 'default')),
          _SItem(
              Icons.sort_by_alpha,
              'Canlı yayın sıralama',
              lab(kSortOpts, 'chan_sort', 'default'),
              () => chooseOption(context, 'Canlı yayın sıralama', 'chan_sort',
                  kSortOpts, 'default')),
          _SItem(
              Icons.sort_by_alpha,
              'Favori kanal sıralaması',
              lab(kSortOpts, 'fav_sort', 'default'),
              () => chooseOption(context, 'Favori kanal sıralaması',
                  'fav_sort', kSortOpts, 'default')),
          _SItem(
              Icons.family_restroom,
              'Ebeveyn kontrolü',
              app.pin.isEmpty ? 'Kapalı' : 'Açık',
              () => _push(context, const ParentalPage())),
          _SItem(
              Icons.open_in_new,
              'Harici oynatıcıyı seç',
              lab(kExtOpts, 'ext_player', 'internal'),
              () => chooseOption(context, 'Oynatıcı', 'ext_player', kExtOpts,
                  'internal')),
          _SItem(
              Icons.subtitles,
              'Altyazı boyutu',
              lab(kSubSizeOpts, 'sub_size', 'medium'),
              () => chooseOption(context, 'Altyazı boyutu', 'sub_size',
                  kSubSizeOpts, 'medium')),
          _SItem(
              Icons.subtitles,
              'Altyazı rengi',
              lab(kSubColorOpts, 'sub_color', 'white'),
              () => chooseOption(context, 'Altyazı rengi', 'sub_color',
                  kSubColorOpts, 'white')),
          _SItem(Icons.history, 'Geçmiş kanalları temizle', null,
              () => _confirmClear(context, 'Geçmiş kanallar silinsin mi?', Kind.live)),
          _SItem(Icons.history, 'Geçmiş filmleri temizle', null,
              () => _confirmClear(context, 'Geçmiş filmler silinsin mi?', Kind.movie)),
          _SItem(Icons.history, 'Geçmiş dizileri temizle', null,
              () => _confirmClear(context, 'Geçmiş diziler silinsin mi?', Kind.series)),
          _SItem(
              Icons.info_outline,
              'Hakkında',
              '0.3',
              () => showAboutDialog(
                    context: context,
                    applicationName: 'IPTV Player',
                    applicationVersion: '0.3',
                  )),
        ];
        return LayoutBuilder(builder: (context, box) {
          final cols = isWide(box.maxWidth) ? 2 : 1;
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
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisExtent: 64,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 12,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final it = items[i];
                    return FocusCard(
                      onTap: it.onTap,
                      radius: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Center(
                        child: Row(
                          children: [
                            Icon(it.icon),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(it.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 16)),
                            ),
                            if (it.value != null)
                              Flexible(
                                child: Text(it.value!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFFB4AEFF))),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        });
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
