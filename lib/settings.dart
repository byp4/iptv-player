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
const kVsurfOpts = {
  'surface': 'SurfaceView',
  'texture': 'TextureView',
  'flutter': 'Flutter Texture (varsayılan, metin altyazı)',
};
const kUaOpts = {
  'default': 'Varsayılan',
  'vlc': 'VLC',
  'chrome': 'Chrome',
  'exo': 'ExoPlayer'
};
const kHwOpts = {
  'auto': 'Otomatik',
  'mediacodec': 'Donanım (hızlı)',
  'mediacodec-copy': 'Donanım (kopyalı)',
  'no': 'Yazılım',
};

LinearGradient get _gSel => isNeon
    ? const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF8B5CFF), Color(0xFF3B6BFF)])
    : LinearGradient(colors: [kAccent, kAccent]);
LinearGradient get _gUnsel => isNeon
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

  @override
  void dispose() {
    _tabScroll.dispose();
    for (final n in _tabNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  // İçerikte en üst satırdayken YUKARI: seçili sekmeye geç. Üstünde başka öğe varsa
  // varsayılan gezinme çalışır.
  KeyEventResult _contentKey(FocusNode wrapper, KeyEvent e) {
    if (e is KeyUpEvent || e.logicalKey != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    final f = FocusManager.instance.primaryFocus;
    if (f == null) return KeyEventResult.ignored;
    try {
      final r = f.rect;
      for (final n in wrapper.traversalDescendants) {
        if (identical(n, f) || !n.canRequestFocus) continue;
        if (n.rect.bottom <= r.top + 4) return KeyEventResult.ignored; // üstte öğe var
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
      const d = Duration(milliseconds: 180);
      final p = _tabScroll.position;
      if (i == 0) {
        _tabScroll.animateTo(p.minScrollExtent,
            duration: d, curve: Curves.easeOut);
      } else if (i == _names.length - 1) {
        _tabScroll.animateTo(p.maxScrollExtent,
            duration: d, curve: Curves.easeOut);
      } else if (tc.mounted) {
        Scrollable.ensureVisible(tc,
            alignment: 0.5, duration: d, curve: Curves.easeOut);
      }
    });
  }
  static const _names = [
    'Hesaplar', 'Profiller', 'IPTV', 'Oynatıcı', 'Dil', 'Altyazı',
    'Arayüz', 'Yapay Zeka', 'Hakkında',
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
            Icon(icon, color: isNeon ? kNeonLilac : Colors.white70),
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
                          style: TextStyle(
                              fontSize: 12.5,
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isNeon ? const Color(0x335B5BFF) : kSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isNeon ? const Color(0x887C6CFF) : kBorder),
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
        builder: (ctx, set) => AlertDialog(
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
      builder: (ctx) => AlertDialog(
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
      builder: (ctx) => AlertDialog(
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
      case 0:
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
      case 1:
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
        ];
      case 2:
        return [
          _choice(context, Icons.update, 'Liste yenileme sıklığı',
              'Liste açılışta ne zaman güncellensin', 'refresh', kRefreshOpts,
              'daily'),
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
          for (final e in [
            [Kind.live, 'Geçmiş kanalları temizle'],
            [Kind.movie, 'Geçmiş filmleri temizle'],
            [Kind.series, 'Geçmiş dizileri temizle'],
          ])
            _row(Icons.history, e[1] as String,
                onTap: () => _confirm(context, e[1] as String,
                    'Bu işlem geri alınamaz.',
                    () => app.clearRecent(e[0] as Kind))),
          _row(Icons.link, 'EPG kaynağı (XMLTV)',
              sub: app.s('epg_url').isEmpty ? 'Eklenmemiş' : app.s('epg_url'),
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
          _row(Icons.schedule, 'EPG saat farkı',
              sub: EpgService.isAuto
                  ? 'Otomatik (ŞU AN: ${_shiftLabel(EpgService.autoShiftMin)}). Rehber ileri ise geri alınır.'
                  : 'Elle ayarlandı. Rehber ileride görünüyorsa − değer ver.',
              trailing: _pill(EpgService.isAuto
                  ? 'Otomatik'
                  : _shiftLabel(EpgService.shiftMin)),
              onTap: () => _shiftDialog(context)),
        ];
      case 3:
        return [
          _choice(context, Icons.open_in_new, 'Harici oynatıcı',
              'Yayınları başka bir uygulamada aç', 'ext_player', kExtOpts,
              'internal'),
          _switchRow(
              Icons.smart_display_outlined,
              'Rehber önizlemesi',
              'Kanala basınca küçük ekranda oynat, tekrar basınca tam ekran',
              !app.b('guide_noprev'),
              () => app.setB('guide_noprev', !app.b('guide_noprev'))),
          _switchRow(
              Icons.bolt,
              'Performans modu',
              '4K ve 1080p takılmalarını azaltır',
              !app.b('perf_off'),
              () => app.setB('perf_off', !app.b('perf_off'))),
          _choice(context, Icons.speed, 'Video çözücü',
              'Görüntü bozuksa "Donanım (kopyalı)" dene', 'hwdec', kHwOpts,
              'auto'),
          _choice(context, Icons.storage, 'Tampon boyutu',
              'Otomatik: canlıda 64 MB, filmde 128 MB', 'buffer', kBufOpts,
              'auto'),
          _choice(context, Icons.tv, 'Video yüzeyi (Media3)',
              'Varsayılan Flutter Texture. Görüntü/altyazı sorunu olursa TextureView veya SurfaceView dene; sonra içeriği yeniden aç',
              'vsurf', kVsurfOpts, 'flutter'),
          _switchRow(
              Icons.blur_on,
              'Cam efekti (bulanıklık)',
              'Oynatıcı arayüzünde bulanık cam görünümü. Zayıf cihazda takılırsa kapat',
              !app.b('no_glass_blur'),
              () => app.setB('no_glass_blur', !app.b('no_glass_blur'))),
          _choice(context, Icons.public, 'User-Agent',
              'Bazı sunucular için gerekebilir', 'ua', kUaOpts, 'default'),
        ];
      case 4:
        return [
          _choice(context, Icons.language, 'Uygulama dili',
              'Menü ve etiketlerin dili', 'lang', kAppLangOpts, 'tr'),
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
          _row(Icons.auto_awesome_mosaic_outlined, 'Arayüz stili',
              sub: isNeon
                  ? 'Neon (varsayılan) • dokununca Standart olur'
                  : 'Standart (eski görünüm) • dokununca Neon olur',
              trailing: _pill(isNeon ? 'Neon' : 'Standart'),
              onTap: () => setUiStyle(!isNeon)),
          if (!isNeon)
            _row(Icons.palette_outlined, 'Tema rengi',
                sub: curTheme.name,
                trailing: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: curTheme.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white54, width: 1.5),
                  ),
                ),
                onTap: () => themePicker(context)),
          _choice(context, Icons.devices, 'Arayüz modu',
              'TV, tablet veya telefon düzenini zorla', 'device', kDeviceOpts,
              'auto'),
          _switch(Icons.schedule, 'Saati gizle', 'Üstteki saati gizle',
              'hide_clock'),
          _switch(Icons.visibility_off, 'Canlı sayfayı gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_live'),
          _switch(Icons.visibility_off, 'Film sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_movie'),
          _switch(Icons.visibility_off, 'Dizi sayfasını gizle',
              'Menüden ve ana sayfadan kaldır', 'hide_series'),
        ];
      case 7:
        return [
          _row(Icons.smart_toy_outlined, 'Model',
              sub: 'Varsayılan: gemini-flash-latest',
              trailing: _pill(app.s('gemini_model', kGeminiModel)),
              onTap: () => _textDialog(
                  context, 'Gemini modeli', 'gemini_model', kGeminiModel)),
          _row(Icons.bolt, 'Bugünkü kullanım',
              trailing: _pill(
                  '${app.s('ai_day') == '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}' ? app.s('ai_count', '0') : '0'}/50'),
              onTap: () {}),
        ];
      default:
        final mq = MediaQuery.of(context);
        final res =
            '${(mq.size.width * mq.devicePixelRatio).round()} x ${(mq.size.height * mq.devicePixelRatio).round()}';
        return [
          _row(Icons.info_outline, 'Sürüm',
              trailing: _pill(kBuildName), onTap: () {}),
          _row(Icons.inventory_2_outlined, 'Paket adı',
              sub: 'com.akincilarplayer.iptvplayer', onTap: () {}),
          _row(Icons.speed, 'Liste açılış süresi',
              sub: app.loadTiming.isEmpty
                  ? 'Henüz ölçülmedi (liste önbellekten açılınca görünür)'
                  : app.loadTiming,
              onTap: () {}),
          _row(Icons.storage, 'EPG durumu',
              sub: '${AppDb.diag()}\nEPG: ${EpgService.status.isEmpty ? '—' : EpgService.status}',
              onTap: () {}),
          _row(Icons.aspect_ratio, 'Ekran çözünürlüğü',
              trailing: _pill(res), onTap: () {}),
          _row(Icons.workspace_premium, 'Premium',
              sub: lic.premium
                  ? 'Aktif · ${lic.planTitle} · ${lic.untilLabel}'
                  : 'Deneme: ${lic.trialDaysLeft} gün kaldı · Paketleri gör',
              onTap: () => _push(context, const PremiumScreen())),
          _row(Icons.system_update, 'Güncellemeleri denetle',
              sub: 'Sürüm: $kBuildName',
              onTap: () => checkForUpdate(manual: true, context: context)),
          _row(Icons.memory, 'Cihaz MAC adresi',
              sub: 'Sağlayıcına kayıt ettirmek için dokun ve kopyala',
              trailing: _pill(app.deviceMac), onTap: () {
            Clipboard.setData(ClipboardData(text: app.deviceMac));
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('MAC adresi kopyalandı')));
          }),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              '© 2026 Akıncılar. Tüm hakları saklıdır.',
              style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                  height: 1.4),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              'Akıncılar IPTV Player, Akıncılar\'a aittir. İzinsiz kopyalanması, çoğaltılması veya dağıtılması yasaktır.',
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Ayarlar',
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            SizedBox(
              height: 70,
              child: ListView(
                controller: _tabScroll,
                scrollDirection: Axis.horizontal,
                // Dikey boşluk: odaktaki sekmenin büyümesi/çerçevesi kesilmesin.
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                children: [
                  for (int i = 0; i < _names.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Builder(builder: (tc) => FocusTile(
                        focusNode: _tabNode(i),
                        gradient: i == _tab ? _gSel : _gUnsel,
                        radius: 26,
                        onFocus: () => _tabFocused(tc, i),
                        onTap: () => setState(() => _tab = i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          child: Center(
                            child: Text(_names[i],
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: i == _tab
                                        ? kOnAccent
                                        : Colors.white)),
                          ),
                        ),
                      )),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _contentKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: _content(context),
                    ),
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
            IconButton(
              tooltip: tr('Tümünü işaretle'),
              icon: const Icon(Icons.select_all),
              onPressed: () => setState(() => _sel.addAll(_groups)),
            ),
            IconButton(
              tooltip: tr('Seçimi temizle'),
              icon: const Icon(Icons.deselect),
              onPressed: () => setState(() => _sel.clear()),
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
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                        '${_sel.length} / ${_groups.length} kategori işaretli',
                        style: const TextStyle(color: Colors.white54)),
                  ),
                  Expanded(
                    child: Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: _onKey,
                      child: ListView.builder(
                      controller: _scroll,
                      itemCount: _groups.length,
                      itemBuilder: (context, i) {
                        final g = _groups[i];
                        return CheckboxListTile(
                          focusNode: _node(i),
                          value: _sel.contains(g),
                          title: Text(g,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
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
                  ),
                ],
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

// ======================================================================
//  TEMA RENGİ SEÇİCİ  (Ayarlar > Arayüz > Tema rengi)
//  Renge dokununca tema anında uygulanır ve kaydedilir.
// ======================================================================
Future<void> themePicker(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => const _ThemePickerDialog(),
  );
}

class _ThemePickerDialog extends StatelessWidget {
  const _ThemePickerDialog();
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: kSheet,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: kAccent.withOpacity(0.25)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tema rengi',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Seçtiğin renk anında uygulanır.',
                  style: TextStyle(fontSize: 13, color: Colors.white60)),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final t in kThemes)
                  if (t.id != 'neon') _ThemeTile(t: t),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Kapat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final AppTheme t;
  const _ThemeTile({required this.t});
  @override
  Widget build(BuildContext context) {
    final sel = curTheme.id == t.id;
    final on = t.accent.computeLuminance() > 0.45 ? Colors.black : Colors.white;
    return SizedBox(
      width: 108,
      child: FocusCard(
        radius: 18,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        onTap: () => setTheme(t.id),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: t.accent,
                shape: BoxShape.circle,
                border: Border.all(
                    color: sel ? Colors.white : Colors.white24,
                    width: sel ? 3 : 1.5),
              ),
              child: sel ? Icon(Icons.check_rounded, color: on, size: 26) : null,
            ),
            const SizedBox(height: 8),
            Text(t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: sel ? FontWeight.w800 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
