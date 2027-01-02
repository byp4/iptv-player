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
const kAppLangOpts = {'tr': 'Türkçe', 'en': 'English'};
const kRefreshOpts = {
  'open': 'Her açılışta',
  'daily': 'Günlük',
  'weekly': 'Haftalık',
  'manual': 'Yalnızca elle',
};
const kBufOpts = {
  'auto': 'Otomatik',
  '32': '32 MB',
  '64': '64 MB',
  '128': '128 MB',
  '256': '256 MB',
};
const kEngineOpts = {'auto': 'Otomatik', 'exo': 'ExoPlayer', 'mpv': 'MPV', 'libvlc': 'libVLC'};

const kDecOpts = {'auto': 'Otomatik', 'hw': 'Donanım', 'sw': 'Yazılım'};

const kUaOpts = {
  'default': 'Varsayılan',
  'vlc': 'VLC',
  'chrome': 'Chrome',
  'exo': 'ExoPlayer'
};

LinearGradient get _gSel => isBlack
    ? kBlackGrad
    : isNeon
    ? const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF8B5CFF), Color(0xFF3B6BFF)])
    : LinearGradient(colors: [kAccent, kAccent]);
LinearGradient get _gUnsel => isBlack
    ? const LinearGradient(colors: [kBlackCard, kBlackCard])
    : isNeon
    ? kNeonGlass
    : const LinearGradient(colors: [kCard, kCard]);

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});
  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  int _tab = 0;
  final ScrollController _tabScroll = ScrollController();
  // Sekme düğmeleri için odak düğümleri: içerikten yukarı çıkınca odak, geometrik olarak
  // en yakın (ortadaki "Dil") sekmeye değil, seçili sekmeye dönsün.
  final Map<int, FocusNode> _tabNodes = {};
  FocusNode _tabNode(int i) => _tabNodes.putIfAbsent(i, () => FocusNode());

  // Ekranın gerçek çözünürlüğü (ör. "3840 x 2160 · 60 Hz"); alınamazsa Flutter boyutu gösterilir.
  String? _hwRes;

  @override
  void initState() {
    super.initState();
    Media3Player.displayMode().then((m) {
      final w = (m['w'] as num?)?.toInt() ?? 0;
      final h = (m['h'] as num?)?.toInt() ?? 0;
      final hz = (m['hz'] as num?)?.toDouble() ?? 0;
      if (w > 0 && h > 0 && mounted) {
        setState(() => _hwRes =
            '$w x $h${hz > 0 ? ' · ${hz.round()} Hz' : ''}');
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    for (final n in _tabNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  // İçerikten menüye dönüş (sol menüde SOL, üst menüde YUKARI): seçili sekmeye geç.
  KeyEventResult _contentKey(FocusNode wrapper, KeyEvent e, bool side) {
    final key =
        side ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowUp;
    if (e is KeyUpEvent || e.logicalKey != key) {
      return KeyEventResult.ignored;
    }
    final f = FocusManager.instance.primaryFocus;
    if (f == null) return KeyEventResult.ignored;
    try {
      final r = f.rect;
      for (final n in wrapper.traversalDescendants) {
        if (identical(n, f) || !n.canRequestFocus) continue;
        // O yönde başka öğe varsa varsayılan gezinme çalışsın.
        final o = n.rect;
        if (side
            ? o.right <= r.left + 4 && o.top < r.bottom && o.bottom > r.top
            : o.bottom <= r.top + 4) {
          return KeyEventResult.ignored;
        }
      }
    } catch (_) {
      return KeyEventResult.ignored;
    }
    final t = _tabNodes[_tab];
    if (t == null || !t.canRequestFocus) return KeyEventResult.ignored;
    t.requestFocus();
    return KeyEventResult.handled;
  }

  // Kumandayla sekmeler arasında gezerken üst menüyü düzgün kaydırır:
  // ilk sekme en sola, son sekme en sağa oturur, diğerleri ortalanır.
  void _tabFocused(BuildContext tc, int i) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tabScroll.hasClients) return;
      const d = Duration.zero;
      final p = _tabScroll.position;
      if (i == 0) {
        _tabScroll.jumpTo(p.minScrollExtent);
      } else if (i == _names.length - 1) {
        _tabScroll.jumpTo(p.maxScrollExtent);
      } else if (tc.mounted) {
        Scrollable.ensureVisible(tc,
            alignment: 0.5, duration: d, curve: Curves.easeOut);
      }
    });
  }
  static const _names = [
    'Profiller', 'Hesaplar', 'Portal', 'Oynatıcı', 'Altyazı', 'Arayüz',
    'Dil', 'AI', 'Hakkında',
  ];
  // _names ile aynı sırada.
  static const _tabIcons = [
    Icons.people_alt_outlined, // Profiller
    Icons.playlist_play, // Hesaplar
    Icons.dns_outlined, // Portal
    Icons.play_circle_outline, // Oynatıcı
    Icons.subtitles_outlined, // Altyazı
    Icons.dashboard_outlined, // Arayüz
    Icons.language, // Dil
    Icons.auto_awesome, // AI
    Icons.info_outline, // Hakkında
  ];

  void _push(BuildContext c, Widget p) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => p));

  Widget _row(IconData icon, String title,
      {String? sub, Widget? trailing, Widget? leading, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: FocusCard(
        onTap: onTap,
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            leading ?? Icon(icon, size: 20, color: isNeon ? kNeonLilac : Colors.white70),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14)),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(sub,
                          style: TextStyle(
                              fontSize: 11,
                              color: isNeon ? kNeonMuted : Colors.white54)),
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
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isNeon ? const Color(0x335B5BFF) : kSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isNeon ? const Color(0x887C6CFF) : kBorder),
      ),
      child: Text(t,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _choice(BuildContext c, IconData icon, String title, String sub,
      String key, Map<String, String> opts, String def,
      {bool reload = false}) {
    return _row(icon, title,
        sub: sub,
        trailing: _pill(opts[app.s(key, def)] ?? ''),
        onTap: () => chooseOption(c, title, key, opts, def, reload: reload));
  }

  Widget _switchRow(
      IconData icon, String title, String sub, bool value, VoidCallback onTap) {
    return _row(icon, title,
        sub: sub,
        trailing: ExcludeFocus(
            child: IgnorePointer(
                child: Switch(value: value, onChanged: (_) {}))),
        onTap: onTap);
  }

  Widget _switch(IconData icon, String title, String sub, String key) {
    return _switchRow(
        icon, title, sub, app.b(key), () => app.setB(key, !app.b(key)));
  }

  String _shiftLabel(int m) {
    if (m == 0) return 'Yok';
    final a = m.abs();
    final h = a ~/ 60, r = a % 60;
    return '${m > 0 ? '+' : '-'}$h${r == 0 ? '' : ':${r.toString().padLeft(2, '0')}'} sa';
  }

  Future<void> _shiftDialog(BuildContext context) async {
    var auto = EpgService.isAuto;
    var v = auto ? EpgService.autoShiftMin : EpgService.shiftMin;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => _SetDialog(
          title: const Text('EPG saat farkı'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                      autofocus: true,
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => set(() {
                            auto = false;
                            v = (v - 30).clamp(-720, 720);
                          })),
                  Text(auto ? 'Otomatik' : _shiftLabel(v),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => set(() {
                            auto = false;
                            v = (v + 30).clamp(-720, 720);
                          })),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                  'Rehber gerçek yayından ileride ise (sırası gelmemiş program "şimdi" görünüyorsa) eksi değer ver.',
                  style: TextStyle(fontSize: 12.5, color: Colors.white60)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => set(() => auto = true),
                child: const Text('Otomatik')),
            TextButton(
                onPressed: () => set(() {
                      auto = false;
                      v = 0;
                    }),
                child: const Text('Sıfırla')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await EpgService.setShift(auto ? 'auto' : '$v');
      if (mounted) setState(() {});
    }
  }

  Future<void> _textDialog(
      BuildContext context, String title, String key, String def) async {
    final ctrl = TextEditingController(text: app.s(key, def));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _SetDialog(
        title: Text(title),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet')),
        ],
      ),
    );
    if (ok == true) await app.setS(key, ctrl.text.trim());
  }

  Future<void> _confirm(BuildContext context, String title, String msg,
      Future<void> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _SetDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Onayla')),
        ],
      ),
    );
    if (ok == true) await action();
  }

  List<Widget> _content(BuildContext context) {
    switch (_tab) {
      case 1:
        return [
          _row(Icons.playlist_play, 'Oynatma listesi değiştir',
              sub: app.active?.name ?? 'Hesap yok',
              onTap: () => _push(context, const AccountsPage())),
          _row(Icons.playlist_add, 'Liste / portal ekle',
              sub: 'M3U, Xtream veya Stalker (MAC)',
              onTap: () => _push(context, const AccountEditPage())),
          _row(Icons.qr_code_2, 'Telefondan liste yükle (QR)',
              sub: 'QR kodu okut, listeyi telefondan gönder',
              onTap: () => _push(context, const QrUploadPage())),
          _row(Icons.refresh, 'Verileri yenile',
              sub: 'Aktif listeyi şimdi yeniden yükle', onTap: () => app.load()),
          _row(Icons.delete_outline, 'Aktif listeyi sil',
              sub: app.active?.name ?? 'Hesap yok', onTap: () {
            final a = app.active;
            if (a != null) confirmDelete(context, a);
          }),
        ];
      case 0:
        return [
          _switch(Icons.account_circle, 'Profil seçimini atla',
              'Son kullanılan profili otomatik yükle', 'skip_profile'),
          _row(Icons.switch_account, 'Profil değiştir',
              sub: 'Şu an: ${app.profile?.name ?? '-'}',
              onTap: () => app.logoutProfile()),
          _row(Icons.edit, 'Profili düzenle', sub: 'Ad ve avatarı değiştir',
              onTap: () {
            final p = app.profile;
            if (p != null) _push(context, ProfileEditPage(edit: p));
          }),
          _row(Icons.family_restroom, 'Ebeveyn kontrolü',
              sub: app.pin.isEmpty ? 'Kapalı' : 'PIN ile korunuyor',
              onTap: () => _push(context, const ParentalPage())),
          for (final e in [
            [Kind.live, 'Geçmiş kanalları temizle'],
            [Kind.movie, 'Geçmiş filmleri temizle'],
            [Kind.series, 'Geçmiş dizileri temizle'],
          ])
            _row(Icons.history, e[1] as String,
                onTap: () => _confirm(context, e[1] as String,
                    'Bu işlem geri alınamaz.',
                    () => app.clearRecent(e[0] as Kind))),
        ];
      case 2:
        return [
          _row(Icons.link, 'EPG kaynağı (XMLTV)',
              sub: EpgService.manualUrl.isEmpty
                  ? 'Eklenmemiş'
                  : EpgService.manualUrl,
              onTap: () => epgSourceDialog(context)),
          _row(Icons.refresh, 'EPG\'yi yenile',
              sub: 'Rehberi baştan indirir ve işler',
              onTap: () async {
                final m = ScaffoldMessenger.of(context);
                m.showSnackBar(const SnackBar(
                    content: Text('EPG yenileniyor, birkaç dakika sürebilir…')));
                final r = await EpgService.refreshNow();
                m.showSnackBar(SnackBar(content: Text(r)));
                if (mounted) setState(() {});
              }),
          _row(Icons.cloud_sync, 'EPG arka planda güncelleme',
              sub: app.b('epg_bg')
                  ? 'Uygulama kapalıyken de güncellenir'
                  : 'Yalnızca uygulama açıkken güncellenir',
              trailing: _pill(app.b('epg_bg') ? 'Açık' : 'Kapalı'),
              onTap: () async {
                await askBgEpg(context);
                if (mounted) setState(() {});
              }),
          if (app.b('epg_bg'))
            FutureBuilder<String>(
              future: SharedPreferences.getInstance().then((p) async {
                await p.reload();
                return p.getString('s_epg_bg_info') ?? '';
              }),
              builder: (context, s) => _row(
                  Icons.history_toggle_off, 'Son arka plan güncellemesi',
                  sub: (s.data ?? '').isEmpty ? 'Henüz çalışmadı' : s.data!,
                  onTap: () {}),
            ),
          _row(Icons.schedule, 'EPG saat farkı',
              sub: EpgService.isAuto
                  ? 'Otomatik (ŞU AN: ${_shiftLabel(EpgService.autoShiftMin)}). Rehber ileri ise geri alınır.'
                  : 'Elle ayarlandı. Rehber ileride görünüyorsa − değer ver.',
              trailing: _pill(EpgService.isAuto
                  ? 'Otomatik'
                  : _shiftLabel(EpgService.shiftMin)),
              onTap: () => _shiftDialog(context)),
          // Ekran açıkken saniyede bir tazelenir: işlem bitince hemen görünür.
          // Builder: satır ekrandan çıkıp geri gelince akış yeniden kurulsun;
          // aynı tek dinleyicili akış ikinci kez dinlenirse hata verir.
          Builder(
            builder: (_) => StreamBuilder<int>(
              stream: Stream<int>.periodic(const Duration(seconds: 1), (i) => i),
              builder: (context, _) => _row(Icons.storage, 'EPG durumu',
                  sub: '${AppDb.diag()}\nEPG: ${EpgService.status.isEmpty ? '—' : EpgService.status}',
                  onTap: () {}),
            ),
          ),
          _choice(context, Icons.update, 'Liste yenileme sıklığı',
              'Liste açılışta ne zaman güncellensin', 'refresh', kRefreshOpts,
              'daily'),
          _row(Icons.speed, 'Liste açılış süresi',
              sub: app.loadTiming.isEmpty
                  ? 'Henüz ölçülmedi (liste önbellekten açılınca görünür)'
                  : app.loadTiming,
              onTap: () {}),
          _choice(context, Icons.sensors, 'Canlı yayın formatı',
              'Xtream için TS veya HLS (M3U8)', 'live_format', kFormatOpts, 'ts',
              reload: true),
          _switch(Icons.visibility_off, 'Global kategorileri gizle',
              "Adında 'global' geçen kategorileri gizle", 'hide_global'),
          for (final e in [
            [Kind.live, 'Canlı kategorilerini gizle'],
            [Kind.movie, 'Film kategorilerini gizle'],
            [Kind.series, 'Dizi kategorilerini gizle'],
          ])
            _row(Icons.visibility_off, e[1] as String,
                sub: '${app.hiddenOf(e[0] as Kind).length} kategori gizli',
                onTap: () => _push(
                    context,
                    CategoryPickerPage(
                        title: e[1] as String, kind: e[0] as Kind))),
          for (final e in const [
            ['cat_sort_live', 'Canlı kategori sıralaması'],
            ['cat_sort_movie', 'Film kategori sıralaması'],
            ['cat_sort_series', 'Dizi kategori sıralaması'],
            ['chan_sort', 'Canlı yayın sıralama'],
            ['fav_sort', 'Favori kanal sıralaması'],
          ])
            _choice(context, Icons.sort_by_alpha, e[1], 'Sıralama düzeni', e[0],
                kSortOpts, 'default'),
        ];
      case 3:
        return [
          _choice(context, Icons.play_circle_outline, 'Oynatıcı motoru',
              'Film ve dizide kullanılır', 'player_engine', kEngineOpts, 'auto'),
          _choice(context, Icons.movie_outlined, 'Video çözücü',
              'Görüntü bozuksa dene', 'vdec', kDecOpts, 'auto'),
          _choice(context, Icons.graphic_eq, 'Ses çözücü',
              'MPV sesi her zaman yazılımla çözer', 'adec', kDecOpts, 'auto'),
          _choice(context, Icons.open_in_new, 'Harici oynatıcı',
              'Yayınları başka bir uygulamada aç', 'ext_player', kExtOpts,
              'internal'),
          _switchRow(
              Icons.skip_next,
              'Sonraki bölüm',
              'Bölüm bitince otomatik geçer',
              app.b('auto_next'),
              () => app.setB('auto_next', !app.b('auto_next'))),
          _switchRow(
              Icons.smart_display_outlined,
              'Rehber önizlemesi',
              'Kanala basınca küçük ekranda oynat, tekrar basınca tam ekran',
              !app.b('guide_noprev'),
              () => app.setB('guide_noprev', !app.b('guide_noprev'))),
          _switchRow(
              Icons.bolt,
              'Performans modu',
              '4K/1080p: oynatıcıda ışık ve cam efektlerini kapatır, tamponu büyütür, EPG işlemini yayında durdurur',
              !app.b('perf_off'),
              () => app.setB('perf_off', !app.b('perf_off'))),
          _choice(context, Icons.storage, 'Tampon boyutu',
              'Otomatik: canlıda 64 MB, filmde 128 MB', 'buffer', kBufOpts,
              'auto'),
          _choice(context, Icons.public, 'User-Agent',
              'Bazı sunucular için gerekebilir', 'ua', kUaOpts, 'default'),
        ];
      case 6:
        return [
          _choice(context, Icons.language, 'Uygulama dili',
              'Menü ve etiketlerin dili', 'lang', kAppLangOpts, 'tr'),
          _choice(context, Icons.volume_up, 'Varsayılan ses',
              'Tercih edilen ses parçası', 'alang', kLangOpts, ''),
          _choice(context, Icons.subtitles, 'Varsayılan altyazı',
              'Altyazı dilini otomatik seç', 'slang',
              {...kLangOpts, '': 'Kapalı'}, ''),
        ];
      case 4:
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
      case 5:
        return [
          _row(Icons.auto_awesome_mosaic_outlined, 'Temalar',
              sub: 'Uygulamanın görünümünü seç',
              trailing: _pill(curTheme.name),
              onTap: () => showThemePicker(context)),
          _choice(context, Icons.devices, 'Arayüz modu',
              'TV, tablet veya telefon düzenini zorla', 'device', kDeviceOpts,
              'auto'),
          _switchRow(
              Icons.schedule,
              'Saati göster',
              'Üstte saati göster',
              !app.b('hide_clock'),
              () => app.setB('hide_clock', !app.b('hide_clock'))),
          _switch(Icons.visibility_off, 'Canlı sayfayı gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_live'),
          _switch(Icons.visibility_off, 'Film sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_movie'),
          _switch(Icons.visibility_off, 'Dizi sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_series'),
        ];
      case 7:
        return [
          _row(Icons.bolt, 'Bugünkü kullanım',
              trailing: _pill(
                  '${app.s('ai_day') == '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}' ? app.s('ai_count', '0') : '0'}/$aiDailyLimit'),
              onTap: () {}),
          if (!lic.premium)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FocusCard(
                onTap: () => _push(context, const PremiumScreen()),
                radius: 16,
                padding: const EdgeInsets.all(2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isBlack
                          ? const [Color(0x33FFFFFF), Color(0x11FFFFFF)]
                          : const [Color(0x668E5BFF), Color(0x66FF5BC8), Color(0x663FC8FF)],
                    ),
                    border: Border.all(color: const Color(0x55FFFFFF)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                              colors: [Color(0xFFFFD36B), Color(0xFFFF8A5B)]),
                        ),
                        child: const Icon(Icons.auto_awesome,
                            color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Yapay zekayı sınırlarına kadar kullan ✨',
                                style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800)),
                            SizedBox(height: 4),
                            Text(
                                'Ücretsiz günlük 5 sorgu hakkın var. Premium satın al, günde 15 sorguyla yapay zekayla keşfetmeye daha çok devam et.',
                                style: TextStyle(
                                    fontSize: 13,
                                    height: 1.35,
                                    color: Colors.white70)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const PremiumGem(size: 30, color: Color(0xFFFFD36B)),
                    ],
                  ),
                ),
              ),
            ),
        ];
      default:
        final mq = MediaQuery.of(context);
        final res = _hwRes ??
            '${(mq.size.width * mq.devicePixelRatio).round()} x ${(mq.size.height * mq.devicePixelRatio).round()}';
        return [
          _row(Icons.info_outline, 'Sürüm',
              trailing: _pill(kBuildName), onTap: () {}),
          _row(Icons.inventory_2_outlined, 'Paket adı',
              sub: 'com.akincilarplayer.iptvplayer', onTap: () {}),
          _row(Icons.aspect_ratio, 'Ekran çözünürlüğü',
              trailing: _pill(res), onTap: () {}),
          _row(Icons.workspace_premium, 'Premium',
              leading: PremiumGem(
                  size: 24, color: isNeon ? kNeonLilac : Colors.white70),
              sub: lic.premium
                  ? 'Aktif · ${lic.planTitle} · ${lic.untilLabel}'
                  : 'Deneme: ${lic.trialDaysLeft} gün kaldı · Paketleri gör',
              onTap: () => _push(context, const PremiumScreen())),
          if (!kPlayBuild) _row(Icons.system_update, 'Güncellemeleri denetle',
              sub: 'Sürüm: $kBuildName',
              onTap: () => checkForUpdate(manual: true, context: context)),
          _row(Icons.memory, 'Cihaz MAC adresi',
              sub: 'Sağlayıcına kayıt ettirmek için dokun ve kopyala',
              trailing: _pill(app.deviceMac), onTap: () {
            Clipboard.setData(ClipboardData(text: app.deviceMac));
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('MAC adresi kopyalandı')));
          }),
          _row(Icons.gavel, 'Yasal bilgiler',
              sub: 'Koşullar, gizlilik, KVKK, iade, veri silme, telif',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LegalScreen()))),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              '© 2026 Akıncılar IPTV Player. Tüm hakları saklıdır.',
              style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                  height: 1.4),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              'Akıncılar IPTV Player’a aittir. İzinsiz kopyalanması, çoğaltılması veya dağıtılması yasaktır.',
              style: TextStyle(color: Colors.white60, height: 1.4, fontSize: 13),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              'Akıncılar IPTV Player herhangi bir yayın veya medya içeriği barındırmaz, sağlamaz veya dağıtmaz. Yalnızca sizin eklediğiniz playlist ve yayın kaynaklarını oynatır. Eklediğiniz içeriğe erişim için yasal hakkınız olduğundan emin olmak sizin sorumluluğunuzdadır.',
              style: TextStyle(color: Colors.white60, height: 1.4),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              'Film ve dizi bilgileri (açıklama, oyuncular, görseller) TMDB API kullanılarak sağlanır. Bu ürün TMDB API\'sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.\n\nThis product uses the TMDB API but is not endorsed or certified by TMDB.',
              style: TextStyle(color: Colors.white60, height: 1.4, fontSize: 13),
            ),
          ),
          _row(Icons.delete_forever, 'Tüm verileri sil',
              sub: 'Hesaplar, profiller, favoriler ve ayarlar silinir',
              onTap: () => _confirm(
                  context,
                  'Tüm veriler silinsin mi?',
                  'Hesaplar, profiller, favoriler ve ayarlar kalıcı olarak silinir.',
                  () => app.wipeAll())),
        ];
    }
  }

  // Sekme düğmesi: geniş ekranda sol menüde, dar ekranda üstte kullanılır.
  Widget _tabButton(int i, {required bool side}) {
    final color = i == _tab ? kOnAccent : Colors.white;
    final label = Text(_names[i],
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: side ? 17 : 13,
            fontWeight: FontWeight.w600,
            color: color));
    return Builder(
        builder: (tc) => FocusTile(
              focusNode: _tabNode(i),
              gradient: i == _tab ? _gSel : _gUnsel,
              radius: side ? 12 : 26,
              onFocus: () => _tabFocused(tc, i),
              onTap: () => setState(() => _tab = i),
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 14, vertical: side ? 0 : 7),
                child: Row(
                    mainAxisSize: side ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      Icon(_tabIcons[i], size: side ? 22 : 16, color: color),
                      SizedBox(width: side ? 12 : 8),
                      if (side) Expanded(child: label) else label,
                    ]),
              ),
            ));
  }

  // [itemH]: sol menüde düğme yüksekliği (menü ekranı yukarıdan aşağı doldursun).
  Widget _tabList({required bool side, double? itemH}) {
    return ListView(
      controller: _tabScroll,
      scrollDirection: side ? Axis.vertical : Axis.horizontal,
      // Boşluk: odaktaki sekmenin büyümesi/çerçevesi kesilmesin.
      padding: side
          ? const EdgeInsets.fromLTRB(14, 8, 8, 8)
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      children: [
        for (int i = 0; i < _names.length; i++)
          Padding(
            padding: side
                ? const EdgeInsets.only(bottom: 6)
                : const EdgeInsets.only(right: 8),
            child: side
                ? SizedBox(height: itemH, child: _tabButton(i, side: true))
                : _tabButton(i, side: false),
          ),
      ],
    );
  }

  Widget _contentList(BuildContext context, {required bool side}) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (n, e) => _contentKey(n, e, side),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: _content(context),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return LayoutBuilder(builder: (context, box) {
          // TV ve yatay ekranda menü solda; dikey telefonda üstte kalır.
          if (box.maxWidth >= 640) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 220,
                  // 16: üst/alt boşluk, 6: düğme arası. Çok kısa ekranda kaydırılır.
                  child: _tabList(
                      side: true,
                      itemH: ((box.maxHeight - 16) / _names.length - 6)
                          .clamp(40.0, 84.0)
                          .toDouble()),
                ),
                Expanded(child: _contentList(context, side: true)),
              ],
            );
          }
          return Column(
            children: [
              const SizedBox(height: 4),
              SizedBox(height: 52, child: _tabList(side: false)),
              Expanded(child: _contentList(context, side: false)),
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

  @override
  void initState() {
    super.initState();
    final k = widget.kind;
    if (k != null) _sel.addAll(_groups.where((g) => app.categoryHidden(k, g)));
  }

  // Kumanda: SOL tuş = en alta, SAĞ tuş = en üste atla (uzun liste için hızlı gezinme)
  final ScrollController _scroll = ScrollController();
  final Map<int, FocusNode> _nodes = {};
  FocusNode _node(int i) => _nodes.putIfAbsent(i, () => FocusNode());

  @override
  void dispose() {
    _scroll.dispose();
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _jump({required bool toEnd}) {
    if (_groups.isEmpty) return;
    final i = toEnd ? _groups.length - 1 : 0;
    if (_scroll.hasClients) {
      _scroll.jumpTo(toEnd ? _scroll.position.maxScrollExtent : 0);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final n = _nodes[i];
      final ctx = n?.context;
      if (n == null || ctx == null) return;
      n.requestFocus();
      Scrollable.ensureVisible(ctx, alignment: toEnd ? 1.0 : 0.0);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (k != LogicalKeyboardKey.arrowLeft &&
        k != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) _jump(toEnd: k == LogicalKeyboardKey.arrowLeft);
    return KeyEventResult.handled;
  }

  // --- Önek ile toplu seçim (ör. DE, AU, TR) ---
  static final RegExp _pfxLead = RegExp(r'^[^\p{L}\p{N}]+', unicode: true);
  static final RegExp _pfxTok = RegExp(r'^[\p{L}\p{N}]+', unicode: true);
  static final RegExp _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

  // Baştaki simge/ayraçları atar: "|TR| Spor", "🇩🇪 DE ☀ Film" -> "TR| Spor", "DE ☀ Film".
  String _core(String g) => g.replaceFirst(_pfxLead, '').toUpperCase();

  List<String> _parsePrefixes(String t) => t
      .toUpperCase()
      .split(RegExp(r'[,;\s]+'))
      .where((e) => e.isNotEmpty)
      .toList();

  // Kısa önekler (<=3 harf, ör. TR/DE) kelime sınırı ister: "DE" -> "DEUTSCH"i yakalamaz.
  bool _matches(String g, List<String> ps) {
    final c = _core(g);
    for (final p in ps) {
      if (!c.startsWith(p)) continue;
      if (p.length > 3 || c.length == p.length) return true;
      if (!_alnum.hasMatch(c[p.length])) return true;
    }
    return false;
  }

  Future<void> _prefixDialog() async {
    final lock = widget.kind == null;
    final counts = <String, int>{};
    for (final g in _groups) {
      final m = _pfxTok.firstMatch(_core(g));
      if (m != null) {
        final k = m.group(0)!;
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    final keys = counts.keys.where((k) => counts[k]! >= 2).toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final ctl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dc) => StatefulBuilder(builder: (dc, setD) {
        final ps = _parsePrefixes(ctl.text);
        final n = ps.isEmpty ? 0 : _groups.where((g) => _matches(g, ps)).length;
        // Yatay telefonda yükseklik az: eylem butonları actions'ta alt alta dizilince
        // içerik 0'a sıkışıyordu. Bu yüzden her şey kaydırılabilir içerikte, butonlar Wrap'te.
        Widget act(String label, IconData icon, VoidCallback fn) => OutlinedButton.icon(
              onPressed: ps.isEmpty ? null : fn,
              icon: Icon(icon, size: 18),
              label: Text(label),
            );
        return _SetDialog(
          scrollable: true,
          title: const Text('Önek ile kategori seç'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctl,
                  decoration:
                      InputDecoration(hintText: tr('Önek (örn. DE, AU, TR)')),
                  onChanged: (_) => setD(() {}),
                ),
                const SizedBox(height: 8),
                Text('Eşleşen: $n kategori',
                    style: const TextStyle(color: Colors.white70)),
                if (keys.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Algılanan önekler',
                      style: TextStyle(color: Colors.white54)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final k in keys.take(60))
                        ActionChip(
                          label: Text('$k (${counts[k]})'),
                          backgroundColor:
                              ps.contains(k) ? kAccent.withOpacity(0.45) : null,
                          onPressed: () {
                            final cur = _parsePrefixes(ctl.text);
                            if (!cur.remove(k)) cur.add(k);
                            ctl.text = cur.join(', ');
                            ctl.selection = TextSelection.collapsed(
                                offset: ctl.text.length);
                            setD(() {});
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    act(lock ? 'Bunları kilitle' : 'Bunları işaretle (gizle)',
                        Icons.check_box_outlined, () {
                      setState(() =>
                          _sel.addAll(_groups.where((g) => _matches(g, ps))));
                      Navigator.pop(dc);
                    }),
                    act(
                        lock
                            ? 'Bunların kilidini kaldır'
                            : 'Bunların işaretini kaldır (göster)',
                        Icons.check_box_outline_blank, () {
                      setState(() => _sel.removeWhere((g) => _matches(g, ps)));
                      Navigator.pop(dc);
                    }),
                    act(
                        lock
                            ? 'Sadece bunlar açık kalsın (diğerlerini kilitle)'
                            : 'Sadece bunları göster (diğerlerini gizle)',
                        Icons.filter_alt, () {
                      setState(() {
                        _sel
                          ..clear()
                          ..addAll(_groups.where((g) => !_matches(g, ps)));
                      });
                      Navigator.pop(dc);
                    }),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dc),
              child: const Text('Vazgeç'),
            ),
          ],
        );
      }),
    );
    ctl.dispose();
  }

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

  // Kategori adına göre satır simgesi.
  IconData _iconOf(String g) {
    final n = foldTr(g);
    bool has(List<String> w) => w.any(n.contains);
    if (has(['spor', 'sport', 'futbol', 'football', 'fussball'])) {
      return Icons.sports_soccer;
    }
    if (has(['cocuk', 'kids', 'anim', 'cizgi', 'cartoon'])) return Icons.child_care;
    if (has(['belgesel', 'docu'])) return Icons.public;
    if (has(['muzik', 'music'])) return Icons.music_note;
    if (has(['haber', 'news'])) return Icons.newspaper;
    if (has(['kino', 'sinema', 'vizyon', '4k', 'yeni'])) return Icons.star;
    if (widget.kind == Kind.movie) return Icons.movie_outlined;
    if (widget.kind == Kind.series) return Icons.video_library_outlined;
    return Icons.tv;
  }

  BoxDecoration _pill([Color? border]) => BoxDecoration(
        color: kPanelColor,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: border ?? const Color(0x26FFFFFF), width: 1.3),
      );

  Widget _barBtn(IconData icon, String tip, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: IconButton(
          tooltip: tip,
          icon: Icon(icon, size: 22),
          onPressed: onTap,
          style: ButtonStyle(
            backgroundColor: const WidgetStatePropertyAll(Color(0x14FFFFFF)),
            side: WidgetStateProperty.resolveWith((st) => BorderSide(
                color: st.contains(WidgetState.focused)
                    ? kAccent
                    : const Color(0x1AFFFFFF),
                width: st.contains(WidgetState.focused) ? 2.5 : 1)),
          ),
        ),
      );

  Future<void> _save() async {
    if (widget.kind == null) {
      await app.setLocked(_sel);
    } else {
      await app.setHidden(widget.kind!, _sel);
    }
    if (mounted) Navigator.pop(context);
  }

  Widget _topBar() => Container(
        padding: const EdgeInsets.all(7),
        decoration: _pill(),
        child: Row(
          children: [
            _barBtn(Icons.chevron_left, tr('Geri'), () => Navigator.pop(context)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, color: Colors.white)),
            ),
            _barBtn(Icons.filter_alt_outlined, tr('Önek ile işaretle'),
                _prefixDialog),
            _barBtn(Icons.grid_view_rounded, tr('Tümünü işaretle'),
                () => setState(() => _sel.addAll(_groups))),
            _barBtn(Icons.visibility_off_outlined, tr('Seçimi temizle'),
                () => setState(() => _sel.clear())),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _save,
              child: const Row(children: [
                Text('Kaydet'),
                SizedBox(width: 8),
                Icon(Icons.check_circle, size: 22),
              ]),
              // Seçici üstündeyken dolu, değilken diğer düğmeler gibi sönük.
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((st) =>
                    st.contains(WidgetState.focused)
                        ? kAccent
                        : const Color(0x14FFFFFF)),
                foregroundColor: WidgetStateProperty.resolveWith((st) =>
                    st.contains(WidgetState.focused)
                        ? kOnAccent
                        : Colors.white),
                side: const WidgetStatePropertyAll(
                    BorderSide(color: Color(0x1AFFFFFF))),
              ),
            ),
          ],
        ),
      );

  Widget _row(int i) {
    final g = _groups[i];
    final on = _sel.contains(g);
    final node = _node(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListenableBuilder(
        listenable: node,
        builder: (_, __) => Container(
          decoration: _pill(node.hasFocus ? kAccent : null),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              focusNode: node,
              autofocus: i == 0,
              borderRadius: BorderRadius.circular(40),
              focusColor: const Color(0x1FFFFFFF),
              onTap: () => setState(() => on ? _sel.remove(g) : _sel.add(g)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                child: Row(
                  children: [
                    Icon(_iconOf(g), size: 24, color: Colors.white),
                    const SizedBox(width: 26),
                    Expanded(
                      child: Text(g,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, color: Colors.white)),
                    ),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: on ? kAccent : const Color(0x14FFFFFF),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0x33FFFFFF)),
                      ),
                      child: on
                          ? Icon(Icons.check, size: 20, color: kOnAccent)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            // Sağ boşluk listeye bırakıldı: kaydırma noktaları satırların
            // üstüne değil, bu boşluğa çizilir.
            padding: const EdgeInsets.fromLTRB(28, 14, 0, 0),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 28),
                  child: _topBar(),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(0, 10, 28, 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
                  decoration: _pill(),
                  child: Text(
                      '${_sel.length} / ${_groups.length} kategori işaretli',
                      style: const TextStyle(color: Colors.white70)),
                ),
                Expanded(
                  child: _groups.isEmpty
                      ? const Center(
                          child: Text('Kategori yok (liste yüklendi mi?)',
                              style: TextStyle(color: Colors.white60)))
                      : Focus(
                          canRequestFocus: false,
                          skipTraversal: true,
                          onKeyEvent: _onKey,
                          child: ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.only(right: 28),
                            itemCount: _groups.length,
                            itemBuilder: (context, i) => _row(i),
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
                          child: Text(title,
                              style: const TextStyle(fontSize: 16))),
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

// ---- Altyazı çizimi (iki oynatıcı motoru da bunu kullanır) ----------------------
// Ayar değişince anında yenilenir. Yalnızca metin altyazıları biçimlendirilebilir.
class SubtitleText extends StatelessWidget {
  final String text;
  const SubtitleText(this.text, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (text.isEmpty) return const SizedBox.shrink();
          return LayoutBuilder(builder: (context, box) {
            final size = const {
                  'small': 16.0,
                  'medium': 22.0,
                  'large': 30.0,
                  'xlarge': 40.0
                }[app.s('sub_size', 'medium')] ??
                22.0;
            final color = const {
                  'white': Colors.white,
                  'yellow': Color(0xFFFFEB3B),
                  'green': Color(0xFF69F0AE),
                  'cyan': Color(0xFF18FFFF)
                }[app.s('sub_color', 'white')] ??
                Colors.white;
            final style = app.s('sub_style', 'box');
            final outline = app.s('sub_outline', 'on') == 'on';
            // Küçük önizleme penceresinde yazı da küçülür.
            final k = (box.maxHeight / 540).clamp(0.5, 2.0).toDouble();
            final bottom =
                app.s('sub_pos', 'low') == 'high' ? box.maxHeight * 0.20 : 28 * k;
            return Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(24 * k, 0, 24 * k, bottom),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: style == 'box'
                        ? const Color(0x99000000)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: Text(text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: color,
                            fontSize: size * k,
                            height: 1.25,
                            fontWeight: style == 'bold'
                                ? FontWeight.w800
                                : FontWeight.w500,
                            shadows: outline
                                ? const [
                                    Shadow(offset: Offset(-1.5, -1.5)),
                                    Shadow(offset: Offset(1.5, -1.5)),
                                    Shadow(offset: Offset(-1.5, 1.5)),
                                    Shadow(offset: Offset(1.5, 1.5)),
                                  ]
                                : null)),
                  ),
                ),
              ),
            );
          });
        },
      );
}
