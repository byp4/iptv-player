part of 'main.dart';

// Yasal metinlerin sürümü. Worker'daki LEGAL_VERSION ile aynı tut; metinler değişince artır,
// kullanıcıdan yeniden onay istenir.
const String kLegalVersion = '2026.12.20-4';

// İlk açılışta (ve belge sürümü değişince) onay ister; onaylanınca asıl uygulamayı gösterir.
class LegalGate extends StatefulWidget {
  final Widget child;
  const LegalGate({super.key, required this.child});
  @override
  State<LegalGate> createState() => _LegalGateState();
}

class _LegalGateState extends State<LegalGate> {
  bool? _ok;
  bool _terms = false;
  bool _resp = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var ok = false;
    try {
      final p = await SharedPreferences.getInstance();
      ok = p.getString('legal_ok') == kLegalVersion;
    } catch (_) {}
    if (mounted) setState(() => _ok = ok);
  }

  Future<void> _accept() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('legal_ok', kLegalVersion);
    } catch (_) {}
    if (mounted) setState(() => _ok = true);
  }

  static const Color _kText = Color(0xFFEAF1FF);

  Widget _doc(BuildContext context, String label, String page, TablerGlyph icon,
          {bool autofocus = false, double? h}) =>
      _LegalCard(
        autofocus: autofocus,
        height: h,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => LegalDocScreen(page: page))),
        child: Row(
          children: [
            TablerIcon(icon, size: 28, color: const Color(0xFFE6EEFF)),
            const SizedBox(width: 16),
            Expanded(
              child: fm.Text(label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600)),
            ),
            TablerIcon(TablerGlyphs.chevronRight,
                size: 24, color: const Color(0xFFD0DCF5)),
          ],
        ),
      );

  Widget _check(String text, bool value, VoidCallback onTap, {double? h}) =>
      _LegalCard(
        height: h,
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: value ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: value ? Colors.white : const Color(0xE6FFFFFF),
                    width: 2),
              ),
              child: value
                  ? const Icon(Icons.check_rounded,
                      size: 22, color: Color(0xFF0A2A7A))
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: fm.Text(text,
                  style: const TextStyle(
                      color: _kText, fontSize: 15.5, height: 1.3)),
            ),
          ],
        ),
      );

  // Ekran birebir tasarım görseline göre: koyu lacivert zemin (legal_bg.webp), üstte
  // parlayan kalkan ikonlu başlık, solda belgeler, sağda onaylar ve düğmeler.
  // Tek ekrana sığar, kaydırma yok: geniş ekranda iki sütun, dar ekranda tek sütun.
  // İçerik yine de sığmazsa FittedBox küçülterek sığdırır.
  @override
  Widget build(BuildContext context) {
    if (_ok == true) return widget.child;
    if (_ok == null) {
      return const Scaffold(backgroundColor: Color(0xFF020816));
    }
    String t(String tr, String en) => isEn ? en : tr;
    final can = _terms && _resp;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0x1F2E8BFF),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF2E8BFF), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x992E8BFF), blurRadius: 18),
            ],
          ),
          child: Center(
            child: TablerIcon(TablerGlyphs.shieldCheck,
                size: 32, color: const Color(0xFFD6E8FF)),
          ),
        ),
        const SizedBox(width: 16),
        Container(width: 2, height: 52, color: const Color(0x66FFFFFF)),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              fm.Text(
                t('Yasal Bilgilendirme ve Kullanıcı Sorumluluğu',
                    'Legal Notice and User Responsibility'),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              fm.Text(
                t('Bozkurt IPTV Player yalnızca bir medya oynatıcısıdır. İçerik sağlamaz.\nDevam etmeden önce aşağıdaki metinleri okuyun.',
                    'Bozkurt IPTV Player is only a media player and provides no content.\nPlease read the documents below before continuing.'),
                style: const TextStyle(
                    color: Color(0xFFA9C2F2), fontSize: 15.5, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );

    List<Widget> docs(double? h, double gap) => [
          _doc(context, t('Kullanım Koşulları', 'Terms of Use'), 'kosullar',
              TablerGlyphs.fileText,
              autofocus: true, h: h),
          SizedBox(height: gap),
          _doc(context, t('Gizlilik Politikası', 'Privacy Policy'), 'gizlilik',
              TablerGlyphs.shield,
              h: h),
          SizedBox(height: gap),
          _doc(context, t('KVKK Aydınlatma Metni', 'Data Protection Notice'),
              'kvkk', TablerGlyphs.chartBar,
              h: h),
          SizedBox(height: gap),
          _doc(
              context,
              t('Abonelik İptal ve İade Politikası',
                  'Cancellation and Refund Policy'),
              'iade',
              TablerGlyphs.scale,
              h: h),
          SizedBox(height: gap),
          _doc(
              context,
              t('Telif Hakkı ve İçerik Politikası',
                  'Copyright and Content Policy'),
              'telif',
              TablerGlyphs.mail,
              h: h),
        ];

    Widget checks(double? h, double gap) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _check(
                t('Kullanım Koşullarını ve Gizlilik Politikasını okudum ve kabul ediyorum.',
                    'I have read and accept the Terms of Use and Privacy Policy.'),
                _terms,
                () => setState(() => _terms = !_terms),
                h: h),
            SizedBox(height: gap),
            _check(
                t('Eriştiğim IPTV listelerinden, adreslerden ve içerikten sorumlu olduğumu anlıyorum.',
                    'I understand that I am responsible for the IPTV lists, URLs and content I access.'),
                _resp,
                () => setState(() => _resp = !_resp),
                h: h),
          ],
        );

    Widget decline(double? h) => _LegalCard(
          onTap: () => SystemNavigator.pop(),
          height: h,
          center: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TablerIcon(TablerGlyphs.circleX, size: 30, color: Colors.white),
              const SizedBox(width: 12),
              Flexible(
                child: fm.Text(t('Reddet ve Çık', 'Decline and Exit'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        );
    Widget accept(double? h) => Opacity(
          opacity: can ? 1 : 0.55,
          child: _LegalCard(
            onTap: can ? _accept : null,
            height: h,
            center: true,
            primary: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TablerIcon(TablerGlyphs.circleCheck,
                    size: 30, color: Colors.white),
                const SizedBox(width: 12),
                Flexible(
                  child: fm.Text(t('Kabul Et ve Devam Et', 'Accept and Continue'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        );

    return Scaffold(
      backgroundColor: const Color(0xFF020816),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const RepaintBoundary(
            child: Image(
              image: ResizeImage(AssetImage('assets/Gen/legal_bg.webp'),
                  width: 1280),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: _legalBgFallback,
            ),
          ),
          SafeArea(
            child: LayoutBuilder(builder: (context, c) {
              final wide = c.maxWidth >= 720;
              final maxW = c.maxWidth > 1100 ? 1100.0 : c.maxWidth;
              final w = maxW - 56;
              final Widget body = wide
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: 26),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 47,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: docs(64, 7.5),
                              ),
                            ),
                            const SizedBox(width: 30),
                            Expanded(
                              flex: 54,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  checks(84, 8),
                                  const SizedBox(height: 12),
                                  accept(76),
                                  const SizedBox(height: 10),
                                  decline(76),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        const SizedBox(height: 16),
                        ...docs(null, 8),
                        const SizedBox(height: 10),
                        checks(null, 8),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(flex: 2, child: decline(null)),
                            const SizedBox(width: 12),
                            Expanded(flex: 3, child: accept(null)),
                          ],
                        ),
                      ],
                    );
              return Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(width: w, child: body),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

Widget _legalBgFallback(BuildContext c, Object e, StackTrace? s) =>
    const ColoredBox(color: Color(0xFF041033));

// Onay ekranı kartı (tasarım görseli): koyu mavi yarı saydam cam, ince mavi kenarlık;
// odakta parlak camgöbeği çerçeve + dış parıltı. `primary` = parlak mavi "Kabul Et".
// Parıltı yalnızca odaktaki kartta ve Kabul düğmesinde çizilir (sabit, animasyonsuz).
class _LegalCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final bool center;
  final bool primary;
  final double? height;
  const _LegalCard({
    required this.child,
    required this.onTap,
    this.autofocus = false,
    this.center = false,
    this.primary = false,
    this.height,
  });
  @override
  State<_LegalCard> createState() => _LegalCardState();
}

class _LegalCardState extends State<_LegalCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    const r = 18.0;
    final p = widget.primary;
    final f = _f;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: p ? Alignment.centerLeft : Alignment.topCenter,
          end: p ? Alignment.centerRight : Alignment.bottomCenter,
          colors: p
              ? const [Color(0xFF1B5BFF), Color(0xFF2E9BFF)]
              : const [Color(0x9418409A), Color(0x940A2161)],
        ),
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
            color: f
                ? const Color(0xFF63D0FF)
                : (p ? const Color(0xFF8CCBFF) : const Color(0x7A5B8CFF)),
            width: f ? 2.5 : 1.3),
        boxShadow: (f || p)
            ? [
                BoxShadow(
                    color: f ? const Color(0x992EB4FF) : const Color(0x802E8CFF),
                    blurRadius: f ? 26 : 22,
                    spreadRadius: f ? 1 : 0),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(r),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.height ?? 56),
            child: SizedBox(
              height: widget.height,
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: 20, vertical: widget.height == null ? 12 : 0),
                child: Align(
                  alignment:
                      widget.center ? Alignment.center : Alignment.centerLeft,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Onay ekranı kartı: düz yarı saydam dolgu + ince kenarlık, odakta beyaz çerçeve.
// Blur/gölge yok (zayıf TV kutularında akıcı kalsın diye cam temasıyla aynı ilke).
class _GateCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool autofocus;
  final bool center;
  final bool dense;
  final Color fill;
  const _GateCard({
    required this.child,
    required this.onTap,
    this.autofocus = false,
    this.center = false,
    this.dense = false,
    this.fill = const Color(0xB31E293B),
  });
  @override
  State<_GateCard> createState() => _GateCardState();
}

class _GateCardState extends State<_GateCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final r = widget.dense ? 14.0 : 18.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.fill,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(
            color: _f ? Colors.white : const Color(0x33FFFFFF),
            width: _f ? 3 : 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(r),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
                horizontal: widget.dense ? 14 : 18,
                vertical: widget.dense ? 10 : 16),
            child: widget.center ? Center(child: widget.child) : widget.child,
          ),
        ),
      ),
    );
  }
}

// Ayarlar → Hakkında → Yasal bilgiler: tüm yasal metinlerin listesi. Metinlerin hepsi
// uygulamanın içinde (LegalDocScreen) açılır; hiçbir dış adrese yönlendirme yapılmaz.
class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key});
  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  final ScrollController _sc = ScrollController();

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  Widget _head(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
        child: fm.Text(text,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
      );

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap,
          {bool top = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: const Color(0xFF15171F),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            // İlk karta odak gelince listenin en üstüne dön: "Koşullar ve Politikalar"
            // başlığı yarım/gizli kalmasın.
            onFocusChange: (f) {
              if (f && top && _sc.hasClients) {
                _sc.animateTo(0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(icon, color: Colors.white, size: 26),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        fm.Text(title,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        fm.Text(sub,
                            style: const TextStyle(
                                color: Colors.white60, fontSize: 13)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white54),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    String t(String tr, String en) => isEn ? en : tr;
    void web(String page) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => LegalDocScreen(page: page)));
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0D14),
        foregroundColor: Colors.white,
        title: fm.Text(t('Yasal Metinler', 'Legal')),
      ),
      body: ListView(
        controller: _sc,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _head(t('Koşullar ve Politikalar', 'Terms and Policies')),
          _tile(Icons.description, t('Kullanım Koşulları', 'Terms of Use'),
              t('Kullanıcı ve lisans sözleşmesi', 'User and license agreement'),
              () => web('kosullar'), top: true),
          _tile(Icons.privacy_tip, t('Gizlilik Politikası', 'Privacy Policy'),
              t('Verilerinizin nasıl işlendiği', 'How your data is processed'),
              () => web('gizlilik')),
          _tile(Icons.badge, t('KVKK Aydınlatma Metni', 'Data Protection Notice'),
              t('Kişisel verileriniz ve haklarınız', 'Your personal data and rights'),
              () => web('kvkk')),
          _tile(
              Icons.credit_card,
              t('Abonelik İptal ve İade Politikası',
                  'Cancellation and Refund Policy'),
              t('Premium iptali ve iade koşulları', 'Premium cancellation and refunds'),
              () => web('iade')),
          _tile(
              Icons.delete_outline,
              t('Hesap ve Veri Silme Politikası', 'Account and Data Deletion'),
              t('Cihaz kaydınızı ve verilerinizi silme', 'Delete your device record and data'),
              () => web('silme')),
          _tile(
              Icons.copyright,
              t('Telif Hakkı ve İçerik Politikası', 'Copyright and Content Policy'),
              t('İçerik kuralları ve telif bildirimi', 'Content rules and copyright notices'),
              () => web('telif')),
          _head(t('Lisanslar ve Kaynaklar', 'Licenses and Sources')),
          _tile(Icons.image_outlined, t('Görsel Kaynakları', 'Image Sources'),
              t('Afişler TMDB ve Cinemeta kaynaklıdır', 'Posters come from TMDB and Cinemeta'),
              () => web('gorseller')),
          _tile(
              Icons.link,
              t('Harici Kaynaklar', 'External Sources'),
              t('Üçüncü taraf hizmetler ve bağlantılar', 'Third-party services and links'),
              () => web('kaynaklar')),
          _tile(
              Icons.inventory_2_outlined,
              t('Açık Kaynak Lisansları', 'Open Source Licenses'),
              t('Bileşenler ve tam lisans metinleri', 'Components and full license texts'),
              () => showLicensePage(context: context)),
        ],
      ),
    );
  }
}


// ======================================================================
//  YASAL METİNLER (uygulama içinde)
//  Satır başı "# " = alt başlık. Metinler değişince kLegalVersion'ı artır.
// ======================================================================
class _LegalDoc {
  final String titleTr, titleEn, bodyTr, bodyEn;
  const _LegalDoc(this.titleTr, this.titleEn, this.bodyTr, this.bodyEn);
}

const Map<String, _LegalDoc> _kLegalDocs = {
  'kosullar': _LegalDoc(
    'Kullanım Koşulları',
    'Terms of Use',
    r'''BOZKURT IPTV PLAYER KULLANIM KOŞULLARI VE SON KULLANICI LİSANS SÖZLEŞMESİ

Sürüm: 2026.12.20-4
Son güncelleme ve yürürlük tarihi: 20 Aralık 2026
İşletmeci ve geliştirici: Tolga Vural, Küçükçekmece / İstanbul
Destek ve telif bildirimleri: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX

# 1. Sözleşmenin kabulü ve kapsamı
Bu Kullanım Koşulları ve Son Kullanıcı Lisans Sözleşmesi (“Koşullar”), Bozkurt IPTV Player uygulamasının (“Uygulama”) Android TV, Android telefon ve Android tablet sürümlerinin ve buna bağlı deneme, Premium ve destek hizmetlerinin (birlikte “Hizmet”) kullanımını düzenler.

Gizlilik Politikası, KVKK Aydınlatma Metni, Abonelik İptal ve İade Politikası, Hesap ve Veri Silme Politikası ile Telif Hakkı ve İçerik Politikası bu Koşulların tamamlayıcı parçasıdır. Bu belgelerin tamamı Uygulama içinde Ayarlar → Yasal bilgiler bölümünde yayımlanır.

Uygulamanın onay ekranında bu Koşulları onayladığınızda bu Koşulları okuduğunuzu, anladığınızı ve kabul ettiğinizi beyan edersiniz. Onay, kabul ettiğiniz belge sürümüyle birlikte cihazınızda saklanır. Koşulları kabul etmiyorsanız Uygulamaya kaynak eklememeli ve Hizmeti kullanmamalısınız.

Uygulamanın özellikleri cihaz türüne ve işletim sistemi sürümüne göre farklılık gösterebilir. Bu Koşullar yalnızca ilgili cihazda fiilen sunulan özelliklere uygulanır.

# 2. Uygulamanın niteliği ve içerik sağlamama ilkesi
Bozkurt IPTV Player yalnızca bağımsız bir medya oynatıcısı ve liste yönetim aracıdır. Uygulama boş olarak sunulur; kullanıcı kendi kaynağını eklemeden oynatılabilir bir içerik kataloğu oluşturmaz.

Bozkurt IPTV Player:
- televizyon kanalı, canlı yayın, radyo, film, dizi, video, ses veya başka bir oynatılabilir içerik sağlamaz, barındırmaz, yayınlamaz ve dağıtmaz;
- IPTV aboneliği, yayın paketi, M3U listesi, Xtream veya Stalker hesabı, portal, sunucu adresi, kullanıcı adı, parola ya da aktivasyon kodu satmaz, kiralamaz, hediye etmez veya dağıtmaz;
- hazır oynatma listesi, gizli katalog veya ortak içerik kütüphanesi bulundurmaz;
- üçüncü taraf IPTV ya da içerik sağlayıcılarını listelemez, önermez, onaylamaz, tanıtmaz, bunlara satış veya referans bağlantısı sunmaz ve bunlarla ortaklık, bayilik ya da komisyon ilişkisi kurmaz;
- kullanıcı adına içerik lisansı edinmez ve kullanıcının kaynağındaki içerik üzerinde hak iddia etmez;
- kullanıcının özel listesini veya kaynak bilgilerini başka kullanıcılara açmaz.

Ana ekrandaki raflar, kategoriler ve öne çıkan alanlar yalnızca kullanıcının kendi kaynağındaki kayıtların cihaz üzerinde düzenlenmiş görünümüdür. Premium satın alma yalnızca yazılım özelliklerini açar; kanal, içerik veya üçüncü taraf yayın aboneliği içermez. Premium satışının Telegram üzerinden yapılması, işletmecinin IPTV veya içerik sattığı anlamına gelmez.

# 3. Teknik çalışma modeli
Kullanıcının seçtiği medya, kullanıcının eklediği üçüncü taraf kaynaktan doğrudan kullanıcının cihazına iletilir. Bozkurt IPTV Player sunucuları oynatılabilir medya akışını barındırmaz, vekil sunucu (proxy) üzerinden geçirmez, dönüştürmez, önbelleğe almaz, yeniden yayınlamaz veya başka kullanıcılara dağıtmaz.

Uygulamayı kullanmak için üyelik veya hesap açmanız gerekmez. Listeleriniz, IPTV hesap bilgileriniz, profilleriniz, favorileriniz, izleme geçmişiniz ve ayarlarınız yalnızca cihazınızda tutulur; cihazlar arasında eşitlenmez.

Bozkurt IPTV Player sunucusuyla şu amaçlarla bağlantı kurulur: deneme ve Premium durumunun doğrulanması, film/dizi bilgisi ve yapay zekâ isteklerinin iletilmesi ve güncelleme denetimi. Hangi verilerin işlendiği Gizlilik Politikası ile KVKK Aydınlatma Metninde açıklanır.

Hiçbir iletim veya saklama yöntemi mutlak güvenlik sağlamaz.

# 4. Kullanıcıya verilen uygulama lisansı
Bu Koşullara uymanız şartıyla size; Bozkurt IPTV Player’ı sahibi olduğunuz veya hukuken kontrol ettiğiniz desteklenen cihazlarda kişisel ve ticari olmayan amaçla kullanmanız için sınırlı, münhasır olmayan, devredilemez, alt lisans verilemez ve geri alınabilir bir kullanım hakkı tanınır. Uygulama satılmaz; yalnızca kullanım hakkı verilir. Bu Koşullarla açıkça tanınanlar dışındaki tüm haklar işletmecide kalır.

Bozkurt IPTV Player’ı otel, restoran, işyeri, eğlence mekânı veya başka bir kamusal ya da ticari gösterim ortamında kullanmak bireysel lisansın ve Premium planın kapsamında değildir. Böyle bir kullanım için hem yazılım bakımından işletmecinin yazılı izninin hem de oynatılan içerik bakımından yayın, temsil ve umuma iletim haklarının ayrıca alınması gerekir.

Uygulamadaki açık kaynak bileşenler bakımından ilgili açık kaynak lisansları öncelikle uygulanır. Bu Koşullar, o lisansların kullanıcıya tanıdığı hakları daraltmaz.

# 5. Yaş sınırı
Premium satın almak ve satın alma/destek yazışması yapmak için 18 yaşını doldurmuş olmanız veya bulunduğunuz ülkede reşit sayılmanız gerekir. Reşit olmayanlar Uygulamayı yalnızca veli veya vasisinin izni ve gözetimiyle, yetişkinin yönettiği cihaz ve profiller üzerinden kullanabilir. Uygulama çocuklara yönelik değildir.

# 6. Deneme ve Premium
Uygulama, ilk kullanımdan itibaren bir deneme süresi sunar. Deneme süresi ve kalan gün Uygulamada gösterilir. Deneme süresi bittiğinde Premium yoksa Uygulama kilitlenir ve Premium ekranı gösterilir.

Premium; aylık, yıllık veya tek seferlik ödemeyle “ömür boyu” plan olarak sunulabilir. Fiyatlar ve paketler Uygulamadaki Premium ekranında gösterilir. Ömür boyu plan, Bozkurt IPTV Player’ın sunulmaya devam ettiği süre boyunca geçerli olan tek seferlik bir yazılım lisansıdır.

Deneme ve Premium hakkı, hesaba değil cihaza tanımlanır. Cihaz, Android kimliğinden türetilen bir tanımlayıcıyla (Premium ekranında ve satın alma mesajında “cihaz kimliği” olarak görünür) tanınır. Uygulamayı silip yeniden yüklemek veya “Tüm verileri sil” seçeneğini kullanmak deneme süresini sıfırlamaz. Premium hakkı yalnızca satın alma sırasında bildirilen cihaz için geçerlidir; başka bir cihaza aktarılması için işletmeciyle iletişime geçilmelidir.

Premium satın alma, Uygulamada Telegram üzerinden yapılır; Uygulama içinde kart bilgisi alınmaz. Ödeme sonrası aktivasyon birkaç dakika sürebilir. Aktivasyon yapılmazsa veya hatalı ödeme yapılırsa Abonelik İptal ve İade Politikası uygulanır.

Premium durumu, Uygulama tarafından düzenli olarak sunucuyla doğrulanır. Sunucuyla en son başarılı doğrulamadan sonra internet bağlantısı yoksa Premium sınırlı bir süre (şu an 7 gün) çevrimdışı çalışır; bu süre dolarsa internete bağlanıp yeniden doğrulama yapmanız gerekir.

Premium kapsamındaki özellikler zaman içinde geliştirilebilir veya değiştirilebilir. Ödemesi yapılmış bir dönem içinde Premium’un temel niteliğini ortadan kaldıran bir değişiklik yapılması hâlinde kullanıcının emredici tüketici hakları saklıdır. İptal, iade ve diğer ayrıntılar Abonelik İptal ve İade Politikasında açıklanır.

# 7. Kullanıcı kaynakları ve hukuka uygun kullanım
Uygulamaya hangi kaynağın ekleneceğine ve hangi içeriğin oynatılacağına yalnızca kullanıcı karar verir. Kullanıcı, onay ekranındaki beyanı ayrıca işaretleyerek ve Uygulamaya kaynak ekleyerek:
- eklediği kaynağa erişmek için gerekli abonelik, lisans ve izne sahip olduğunu;
- kaynağı ve içeriği kullanımının telif, bağlantılı hak, marka, yayın hakkı, sözleşme, bölgesel erişim veya başka bir üçüncü taraf hakkını ihlal etmediğini;
- başka bir kişiye ait kullanıcı adı, parola, liste, portal veya MAC kaydı ya da aboneliği izinsiz kullanmadığını;
- kaynak sağlayıcının kullanım koşullarına ve yürürlükteki hukuka uyacağını;
- gerektiğinde kullanım yetkisini gösteren makul belgeleri sunacağını
beyan ve taahhüt eder.

Bir adresin Uygulama tarafından teknik olarak oynatılabilmesi, kaynağın hukuka uygun olduğunun Bozkurt IPTV Player tarafından doğrulandığı veya onaylandığı anlamına gelmez. İzleme hakkı; kaydetme, çoğaltma, paylaşma, yeniden yayınlama, kamusal alanda gösterme veya ticari kullanım hakkı anlamına gelmez. Eklenen kaynakların içeriği, hukuka uygunluğu ve kullanımından doğan hukuki, mali ve cezai sonuçlar kullanıcıya aittir.

Uygulama DRM’yi, yayın şifresini, ödeme duvarını, bölgesel kilidi veya başka bir erişim kontrolünü aşmaz.

# 8. Profiller, PIN ve ebeveyn denetimi
Uygulama; profil oluşturma, profil PIN’i, çocuk modu, kategori gizleme ve kategori kilitleme gibi araçlar sunar. Çocuk profili, cihazı yöneten yetişkinin kendi cihazında yönettiği bir görüntüleme profilidir. Cihaz sahibi; çocuk profilini ve PIN’leri yönetmekten, eklediği kaynağın yaşa uygunluğunu ve içerik sınıflandırmasını kontrol etmekten sorumludur.

Kategori gizleme, yetişkin içeriği gizleme ve PIN gibi araçlar yardımcı teknik özelliklerdir; kusursuz içerik sınıflandırması sağladıkları veya ebeveyn gözetiminin yerine geçtikleri garanti edilmez. İçerik bilgisi kullanıcının kaynağından geldiğinden yanlış ya da eksik sınıflandırma bulunabilir.

PIN’ler yalnızca cihazınızda geri çevrilemez özet olarak tutulur. PIN’inizi unutursanız Bozkurt IPTV Player tarafından geri getirilemez; Ayarlar → “Tüm verileri sil” ile Uygulama sıfırlanabilir ve bu durumda profilleriniz ile listeleriniz silinir.

# 9. Cihazdaki veriler
Listeleriniz, IPTV hesap bilgileriniz, profilleriniz, favorileriniz, izleme geçmişiniz ve ayarlarınız yalnızca cihazınızdadır. Uygulama silindiğinde veya Ayarlar → “Tüm verileri sil” kullanıldığında bu veriler silinir ve Bozkurt IPTV Player tarafından geri getirilemez.

Kaynak bağlantı bilgilerinizi kendi güvenli kaydınızda da tutmalısınız. Bozkurt IPTV Player, IPTV sağlayıcınızın hesabı veya erişim bilgileri için bir yedekleme yöntemi olarak görülmemelidir. Cihazınızı ekran kilidiyle korumak sizin sorumluluğunuzdadır.

# 10. Meta veriler, görseller, yapay zekâ asistanı, fragmanlar ve üçüncü taraf hizmetler
Kanal adları ve logoları, program rehberi (EPG), film ve dizi kayıtları esas olarak kullanıcının kendi kaynağından gelir. Kaynakta afiş, kapak, özet, oyuncu veya künye bilgisi eksik olduğunda Uygulama bu bilgileri TMDB (Bozkurt IPTV Player sunucusu üzerinden) ve Cinemeta (doğrudan cihazdan) hizmetlerinden isteyebilir. Bu hizmetler oynatılabilir medya sağlamaz. Bu ürün TMDB API’sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.

Yapay zekâ asistanı (Google Gemini), arama ve öneri yapmanıza yardımcı olur; yazdığınız metin ve öneri/puan üretimi için listenizdeki aday içerik adları ilgili hizmete iletilir. Kendi Gemini anahtarınızı girerseniz istekler doğrudan Google’a gider ve Google’ın şartlarına tabidir. Yapay zekâ çıktıları hatalı veya eksik olabilir; hukuki, tıbbi veya benzeri bir tavsiye değildir, içerik veya kaynak hakkında hukuka uygunluk onayı anlamına da gelmez.

Kaynağınız bir fragman bağlantısı bildiriyorsa veya fragman düğmesine basarsanız fragman, YouTube üzerinden cihazınızdaki YouTube uygulamasında ya da tarayıcıda açılır; bu durumda YouTube Hizmet Şartları ve Google Gizlilik Politikası geçerlidir.

Üçüncü taraf hizmetlerin kullanılabilirliği, doğruluğu ve devamlılığı garanti edilmez. İlgili eser, kişi, logo, afiş ve marka hakları sahiplerine aittir. Gerekli kaynak ve lisans bildirimleri Uygulamanın Görsel Kaynakları ve Açık Kaynak Lisansları bölümlerinde sunulur.

# 11. Program rehberi (EPG) ve arka planda güncelleme
EPG; kaynağınızın sağladığı veya sizin eklediğiniz XMLTV adresinden indirilir. EPG adresi ve içeriği kullanıcının sorumluluğundadır. “EPG arka planda güncelleme” özelliği yalnızca siz açtığınızda çalışır ve Uygulama kapalıyken işletim sisteminin zamanlayıcısıyla EPG’yi yeniler; istediğiniz zaman Ayarlar’dan kapatabilirsiniz. Bu özellik veri kotanızı kullanır.

# 12. Telefondan liste yükleme (QR)
“Telefondan liste yükle (QR)” özelliği kullanıldığında cihazda geçici bir yerel web sunucusu açılır ve aynı Wi-Fi ağındaki telefonunuzdan liste ve hesap bilgisi göndermenize izin verir. Erişim rastgele üretilen bir bağlantı jetonuyla yapılır ve ilgili ekran kapatıldığında sunucu durur. Bu yerel bağlantı şifrelenmemiştir (HTTP); özelliği yalnızca güvendiğiniz bir ağda kullanmalı ve QR kodunu veya bağlantıyı başkalarıyla paylaşmamalısınız.

# 13. Güvenlik ve değiştirilmiş kopyalar
Uygulama, yetkisiz değiştirilmiş kopyaları ve Premium/deneme kontrollerinin atlatılmasını tespit etmek için cihaz üzerinde bütünlük ve ortam kontrolleri yapabilir. Bu kontroller kişisel verilerinizi sunucuya göndermez. Değiştirilmiş veya güvenliği tehlikeye atılmış bir kopya tespit edilirse Uygulama çalışmayı durdurabilir; bu durumda orijinal Uygulamayı yüklemeniz gerekir.

# 14. Yasaklanan kullanımlar
Aşağıdaki kullanımlar yasaktır:
- korsan IPTV satışı, yasa dışı yayın paketi, liste ticareti, yeniden yayın, restream, relay veya proxy hizmeti sunmak;
- telif, marka, kişilik, gizlilik veya yayın haklarını ihlal eden içeriğe yetkisiz erişmek, içeriği çoğaltmak, paylaşmak ya da dağıtmak;
- DRM, şifreleme, coğrafi kısıtlama, ödeme duvarı, bağlantı/cihaz sınırı veya başka bir teknik korumayı aşmak;
- Uygulamaya veya sunuculara yetkisiz erişmek, güvenlik açığını kötüye kullanmak, zararlı kod göndermek, otomatik araçlarla aşırı istek oluşturmak;
- deneme, Premium veya lisans doğrulama kontrollerini atlatmak (imza doğrulamasını, cihaz kimliğini veya sunucu yanıtlarını değiştirmek dâhil); başkasının kimliğine bürünmek;
- Premium hakkını satmak, kiralamak veya yetkisiz kişilerle paylaşmak;
- Uygulamayı kiralamak, satmak, alt lisanslamak veya ücretli ya da ücretsiz bir hizmetin parçası olarak başkalarına sunmak;
- Uygulamayı tersine mühendislikle çözmek, kaynak koda dönüştürmek, değiştirmek veya türev çalışma üretmek;
- Uygulamadaki telif, marka, lisans veya kaynak bildirimlerini kaldırmak, gizlemek ya da değiştirmek;
- Bozkurt IPTV Player adını, logosunu veya arayüzünü yanıltıcı biçimde kopyalamak ya da Uygulamanın resmî yayın sağlayıcısı veya IPTV satıcısı olduğu izlenimini vermek;
- yürürlükteki hukuka aykırı başka bir amaçla Hizmeti kullanmak.

Tersine mühendislik ve değiştirmeye ilişkin sınırlamalar; yürürlükteki hukukun zorunlu olarak izin verdiği durumlar ile açık kaynak lisanslarının tanıdığı hakları ortadan kaldırmaz.

# 15. Telif bildirimleri ve lisansın askıya alınması
Telif bildirimleri akincilartechnology@gmail.com adresine, Telif Hakkı ve İçerik Politikasında belirtilen bilgilerle gönderilmelidir.

Bozkurt IPTV Player; doğrulanabilir bir hak ihlali, ciddi bir güvenlik riski veya bu Koşulların ağır ya da tekrarlanan ihlali hâlinde kullanıcıyı uyarabilir, belge isteyebilir veya ilgili cihazın deneme/Premium lisansını askıya alabilir ya da sonlandırabilir.

Askıya alma yalnızca Bozkurt IPTV Player’ın kontrolündeki lisans doğrulamasını durdurur. Üçüncü taraf yayın sunucusundaki içeriği internetten silmez ve cihazda daha önce bulunan yerel kaynağın oynatılmasını teknik olarak her durumda sona erdiremez. Askıya alınan kullanıcı akincilartechnology@gmail.com adresinden itiraz edebilir.

# 16. Fikrî mülkiyet ve açık kaynak yazılımlar
Tolga Vural tarafından oluşturulan Bozkurt IPTV Player kaynak kodu, özgün arayüzü, logosu ve metinleri üzerindeki haklar işletmeciye aittir. Üçüncü taraf eserler, markalar, sistem unsurları ve açık kaynak yazılımlar bu sahiplik beyanının dışındadır.

Uygulama; Android’in Media3 (ExoPlayer) oynatıcısını ve yedek oynatma motoru olarak LGPL lisanslı libmpv/FFmpeg bileşenlerini, ayrıca diğer açık kaynak kitaplıkları kullanır. Bileşenlerin adları, sürümleri, bildirimleri ve tam lisans metinleri Uygulamadaki Açık Kaynak Lisansları bölümünde çevrimdışı okunabilir. Android, Google, Gemini, Google Cast, YouTube, TMDB, Cinemeta, Stremio, Telegram, VLC ve diğer üçüncü taraf adları ilgili sahiplerinin markalarıdır; anılmaları ortaklık ya da onay anlamına gelmez.

# 17. Geri bildirim
Hizmete ilişkin öneri ve geri bildirimleriniz, size bir ücret ödenmesi veya Bozkurt IPTV Player için bir yükümlülük doğması gerekmeksizin Hizmetin geliştirilmesi amacıyla kullanılabilir.

# 18. Hizmetin kullanılabilirliği, güncellemeler ve üçüncü taraflar
Bozkurt IPTV Player’ın güvenliğini ve uyumluluğunu korumak için güncelleme gerekebilir. Uygulama, güncelleme denetimi yapar ve yeni sürüm varsa Uygulama içinden indirilip kurulmasını önerebilir; güvenlik veya uyumluluk nedeniyle bazı sürümler zorunlu güncelleme gerektirebilir. Güncellemeler yalnızca sizin onayınızla kurulur. Eski işletim sistemi, ağ koşulları, kaynak sunucudaki değişiklik, kodek desteği veya üçüncü taraf hizmet kesintisi nedeniyle bazı özellikler çalışmayabilir.

Bozkurt IPTV Player, kullanıcının üçüncü taraf IPTV sağlayıcısının içeriği, güvenliği, yasallığı, performansı, kesintisi veya hesabı üzerinde kontrol sahibi değildir. Üçüncü taraf hizmet ve cihazlar kendi sözleşme ve gizlilik kurallarına tabidir.

Bozkurt IPTV Player, Hizmetin tamamını veya bir bölümünü makul bir süre önce bildirerek sona erdirebilir; ödenmiş Premium hakları bakımından emredici tüketici hakları saklıdır. Doğal afet, salgın, savaş, siber saldırı, altyapı veya enerji kesintisi, yetkili makam kararı ya da hizmet sağlayıcı kesintisi gibi makul kontrol dışındaki olaylar nedeniyle yükümlülüklerin yerine getirilememesinden işletmeci sorumlu tutulamaz.

# 19. Garanti ve sorumluluğun sınırları
Hizmet, yürürlükteki emredici tüketici hakları saklı kalmak üzere “olduğu gibi” ve mevcut hâliyle sunulur. İşletmeci; üçüncü taraf kaynağın kesintisiz çalışacağını, her biçimin oynatılacağını, EPG veya görsel bilgilerinin doğru olacağını ya da yapay zekâ çıktılarının doğru olacağını garanti etmez.

İşletmecinin makul kontrolü dışındaki kaynak kesintisi, internet bağlantısı, cihaz arızası, üçüncü taraf içerik veya kullanıcının hukuka aykırı işlemi nedeniyle doğan sonuçlardan işletmeci sorumlu tutulamaz. Yürürlükteki hukukun izin verdiği ölçüde işletmeci dolaylı zararlardan, kâr, veri, itibar veya kullanım kaybından sorumlu değildir. İşletmecinin bu Koşullardan doğan toplam sorumluluğu, talebin doğduğu tarihten önceki on iki ay içinde Premium için ödediğiniz bedelle sınırlıdır.

Bu sınırlamalar; kasıt veya ağır kusurdan, can kaybı ya da bedensel zarardan, kişisel verilerin korunmasına ilişkin yükümlülüklerden ve bulunduğunuz ülkenin emredici tüketici mevzuatından doğan sorumluluğu ortadan kaldırmaz veya sınırlamaz.

# 20. Tazminat
Bu Koşullara aykırı kullanımınız veya eklediğiniz kaynaklar ile oynattığınız içerik nedeniyle üçüncü kişilerin işletmeciye yönelttiği talep, dava ve bunlara bağlı makul masraflardan (makul avukatlık ücretleri dâhil) kusurunuz oranında sorumlu olduğunuzu ve bu zararları gidereceğinizi kabul edersiniz. Bu hüküm, tüketici olarak sahip olduğunuz emredici hakları sınırlamaz.

# 21. Sözleşmenin sona ermesi ve veri silme
Kullanıcı, Uygulamayı cihazından kaldırarak veya Ayarlar → “Tüm verileri sil” seçeneğini kullanarak cihazındaki verileri silebilir ve kullanımını her zaman sona erdirebilir. Lisans sunucusundaki cihaz kaydının silinmesi için akincilartechnology@gmail.com adresine başvurulabilir; ayrıntılar Hesap ve Veri Silme Politikasında açıklanır. Cihaz kaydı silinirse deneme ve Premium hakkınız sona erebilir.

Bozkurt IPTV Player, Koşulların ağır veya tekrarlanan ihlalinde lisansı sona erdirebilir. Fikrî mülkiyet, ödeme, sorumluluk, tazminat, uyuşmazlık ve hukuken saklanması gereken kayıtlarla ilgili hükümler nitelikleri gereği yürürlükte kalır.

# 22. Koşulların değiştirilmesi
Bu Koşullar; mevzuat veya Hizmetin teknik yapısı değiştiğinde güncellenebilir. Önemli değişiklikler yürürlüğe girmeden önce Uygulama içinde bildirilir. Kabul gerektiren değişikliklerde güncel metin Uygulamada size yeniden sunulur ve yeni sürümü kabul etmeden Uygulamayı kullanmaya devam edemezsiniz. Kabul etmezseniz Uygulamayı kullanmayı bırakabilirsiniz.

# 23. Uygulanacak hukuk ve uyuşmazlıkların çözümü
Bu Koşullar Türkiye Cumhuriyeti hukukuna tabidir. Türkiye’de tüketici sıfatıyla hareket eden kullanıcılar, 6502 sayılı Tüketicinin Korunması Hakkında Kanun kapsamında parasal sınırlar dâhilinde Tüketici Hakem Heyetlerine, bu sınırların üzerinde Tüketici Mahkemelerine başvurabilir. Tüketici sıfatı taşımayan kullanıcılarla doğan uyuşmazlıklarda İstanbul mahkemeleri ve icra daireleri yetkilidir.

Bu hukuk seçimi, mutat meskeninizin bulunduğu ülkenin vazgeçilemez tüketici, veri koruma veya fikrî mülkiyet hükümlerinden yararlanma hakkınızı ortadan kaldırmaz.

# 24. Genel hükümler
- Bölünebilirlik: Bu Koşulların herhangi bir hükmü geçersiz veya uygulanamaz sayılırsa, diğer hükümler geçerliliğini korur.
- Feragat: İşletmecinin bir hakkını kullanmaması veya geç kullanması, o haktan feragat ettiği anlamına gelmez.
- Üçüncü taraf sözleşmeleri: Uygulamayı kullanırken internet servis sağlayıcınızın ve IPTV kaynak sağlayıcınızın sözleşme koşulları gibi ilgili üçüncü taraf sözleşmelerine uymanız gerekir.
- Bütünlük: Bu Koşullar ve tamamlayıcı belgeler, Hizmete ilişkin taraflar arasındaki anlaşmanın tamamını oluşturur.

# 25. İletişim
İşletmeci ve geliştirici: Tolga Vural, Küçükçekmece / İstanbul
Destek, KVKK ve telif bildirimleri: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX

© 2026 Tolga Vural / Bozkurt IPTV Player. Üçüncü taraf hakları ve açık kaynak lisansları saklıdır.''',
    r'''BOZKURT IPTV PLAYER TERMS OF USE AND END USER LICENSE AGREEMENT

Version: 2026.12.20-4
Last updated and effective: 20 December 2026
Operator and developer: Tolga Vural, Küçükçekmece / Istanbul
Support and copyright notices: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX

# 1. Acceptance and scope
These Terms of Use and End User License Agreement (“Terms”) govern the use of the Android TV, Android phone and Android tablet versions of the Bozkurt IPTV Player application (the “App”) and the related trial, Premium and support services (together, the “Service”).

The Privacy Policy, Data Protection Notice (KVKK), Cancellation and Refund Policy, Account and Data Deletion Policy and Copyright and Content Policy form part of these Terms. All of these documents are published inside the App under Settings → Legal.

By confirming these Terms on the App’s acceptance screen, you declare that you have read, understood and accepted them. Your acceptance is stored on your device together with the document version you accepted. If you do not accept these Terms, you must not add sources to the App or use the Service.

The App’s features may differ by device type and operating system version. These Terms apply only to features actually offered on the relevant device.

# 2. Nature of the App and no-content principle
Bozkurt IPTV Player is only an independent media player and list management tool. The App is delivered empty; it does not create a playable content catalog until the user adds their own source.

Bozkurt IPTV Player:
- does not provide, host, broadcast or distribute any television channel, live stream, radio, movie, series, video, audio or other playable content;
- does not sell, rent, give away or distribute IPTV subscriptions, stream packages, M3U lists, Xtream or Stalker accounts, portals, server addresses, usernames, passwords or activation codes;
- contains no ready-made playlist, hidden catalog or shared content library;
- does not list, recommend, endorse or promote third-party IPTV or content providers, offer sales or referral links to them, or enter into partnership, reseller or commission relationships with them;
- does not obtain content licenses on behalf of the user or claim rights in the content of the user’s source;
- does not open the user’s private list or source details to other users.

The shelves, categories and featured areas on the home screen are only an on-device arranged view of the records in the user’s own source. Buying Premium only unlocks software features; it includes no channels, content or third-party streaming subscription. Premium being sold through Telegram does not mean the operator sells IPTV or content.

# 3. Technical operating model
The media chosen by the user is delivered directly from the third-party source the user added to the user’s device. Bozkurt IPTV Player servers do not host playable media streams and do not proxy, transform, cache, rebroadcast or distribute them to other users.

You do not need a membership or account to use the App. Your lists, IPTV account details, profiles, favorites, watch history and settings are kept only on your device and are not synchronized between devices.

The App connects to the Bozkurt IPTV Player server to verify trial and Premium status, to forward movie/series information and AI requests, and to check for updates. What data is processed is explained in the Privacy Policy and the Data Protection Notice.

No method of transmission or storage provides absolute security.

# 4. License granted to the user
Provided that you comply with these Terms, you are granted a limited, non-exclusive, non-transferable, non-sublicensable and revocable right to use Bozkurt IPTV Player on supported devices that you own or lawfully control, for personal and non-commercial purposes. The App is not sold; only a right of use is granted. All rights not expressly granted by these Terms remain with the operator.

Using Bozkurt IPTV Player in a hotel, restaurant, workplace, entertainment venue or any other public or commercial display setting is outside the individual license and the Premium plan. Such use requires both the operator’s written permission for the software and separate broadcast, performance and communication-to-the-public rights for the content played.

For open source components in the App, the relevant open source licenses apply first. These Terms do not narrow the rights those licenses give you.

# 5. Age limit
You must be at least 18, or of legal age in your country, to buy Premium or to correspond about purchases and support. Minors may use the App only with the permission and supervision of a parent or guardian, on devices and profiles managed by an adult. The App is not directed at children.

# 6. Trial and Premium
The App offers a trial period from first use. The trial length and remaining days are shown in the App. When the trial ends and there is no Premium, the App is locked and the Premium screen is shown.

Premium may be offered as a monthly or yearly plan, or as a one-time payment “lifetime” plan. Prices and plans are shown on the Premium screen in the App. The lifetime plan is a one-time software license valid for as long as Bozkurt IPTV Player continues to be offered.

Trial and Premium rights are assigned to the device, not to an account. The device is recognized by an identifier derived from the Android ID (shown as the “device ID” on the Premium screen and in the purchase message). Uninstalling and reinstalling the App or using “Delete all data” does not reset the trial. Premium is valid only for the device reported at purchase; contact the operator to move it to another device.

Premium is purchased through Telegram; no card details are taken inside the App. Activation may take a few minutes after payment. If it is not activated or a wrong payment is made, the Cancellation and Refund Policy applies.

The App regularly verifies Premium status with the server. If there is no internet connection after the last successful verification, Premium keeps working offline for a limited period (currently 7 days); after that you must connect to the internet to verify again.

Features included in Premium may be developed or changed over time. If a change removes the essential nature of Premium during a paid period, your mandatory consumer rights are reserved. Cancellation, refund and other details are in the Cancellation and Refund Policy.

# 7. User sources and lawful use
Only the user decides which source is added to the App and which content is played. By separately ticking the statement on the acceptance screen and by adding a source to the App, the user declares and undertakes that:
- they hold the subscription, license and permission needed to access the source they add;
- using the source and content does not infringe copyright, related rights, trademarks, broadcast rights, contracts, regional access restrictions or any other third-party right;
- they are not using another person’s username, password, list, portal or MAC registration or subscription without permission;
- they will comply with the source provider’s terms of use and applicable law;
- they will provide reasonable documents showing their authority to use it if requested.

That an address can technically be played by the App does not mean Bozkurt IPTV Player has verified or approved the source as lawful. A right to watch is not a right to record, copy, share, rebroadcast, display publicly or use commercially. The content of added sources, their lawfulness and the legal, financial and criminal consequences of using them are the user’s responsibility.

The App does not circumvent DRM, stream encryption, paywalls, regional locks or any other access control.

# 8. Profiles, PIN and parental control
The App offers tools such as profiles, a profile PIN, kids mode, category hiding and category locking. A kids profile is a viewing profile managed on their own device by the adult who manages it. The device owner is responsible for managing kids profiles and PINs and for checking the age-appropriateness and content rating of the source they add.

Tools such as category hiding, hiding adult content and PINs are helper technical features; they are not guaranteed to provide perfect content classification or to replace parental supervision. Because content information comes from the user’s source, wrong or missing classification may occur.

PINs are kept only on your device as irreversible hashes. If you forget your PIN, Bozkurt IPTV Player cannot recover it; the App can be reset via Settings → “Delete all data”, which deletes your profiles and lists.

# 9. Data on the device
Your lists, IPTV account details, profiles, favorites, watch history and settings exist only on your device. They are deleted when the App is uninstalled or Settings → “Delete all data” is used, and cannot be restored by Bozkurt IPTV Player.

You should also keep your source connection details in your own secure record. Bozkurt IPTV Player should not be treated as a backup method for your IPTV provider account or access details. Protecting your device with a screen lock is your responsibility.

# 10. Metadata, images, AI assistant, trailers and third-party services
Channel names and logos, the program guide (EPG), and movie and series records come mainly from the user’s own source. When posters, covers, summaries, cast or credits are missing in the source, the App may request them from TMDB (through the Bozkurt IPTV Player server) and Cinemeta (directly from the device). These services provide no playable media. This product uses the TMDB API but is not endorsed or certified by TMDB.

The AI assistant (Google Gemini) helps you search and get suggestions; the text you type, and candidate titles from your list used to produce suggestions and ratings, are sent to the relevant service. If you enter your own Gemini key, requests go directly to Google and are subject to Google’s terms. AI output may be wrong or incomplete; it is not legal, medical or similar advice and does not confirm that any content or source is lawful.

If your source reports a trailer link, or if you tap the trailer button, the trailer opens through YouTube in the YouTube app on your device or in a browser; the YouTube Terms of Service and the Google Privacy Policy then apply.

The availability, accuracy and continuity of third-party services are not guaranteed. Rights in the relevant works, people, logos, posters and trademarks belong to their owners. Required source and license notices are given in the App’s Image Sources and Open Source Licenses sections.

# 11. Program guide (EPG) and background updates
EPG data is downloaded from your source or from an XMLTV address you add. The EPG address and its content are the user’s responsibility. The “EPG background update” feature runs only if you turn it on and refreshes EPG through the operating system’s scheduler while the App is closed; you can turn it off in Settings at any time. This feature uses your data allowance.

# 12. Upload list from phone (QR)
When “Upload list from phone (QR)” is used, a temporary local web server opens on the device and lets you send a list and account details from your phone on the same Wi-Fi network. Access uses a randomly generated link token and the server stops when that screen is closed. This local connection is not encrypted (HTTP); use the feature only on a network you trust and do not share the QR code or link with others.

# 13. Security and modified copies
The App may run integrity and environment checks on the device to detect unauthorized modified copies and attempts to bypass Premium/trial checks. These checks do not send your personal data to the server. If a modified or compromised copy is detected, the App may stop working; in that case you need to install the original App.

# 14. Prohibited uses
The following uses are prohibited:
- selling pirate IPTV, unlawful stream packages or list trading, or providing rebroadcast, restream, relay or proxy services;
- gaining unauthorized access to, copying, sharing or distributing content that infringes copyright, trademark, personality, privacy or broadcast rights;
- circumventing DRM, encryption, geographic restrictions, paywalls, connection/device limits or any other technical protection;
- gaining unauthorized access to the App or servers, abusing security vulnerabilities, sending malicious code or generating excessive requests with automated tools;
- bypassing trial, Premium or license verification (including altering signature verification, the device ID or server responses); impersonating others;
- selling, renting or sharing Premium rights with unauthorized persons;
- renting, selling or sublicensing the App or offering it to others as part of a paid or free service;
- reverse engineering, decompiling, modifying or creating derivative works of the App;
- removing, hiding or altering copyright, trademark, license or source notices in the App;
- misleadingly copying the Bozkurt IPTV Player name, logo or interface, or giving the impression that the App is an official stream provider or IPTV seller;
- using the Service for any other purpose that violates applicable law.

Restrictions on reverse engineering and modification do not remove rights that applicable law mandatorily allows or rights granted by open source licenses.

# 15. Copyright notices and suspension of license
Copyright notices must be sent to akincilartechnology@gmail.com with the information stated in the Copyright and Content Policy.

In case of a verifiable infringement, a serious security risk, or a serious or repeated breach of these Terms, Bozkurt IPTV Player may warn the user, request documents, or suspend or terminate the trial/Premium license of the relevant device.

Suspension only stops the license verification controlled by Bozkurt IPTV Player. It does not remove content from a third-party stream server on the internet and cannot technically end playback of a local source already on the device in every case. A suspended user can object at akincilartechnology@gmail.com.

# 16. Intellectual property and open source software
Rights in the Bozkurt IPTV Player source code, original interface, logo and texts created by Tolga Vural belong to the operator. Third-party works, trademarks, system elements and open source software are outside this ownership statement.

The App uses Android’s Media3 (ExoPlayer) player, LGPL-licensed libmpv/FFmpeg components as a fallback playback engine, and other open source libraries. The names, versions, notices and full license texts of the components can be read offline in the App’s Open Source Licenses section. Android, Google, Gemini, Google Cast, YouTube, TMDB, Cinemeta, Stremio, Telegram, VLC and other third-party names are trademarks of their respective owners; their mention does not imply partnership or endorsement.

# 17. Feedback
Your suggestions and feedback about the Service may be used to improve the Service without any fee being payable to you or any obligation arising for Bozkurt IPTV Player.

# 18. Availability, updates and third parties
Updates may be needed to protect the security and compatibility of Bozkurt IPTV Player. The App checks for updates and, when a new version exists, may offer to download and install it from within the App; some versions may require a mandatory update for security or compatibility reasons. Updates are installed only with your approval. Some features may not work because of an old operating system, network conditions, changes at the source server, codec support or a third-party service outage.

Bozkurt IPTV Player has no control over the content, security, legality, performance, outages or account of the user’s third-party IPTV provider. Third-party services and devices are subject to their own contract and privacy rules.

Bozkurt IPTV Player may end all or part of the Service by giving reasonable notice; mandatory consumer rights for paid Premium rights are reserved. The operator is not liable for failure to perform obligations because of events beyond reasonable control such as natural disaster, epidemic, war, cyber attack, infrastructure or power outage, decision of a competent authority, or provider outage.

# 19. Warranty and limits of liability
Subject to mandatory consumer rights, the Service is provided “as is” and “as available”. The operator does not guarantee that a third-party source will run without interruption, that every format will play, that EPG or image information will be correct, or that AI output will be correct.

The operator is not responsible for consequences arising from source outages, internet connection, device failure, third-party content or the user’s unlawful actions beyond the operator’s reasonable control. To the extent permitted by law, the operator is not liable for indirect damages or loss of profit, data, reputation or use. The operator’s total liability under these Terms is limited to the amount you paid for Premium in the twelve months before the claim arose.

These limits do not remove or limit liability arising from intent or gross negligence, death or bodily injury, obligations on protection of personal data, or the mandatory consumer law of your country.

# 20. Indemnity
You agree that you are responsible, in proportion to your fault, for claims, lawsuits and related reasonable costs (including reasonable legal fees) brought against the operator by third parties because of your use contrary to these Terms or the sources you add and the content you play, and that you will make good those losses. This provision does not limit the mandatory rights you have as a consumer.

# 21. Termination and data deletion
The user can end use at any time and delete the data on their device by uninstalling the App or using Settings → “Delete all data”. To have the device record on the license server deleted, you can write to akincilartechnology@gmail.com; details are in the Account and Data Deletion Policy. If your device record is deleted, your trial and Premium rights may end.

Bozkurt IPTV Player may terminate the license for serious or repeated breach of the Terms. Provisions on intellectual property, payment, liability, indemnity, disputes and records that must be retained by law remain in force by their nature.

# 22. Changes to the Terms
These Terms may be updated when legislation or the technical structure of the Service changes. Important changes are announced inside the App before they take effect. For changes that require acceptance, the current text is presented to you again in the App and you cannot continue using the App without accepting the new version. If you do not accept, you can stop using the App.

# 23. Governing law and dispute resolution
These Terms are governed by the laws of the Republic of Türkiye. Users acting as consumers in Türkiye may apply to Consumer Arbitration Committees within the monetary limits under the Consumer Protection Law No. 6502, and to Consumer Courts above those limits. For disputes with users who are not consumers, the courts and enforcement offices of Istanbul are competent.

This choice of law does not remove your right to the non-waivable consumer, data protection or intellectual property provisions of the country where you habitually reside.

# 24. General provisions
- Severability: If any provision of these Terms is held invalid or unenforceable, the other provisions remain valid.
- Waiver: Not exercising, or delaying the exercise of, a right does not mean the operator waives that right.
- Third-party agreements: When using the App you must comply with relevant third-party agreements, such as those of your internet service provider and your IPTV source provider.
- Entire agreement: These Terms and the supplementary documents form the entire agreement between the parties on the Service.

# 25. Contact
Operator and developer: Tolga Vural, Küçükçekmece / Istanbul
Support, KVKK and copyright notices: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX

© 2026 Tolga Vural / Bozkurt IPTV Player. Third-party rights and open source licenses are reserved.''',
  ),
  'gizlilik': _LegalDoc(
    'Gizlilik Politikası',
    'Privacy Policy',
    r'''BOZKURT IPTV PLAYER GİZLİLİK POLİTİKASI

Sürüm: 2026.12.20-4
Son güncelleme ve yürürlük tarihi: 20 Aralık 2026
Veri sorumlusu ve hizmet işletmecisi: Tolga Vural, Küçükçekmece / İstanbul
Gizlilik ve kullanıcı talepleri: akincilartechnology@gmail.com
Telif bildirimleri: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX

# 1. Politikanın amacı ve kapsamı
Bu Gizlilik Politikası, Bozkurt IPTV Player’ın (“Uygulama”) Android TV, Android telefon ve Android tablet sürümleri, deneme ve Premium doğrulaması ile destek hizmetleri kapsamında kişisel verilerin nasıl işlendiğini açıklar.

Bozkurt IPTV Player yalnızca bir medya oynatıcısı ve liste yönetim aracıdır. Kanal, film, dizi, IPTV aboneliği, oynatma listesi veya yayın sunucusu sağlamaz. Kullanıcının eklediği Xtream veya M3U kaynağı ile Bozkurt IPTV Player sunucuları birbirinden ayrıdır.

Türkiye’deki kullanıcılar için bu Politika, ayrıca yayımlanan KVKK Aydınlatma Metni ile birlikte okunmalıdır.

# 2. Kısa özet
- Bozkurt IPTV Player sunucuları oynatılan medya akışını barındırmaz, kaydetmez, analiz etmez veya yeniden yayınlamaz. Medya, kaynağınız ile cihazınız arasında doğrudan iletilir.
- Uygulamayı kullanmak için hesap açmanız gerekmez. Listeleriniz, IPTV hesap bilgileriniz, profilleriniz, favorileriniz, izleme geçmişiniz ve ayarlarınız yalnızca cihazınızda kalır; sunucularımıza gönderilmez.
- Sunucumuza yalnızca şunlar gider: cihaz tanımlayıcınız (deneme ve Premium doğrulaması için), film/dizi bilgisi ve yapay zekâ istekleri ile güncelleme denetimi.
- Uygulamada reklam, analitik veya izleme (tracking) amaçlı üçüncü taraf yazılım kitaplığı yoktur. Kişisel veriler satılmaz.
- GPS veya konum servisleri kullanılmaz; reklam kimliğine erişilmez.
- Sunucuya yapılan her bağlantıda IP adresiniz, bağlantının teknik gereği olarak sunucu erişim kayıtlarında yer alır.

# 3. Hesapsız kullanım
Bozkurt IPTV Player’ın hesap, üyelik veya Apple/Google ile giriş özelliği yoktur. Bu nedenle verileriniz cihazlar arasında eşitlenmez ve sunucularımızda sizin adınıza bir kullanıcı profili oluşturulmaz.

Cihazınız; seçtiğiniz IPTV kaynağına, film/dizi bilgileri için Cinemeta’ya, oyuncu fotoğrafları için Wikipedia’ya, fragmanlar için YouTube’a ve (kendi anahtarınızı girerseniz) yapay zekâ için Google’a doğrudan bağlanabilir. Bozkurt IPTV Player sunucusuyla ise yalnızca 4. bölümde açıklanan amaçlarla bağlantı kurulur.

# 4. İşlediğimiz veri kategorileri
4.1 Cihaz tanımlayıcısı, deneme ve Premium bilgisi
- Android kimliğinden (ANDROID_ID) tek yönlü özetleme (SHA-256) ile türetilen, cihaza özgü bir kod. MAC adresi biçiminde gösterilir ancak cihazınızın gerçek ağ MAC adresi değildir; ham Android kimliği gönderilmez.
- Deneme başlangıç ve bitiş zamanı, paket türü (aylık, yıllık, ömür boyu), bitiş tarihi ve doğrulama zamanı. Sunucunun dijital imzalı yanıtı cihazınızda da saklanır.
- Deneme hakkının tekrar kullanılmasını önlemek için bu kayıt, Uygulama silinse veya “Tüm verileri sil” kullanılsa bile sunucuda cihaz tanımlayıcısıyla tutulur.

4.2 Doğrulama kodları ve cihaz bilgileri
- Lisans ve güncelleme sorguları, yanıtın gerçekten sunucumuzdan geldiğini doğrulamak için rastgele üretilen, tek kullanımlık ve kişiye bağlı olmayan bir kod içerir.
- Cihazınızın modeli, ekran bilgisi, işletim sistemi sürümü ve arayüz dili cihazınızda kalır; sunucumuza gönderilmez.

4.3 Film/dizi bilgisi istekleri
- Kaynağınızda afiş, özet, oyuncu veya künye bilgisi eksik olduğunda, baktığınız içeriğin adı veya IMDb/TMDB kimliği, arama ifadesi, dil ve cihaz tanımlayıcınız sunucumuza gönderilir; sunucumuz isteği TMDB’ye iletir.
- Cinemeta’ya (Stremio) içerik kimliği veya aranan ad doğrudan cihazınızdan gönderilir. Oyuncu fotoğrafı için oyuncunun adı Wikipedia’ya doğrudan cihazınızdan gönderilir.
- Görseller ilgili görsel sunucularından cihazınıza indirilir ve cihaz önbelleğinde tutulur.

4.4 Yapay zekâ asistanı
- Asistana yazdığınız metin, öneri ve puan üretmek için listenizdeki aday film/dizi adları ve cihaz tanımlayıcınız sunucumuza gönderilir; sunucumuz isteği Google Gemini’ye iletir. Sunucu, kötüye kullanımı önlemek ve kullanım sınırlarını uygulamak için istek sayısını cihaz tanımlayıcınızla birlikte tutabilir.
- Kendi Gemini anahtarınızı girerseniz istekler sunucumuza uğramadan doğrudan Google’a gider; anahtarınız yalnızca cihazınızda saklanır.
- Yapay zekâyı kullanmadığınızda bu veriler gönderilmez.

4.5 Güncelleme denetimi
- Sürüm bilgisi sorgusu yapılır; kişisel tanımlayıcı içermez. Güncelleme varsa kurulum dosyası (APK) güncelleme sunucusundan indirilir ve yalnızca sizin onayınızla kurulur.

4.6 Bölge bilgisi
- Bozkurt IPTV Player GPS veya benzeri konum servislerini kullanmaz ve şehir bilgisi saklamaz. IP adresinden konum çıkarılmaz. Yalnızca cihazınızın dil ayarı, Uygulamanın Türkçe/İngilizce görünmesi için kullanılır.

4.7 Sunucu erişim ve güvenlik kayıtları
- Sunucumuza yapılan isteklerin IP adresi, tarih-saat ve istek adresi; güvenlik, hata giderme ve kötüye kullanımın önlenmesi amacıyla sunucu altyapısında (Cloudflare) kayıt altına alınabilir.

4.8 Satın alma, destek ve yazışmalar
- Premium satın alma Telegram üzerinden yapılır. Yazışmalarda paylaştığınız bilgiler: Telegram kullanıcı adı veya e-posta adresi, cihaz tanımlayıcınız, seçtiğiniz paket, ödeme bildirimi veya dekontu ve mesaj içeriği.
- Uygulama içinde kart numarası ve ödeme aracı bilgisi alınmaz.

4.9 Yalnızca cihazınızda kalan veriler
- Liste adı ve türü, sunucu/M3U adresi, IPTV kullanıcı adı ve parolası, portal ve MAC adresi;
- profil adı, avatar, çocuk modu ayarı, profil PIN’inin geri çevrilemez özeti (SHA-256), favoriler, Listem, gizlenen ve kilitlenen kategoriler;
- son izlenenler ve kaldığınız yer;
- ayarlar, program rehberi (EPG) verisi ve görsel önbelleği.
Bu veriler Bozkurt IPTV Player sunucularına gönderilmez. IPTV kullanıcı adı ve parolanız yalnızca bağlandığınız IPTV sağlayıcısına gönderilir.

4.10 Cihaz izinleri
- İnternet erişimi: kaynağınıza ve yukarıdaki hizmetlere bağlanmak için kullanılır.
- Bilinmeyen kaynaklardan yükleme: uygulama içi güncellemeyi kurabilmeniz için Android sizden onay isteyebilir.
- Arka planda çalışma: yalnızca “EPG arka planda güncelleme” özelliğini siz açarsanız, EPG’yi yenilemek için kullanılır; Ayarlar’dan kapatabilirsiniz.
- Konum, kamera, mikrofon, rehber ve fotoğraf arşivi gibi izinler istenmez.

4.11 Toplamadığımız veya sunucuya göndermediğimiz veriler
- oynatılan video veya ses akışı; canlı yayın kaydı;
- listeleriniz, IPTV hesap bilgileriniz, favorileriniz, izleme geçmişiniz ve profilleriniz;
- GPS tabanlı konum ve şehir bilgisi;
- rehber, mikrofon, kamera veya sağlık verisi;
- reklam kimliği (Android reklam kimliği);
- cihaz parmak izi (fingerprinting); cihazınız yalnızca yukarıda açıklanan cihaz tanımlayıcısıyla tanınır;
- kart numarası ve ödeme bilgisi.

# 5. Verileri neden işliyoruz?
- deneme ve Premium hakkınızı doğrulamak, cihazınıza tanımlamak ve deneme hakkının kötüye kullanımını önlemek;
- film/dizi bilgisi, afiş ve yapay zekâ asistanı gibi isteğe bağlı özellikleri sunmak;
- güncelleme sunmak ve sürüm uyumluluğunu sağlamak;
- satın alma, destek, iade, telif bildirimi ve kişisel veri başvurularını yürütmek;
- hizmet ve bilgi güvenliğini sağlamak; yetkisiz erişimi, aşırı isteği ve değiştirilmiş kopyaların kullanımını önlemek (değiştirilmiş kopya kontrolü cihazda yapılır, sonucu sunucuya gönderilmez);
- hukuki yükümlülükleri yerine getirmek ve bir hakkı tesis etmek, kullanmak veya korumak.

İzleme geçmişi, favoriler, profiller ve liste bilgileri sunucuya gönderilmediğinden davranışsal reklam, pazarlama profili veya sağlık, siyasi görüş, din ya da cinsel hayat gibi özel nitelikli bilgiler çıkarmak için kullanılmaz.

# 6. Hukuki işleme dayanakları
- Sözleşmenin kurulması veya ifası (KVKK m.5/2-c): deneme, Premium, lisans doğrulama, film/dizi bilgisi, yapay zekâ, güncelleme ve destek hizmetleri.
- Hukuki yükümlülük (KVKK m.5/2-ç): satın alma ve ödeme kayıtlarının mevzuat gereği saklanması ve yetkili makam talepleri.
- Bir hakkın tesisi, kullanılması veya korunması (KVKK m.5/2-e): telif, itiraz ve hukuki uyuşmazlık süreçleri.
- Meşru menfaat (KVKK m.5/2-f): sunucu erişim kayıtları, hizmet güvenliği, kötüye kullanımın ve deneme hakkı suistimalinin önlenmesi.
- Açık rıza (KVKK m.5/1): yalnızca rıza gerektiren isteğe bağlı bir işlem olursa, ayrıca ve geri alınabilir şekilde.

Onay ekranında belgeleri okuduğunuzu onaylamanız açık rıza anlamına gelmez; yalnızca bilgilendirildiğinizi gösterir.

# 7. Cihazdaki veriler, önbellek, EPG ve QR ile liste yükleme
Program rehberi (EPG), görsel önbelleği ve ayarlar cihazınızda yerel olarak saklanır. EPG; kaynağınızın veya sizin eklediğiniz XMLTV adresinden doğrudan cihazınıza indirilir. İsterseniz EPG’yi Uygulama kapalıyken de yenileyen arka plan özelliğini açabilirsiniz; bu özellik varsayılan olarak kapalıdır ve istediğiniz zaman kapatılabilir.

Telefondan liste yükleme (QR) özelliği kullanıldığında cihazda geçici bir yerel web sunucusu açılır; yalnızca aynı Wi-Fi ağından, rastgele üretilen bir jetonla erişilir ve ilgili ekran kapatıldığında durur. Bu yerel bağlantı şifrelenmemiştir (HTTP); özelliği yalnızca güvendiğiniz bir ağda kullanın. Bu sırada gönderilen bilgiler Bozkurt IPTV Player sunucusuna iletilmez.

# 8. Verilerin paylaşıldığı taraflar
Kişisel verileriniz satılmaz ve reklam amacıyla paylaşılmaz. Aşağıdaki taraflar, kendi gizlilik koşullarına tabi olarak, yalnızca ilgili hizmet için gerekli ölçüde veri işler.

8.1 Cloudflare (sunucu altyapısı)
Lisans, vekil (TMDB ve Gemini istekleri) ve güncelleme sunucusu Cloudflare altyapısında çalışır. Cloudflare, veri işleyen sıfatıyla ve yalnızca hizmeti sunmak, güvenliği sağlamak ve erişim kayıtlarını tutmak için veri işler.

8.2 TMDB
Film/dizi bilgisi, oyuncu bilgisi ve görseller için kullanılır. İstekler sunucumuz üzerinden iletilir; içerik adı, kimlik ve dil bilgisi TMDB’ye ulaşır. Görseller TMDB görsel sunucusundan cihazınıza indirilir; bu sırada cihazınızın IP adresi TMDB tarafından görülür. Bu ürün TMDB API’sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.

8.3 Cinemeta (Stremio)
Film/dizi bilgisi, afiş ve puan sorguları için içerik kimliği veya aranan ad doğrudan cihazınızdan gönderilir. Bu sorgular cihaz tanımlayıcınızla ilişkilendirilmez; ilgili hizmet, bağlantının gereği olarak IP adresinizi görebilir.

8.4 Wikipedia (Wikimedia)
Oyuncu fotoğrafı göstermek için oyuncunun adı, doğrudan cihazınızdan Wikipedia’ya gönderilir. Bu sorgular cihaz tanımlayıcınızla ilişkilendirilmez.

8.5 Google (Gemini ve YouTube)
Yapay zekâ özelliğini kullanırsanız yazdığınız metin ve aday içerik adları Google Gemini’ye iletilir. Fragman düğmesine bastığınızda veya kaynağınız bir fragman bağlantısı bildirdiğinde fragman YouTube üzerinden cihazınızdaki YouTube uygulamasında ya da tarayıcıda açılır; YouTube, cihazınıza ve kullanımınıza ilişkin bilgileri kendi politikaları uyarınca işleyebilir.
YouTube Hizmet Şartları: https://www.youtube.com/t/terms
Google Gizlilik Politikası: https://policies.google.com/privacy

8.6 Telegram ve e-posta sağlayıcıları
Satın alma, destek ve başvuru yazışmaları Telegram veya e-posta üzerinden yürütülür; bu hizmetler kendi gizlilik koşullarına tabidir.

8.7 IPTV sağlayıcınız
Kendi IPTV veya medya sağlayıcınıza bağlantı, sizin talimatınızla doğrudan cihazınızdan yapılır. Bu sağlayıcı Bozkurt IPTV Player adına veri işleyen değildir; IP adresinizi, kendi erişim bilgilerinizi ve talep edilen medya adresini kendi kuralları kapsamında işleyebilir.

8.8 Yetkili makamlar ve hukuki danışmanlar
Hukuki yükümlülük veya bir hakkın tesisi, kullanılması ya da korunması için yetkili kamu kurum ve kuruluşlarına, mahkemelere ve hukuki danışmanlara.

8.9 Hizmetin devri
Hizmetin devri hâlinde, size önceden bildirilmek kaydıyla yeni işletmeciye.

# 9. IP adresiniz kimler tarafından görülebilir?
İnternet bağlantısının doğası gereği IP adresiniz; bağlandığınız IPTV sağlayıcısı, Cloudflare, TMDB, Cinemeta, Wikipedia, Google/YouTube ve barındırma sağlayıcıları tarafından teknik olarak görülebilir. Bozkurt IPTV Player tarafında IP adresi yalnızca sunucu erişim ve güvenlik kayıtlarında yer alır ve konum çıkarımı için kullanılmaz.

# 10. Yönetim paneli: kim neyi görebilir?
Destek verebilmek ve kötüye kullanımı önleyebilmek için veri sorumlusu, lisans kayıtlarını (cihaz tanımlayıcısı, deneme ve paket bilgisi, bitiş tarihi) ve destek yazışmalarını görüntüleyebilir. IPTV hesap bilgileriniz, listeleriniz, profilleriniz, favorileriniz ve izleme geçmişiniz sunucumuzda bulunmadığından görülemez. Kullanıcıların kataloglarının veya izledikleri içeriğin genel ya da sürekli incelenmesi yapılmaz.

# 11. Güvenlik önlemleri
- Uygulama ile sunucu arasındaki tüm iletişim HTTPS (TLS) ile şifrelenir.
- Lisans ve sürüm yanıtları sunucunun özel anahtarıyla dijital olarak imzalanır; imzası doğrulanmayan yanıtlar reddedilir.
- TMDB ve Gemini hizmetlerinin gerçek API anahtarları Uygulamanın içinde bulunmaz; sunucuda tutulur.
- Profil PIN’i düz metin olarak değil, geri çevrilemez özet (SHA-256) olarak saklanır.
- Cihazdaki veriler Uygulamanın özel depolama alanında tutulur; cihazınızı ekran kilidiyle korumanızı öneririz.
- Hiçbir iletim veya saklama yöntemi mutlak güvenlik sağlamaz.

# 12. Saklama süreleri
- Cihazınızdaki veriler: siz silene, Uygulamayı kaldırana veya Ayarlar → “Tüm verileri sil” seçeneğini kullanana kadar cihazınızda kalır.
- Lisans kaydı (cihaz tanımlayıcısı, deneme başlangıcı, paket ve bitiş tarihi): deneme ve Premium ilişkisi sürdüğü sürece ve deneme hakkının tekrar kullanılmasını önlemek için gerekli süre boyunca.
- Satın alma ve ödeme kayıtları: ilgili mevzuatta öngörülen süre boyunca.
- Destek, telif, iade ve KVKK yazışmaları: talebin sonuçlanması ve ilgili zamanaşımı süreleri boyunca.
- Sunucu erişim kayıtları (IP adresi, tarih-saat, istek bilgisi): sunucu altyapı sağlayıcısının kayıt politikasına göre sınırlı bir süre.

Saklama amacı sona eren veriler silinir, yok edilir veya geri döndürülemez biçimde anonim hâle getirilir.

# 13. Hesap ve veri silme
Cihazınızdaki verileri Ayarlar → “Tüm verileri sil” ile veya Uygulamayı kaldırarak silebilirsiniz. Lisans sunucusundaki cihaz kaydınızın silinmesi için akincilartechnology@gmail.com adresine başvurabilirsiniz; kapsam ve istisnalar Hesap ve Veri Silme Politikasında açıklanır.

Silme işlemleri; Telegram/e-posta yazışmalarını, yasal saklama yükümlülüğü olan kayıtları ve üçüncü taraf sağlayıcıların (IPTV sağlayıcınız, Google vb.) kendi kayıtlarını kapsamaz. Cihaz kaydı silinirse deneme ve Premium hakkınız sona erebilir.

# 14. Gizlilik haklarınız
Uygulanabilir hukuka bağlı olarak; verilerinizin işlenip işlenmediğini öğrenme, bilgi talep etme, düzeltme, silme, işlemeye itiraz etme ve zarar hâlinde tazminat talep etme haklarına sahipsiniz. Türkiye’deki kullanıcılar için KVKK m.11 kapsamındaki haklar ve başvuru yöntemi KVKK Aydınlatma Metninde ayrıntılı olarak açıklanır. Taleplerinizi akincilartechnology@gmail.com adresine iletebilirsiniz.

# 15. Çocukların gizliliği
Bozkurt IPTV Player çocuklara yönelik bağımsız bir hizmet değildir. Çocuk modu, cihazı yöneten yetişkinin kendi cihazında kullandığı bir ebeveyn denetimi aracıdır; çocuk profiline ilişkin bilgiler yalnızca cihazda tutulur. Profil alanlarına bir çocuğu doğrudan tanımlayan gereksiz bilgi eklememenizi ve Uygulamanın kullanımını gözetmenizi öneririz. Bir çocuğa ait verinin yetkisiz biçimde işlendiğini düşünen veli veya vasi akincilartechnology@gmail.com adresinden silme ya da inceleme talebinde bulunabilir.

# 16. Uluslararası veri işleme
Veri sorumlusu Türkiye’dedir. Cloudflare, TMDB, Google (YouTube dâhil), Stremio, Wikimedia ve Telegram gibi hizmet sağlayıcılar verileri Türkiye dışındaki ülkelerde, başta Amerika Birleşik Devletleri ve Avrupa Birliği ülkeleri olmak üzere farklı yerlerde işleyebilir. Lisans ve vekil sunucusu Cloudflare’in küresel ağı üzerinde çalıştığından verilerin hangi ülkede işleneceği bu ağa göre değişebilir. Yurt dışı veri aktarımlarına ilişkin veri alıcısı rolleri, veri kategorileri ve KVKK’nın 9. maddesinde öngörülen aktarım mekanizmaları sağlayıcı bazında değerlendirilmektedir.

Film/dizi bilgisi ve yapay zekâ özellikleri isteğe bağlıdır; kullanmadığınızda bu sağlayıcılara veri gönderilmez. Kendi IPTV sağlayıcınıza doğrudan bağlanmanız, Bozkurt IPTV Player tarafından yönlendirilen bir sunucu aktarımı değildir; kaynak sağlayıcının ülkesi ve veri işleme uygulamaları sizinle o sağlayıcı arasındaki ilişkinin kapsamındadır.

# 17. Otomatik karar verme, reklam ve analitik
Bozkurt IPTV Player, izleme geçmişi veya liste verileri üzerinden hakkınızda hukuki ya da benzer ölçüde önemli sonuç doğuran, yalnızca otomatik işlemeye dayalı karar vermez. Deneme süresinin bitmesi ve Premium durumunun sunucudaki kayda göre uygulanması otomatiktir; bir hata olduğunu düşünüyorsanız bize başvurabilirsiniz. İzleme geçmişi, favoriler, profiller ve listeler davranışsal reklam hedeflemesi veya özel nitelikli bilgi çıkarımı için kullanılmaz. Uygulamada reklam, analitik veya izleme amaçlı üçüncü taraf yazılım kitaplığı yoktur.

# 18. Politika değişiklikleri
Bu Politika; Uygulamanın özellikleri, veri akışları, hizmet sağlayıcılar veya mevzuat değiştiğinde güncellenebilir. Önemli değişiklikler Uygulama içinde veya uygun bir elektronik kanalla bildirilir; gerektiğinde güncel metin onay ekranında yeniden sunulur. Yeni bir işlem açık rıza gerektiriyorsa ayrıca rıza alınır.

# 19. Esas metin
Bu Politika Türkçe hazırlanmıştır. Dil sürümleri arasında farklılık olması hâlinde Türkçe metin esas alınır. Bu hüküm, bulunduğunuz ülkenin mevzuatından doğan emredici haklarınızı sınırlamaz.

# 20. İletişim
Veri sorumlusu ve işletmeci: Tolga Vural, Küçükçekmece / İstanbul
Gizlilik ve kullanıcı talepleri: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX''',
    r'''BOZKURT IPTV PLAYER PRIVACY POLICY

Version: 2026.12.20-4
Last updated and effective: 20 December 2026
Data controller and service operator: Tolga Vural, Küçükçekmece / Istanbul
Privacy and user requests: akincilartechnology@gmail.com
Copyright notices: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX

# 1. Purpose and scope of this policy
This Privacy Policy explains how personal data is processed in connection with the Android TV, Android phone and Android tablet versions of Bozkurt IPTV Player (the “App”), trial and Premium verification, and support services.

Bozkurt IPTV Player is only a media player and list management tool. It does not provide channels, movies, series, IPTV subscriptions, playlists or stream servers. The Xtream or M3U source you add and the Bozkurt IPTV Player servers are separate from each other.

For users in Türkiye, this Policy should be read together with the separately published Data Protection Notice (KVKK).

# 2. Short summary
- Bozkurt IPTV Player servers do not host, record, analyze or rebroadcast the media stream being played. Media is delivered directly between your source and your device.
- You do not need an account to use the App. Your lists, IPTV account details, profiles, favorites, watch history and settings stay on your device and are not sent to our servers.
- Only the following goes to our server: your device identifier (for trial and Premium verification), movie/series info and AI requests, and update checks.
- The App contains no third-party software library for advertising, analytics or tracking. Personal data is not sold.
- GPS or location services are not used; the advertising ID is not accessed.
- With every connection to our server, your IP address appears in server access logs as a technical necessity of the connection.

# 3. Use without an account
Bozkurt IPTV Player has no account, membership or Apple/Google sign-in feature. Your data is therefore not synchronized between devices and no user profile is created for you on our servers.

Your device may connect directly to the IPTV source you choose, to Cinemeta for movie/series information, to Wikipedia for cast photos, to YouTube for trailers and (if you enter your own key) to Google for AI. The Bozkurt IPTV Player server is contacted only for the purposes described in section 4.

# 4. Categories of data we process
4.1 Device identifier, trial and Premium information
- A device-specific code derived from the Android ID using one-way hashing (SHA-256). It is displayed in a MAC-address format but is not your device’s real network MAC address; the raw Android ID is not sent.
- Trial start and end time, plan type (monthly, yearly, lifetime), expiry date and verification time. The server’s digitally signed reply is also stored on your device.
- To prevent the trial from being reused, this record is kept on the server with the device identifier even if the App is deleted or “Delete all data” is used.

4.2 Verification codes and device information
- License and update queries include a randomly generated, single-use code that is not linked to you, used to verify that the reply really came from our server.
- Your device’s model, screen information, operating system version and interface language stay on your device and are not sent to our server.

4.3 Movie/series information requests
- When your source lacks a poster, synopsis, cast or credits, the title or IMDb/TMDB ID of what you are viewing, the search phrase, the language and your device identifier are sent to our server, which forwards the request to TMDB.
- A content ID or the searched title is sent directly from your device to Cinemeta (Stremio). For a cast photo, the actor’s name is sent directly from your device to Wikipedia.
- Images are downloaded to your device from the relevant image servers and kept in the device cache.

4.4 AI assistant
- The text you type to the assistant, candidate movie/series titles from your list (to generate suggestions and ratings) and your device identifier are sent to our server, which forwards the request to Google Gemini. To prevent abuse and apply usage limits, the server may keep a count of requests together with your device identifier.
- If you enter your own Gemini key, requests go directly to Google without passing through our server; your key is stored only on your device.
- None of this data is sent if you do not use the AI feature.

4.5 Update check
- A version query is made; it contains no personal identifier. If an update exists, the installation file (APK) is downloaded from the update server and installed only with your approval.

4.6 Region information
- Bozkurt IPTV Player does not use GPS or similar location services and does not store city information. No location is inferred from your IP address. Your device language setting is used only to show the App in Turkish or English.

4.7 Server access and security logs
- The IP address, date-time and request address of requests to our server may be logged on the server infrastructure (Cloudflare) for security, troubleshooting and abuse prevention.

4.8 Purchases, support and correspondence
- Premium purchases are made through Telegram. Information you share in correspondence: Telegram username or e-mail address, your device identifier, the plan you choose, payment notice or receipt, and message content.
- No card number or payment instrument information is collected inside the App.

4.9 Data that stays only on your device
- List name and type, server/M3U address, IPTV username and password, portal and MAC address;
- profile name, avatar, kids mode setting, an irreversible hash (SHA-256) of the profile PIN, favorites, My List, hidden and locked categories;
- recently watched items and your resume position;
- settings, program guide (EPG) data and the image cache.
This data is not sent to Bozkurt IPTV Player servers. Your IPTV username and password are sent only to the IPTV provider you connect to.

4.10 Device permissions
- Internet access: used to connect to your source and the services above.
- Install from unknown sources: Android may ask for your approval so that you can install the in-app update.
- Background operation: used only if you turn on “EPG background update”, to refresh the EPG; you can turn it off in Settings.
- Permissions such as location, camera, microphone, contacts and photo library are not requested.

4.11 Data we do not collect or send to our server
- the video or audio stream being played; live broadcast recordings;
- your lists, IPTV account details, favorites, watch history and profiles;
- GPS-based location and city information;
- contacts, microphone, camera or health data;
- the advertising ID (Android advertising ID);
- device fingerprinting; your device is recognized only by the device identifier described above;
- card numbers and payment information.

# 5. Why we process data
- to verify your trial and Premium entitlement, assign it to your device and prevent abuse of the trial;
- to provide optional features such as movie/series information, posters and the AI assistant;
- to provide updates and ensure version compatibility;
- to handle purchases, support, refunds, copyright notices and personal data requests;
- to ensure service and information security; to prevent unauthorized access, excessive requests and the use of modified copies (the modified-copy check runs on the device and its result is not sent to the server);
- to meet legal obligations and to establish, exercise or defend a right.

Because watch history, favorites, profiles and list details are not sent to the server, they are not used for behavioral advertising, marketing profiles, or to infer special categories of information such as health, political opinion, religion or sex life.

# 6. Legal bases for processing
- Establishment or performance of a contract (KVKK Art. 5/2-c): trial, Premium, license verification, movie/series information, AI, updates and support.
- Legal obligation (KVKK Art. 5/2-ç): keeping purchase and payment records as required by law and responding to competent authorities.
- Establishment, exercise or protection of a right (KVKK Art. 5/2-e): copyright, objection and legal dispute processes.
- Legitimate interest (KVKK Art. 5/2-f): server access logs, service security, prevention of abuse and trial misuse.
- Explicit consent (KVKK Art. 5/1): only if an optional processing activity requires consent, separately and revocably.

Confirming on the consent screen that you have read the documents is not explicit consent; it only shows that you have been informed.

# 7. On-device data, cache, EPG and QR list upload
The program guide (EPG), image cache and settings are stored locally on your device. The EPG is downloaded directly to your device from your source or from the XMLTV address you add. If you wish, you can turn on the background feature that refreshes the EPG while the App is closed; it is off by default and can be turned off at any time.

When the “Upload list from phone (QR)” feature is used, a temporary local web server is opened on the device; it can be reached only from the same Wi-Fi network with a randomly generated token and stops when the screen is closed. This local connection is not encrypted (HTTP); use it only on a network you trust. The information sent this way is not forwarded to the Bozkurt IPTV Player server.

# 8. Parties with whom data is shared
Your personal data is not sold and not shared for advertising. The parties below, subject to their own privacy terms, process data only to the extent necessary for the relevant service.

8.1 Cloudflare (server infrastructure)
The license, proxy (TMDB and Gemini requests) and update server runs on Cloudflare infrastructure. Cloudflare processes data as a processor, only to provide the service, ensure security and keep access logs.

8.2 TMDB
Used for movie/series information, cast information and images. Requests are forwarded through our server; the title, ID and language reach TMDB. Images are downloaded to your device from the TMDB image server, during which TMDB can see your device’s IP address. This product uses the TMDB API but is not endorsed or certified by TMDB.

8.3 Cinemeta (Stremio)
For movie/series information, posters and rating queries, a content ID or the searched title is sent directly from your device. These queries are not linked to your device identifier; the service may see your IP address as a requirement of the connection.

8.4 Wikipedia (Wikimedia)
To show a cast photo, the actor’s name is sent directly from your device to Wikipedia. These queries are not linked to your device identifier.

8.5 Google (Gemini and YouTube)
If you use the AI feature, the text you type and candidate titles are sent to Google Gemini. When you press the trailer button or your source reports a trailer link, the trailer opens via YouTube in the YouTube app on your device or in a browser; YouTube may process information about your device and use under its own policies.
YouTube Terms of Service: https://www.youtube.com/t/terms
Google Privacy Policy: https://policies.google.com/privacy

8.6 Telegram and e-mail providers
Purchase, support and request correspondence is conducted via Telegram or e-mail; these services are subject to their own privacy terms.

8.7 Your IPTV provider
The connection to your own IPTV or media provider is made directly from your device on your instruction. This provider does not process data on behalf of Bozkurt IPTV Player; it may process your IP address, your own access details and the requested media address under its own rules.

8.8 Competent authorities and legal advisers
To competent public bodies, courts and legal advisers for legal obligations or to establish, exercise or protect a right.

8.9 Transfer of the service
If the service is transferred, to the new operator, with prior notice to you.

# 9. Who can see your IP address?
By the nature of internet connections, your IP address may technically be visible to the IPTV provider you connect to, Cloudflare, TMDB, Cinemeta, Wikipedia, Google/YouTube and hosting providers. On the Bozkurt IPTV Player side, the IP address appears only in server access and security logs and is not used to infer location.

# 10. Admin panel: who can see what?
To provide support and prevent abuse, the data controller can view license records (device identifier, trial and plan information, expiry date) and support correspondence. Your IPTV account details, lists, profiles, favorites and watch history are not on our server and cannot be seen. Users’ catalogs or what they watch are not generally or continuously reviewed.

# 11. Security measures
- All communication between the App and the server is encrypted with HTTPS (TLS).
- License and version replies are digitally signed with the server’s private key; replies whose signature cannot be verified are rejected.
- The real API keys for TMDB and Gemini are not inside the App; they are kept on the server.
- The profile PIN is stored not as plain text but as an irreversible hash (SHA-256).
- On-device data is kept in the App’s private storage; we recommend protecting your device with a screen lock.
- No method of transmission or storage provides absolute security.

# 12. Retention periods
- Data on your device: stays on your device until you delete it, uninstall the App or use Settings → “Delete all data”.
- License record (device identifier, trial start, plan and expiry date): for as long as the trial and Premium relationship continues and for the time needed to prevent reuse of the trial.
- Purchase and payment records: for the period required by the relevant legislation.
- Support, copyright, refund and KVKK correspondence: until the request is concluded and for the relevant limitation periods.
- Server access logs (IP address, date-time, request information): for a limited period according to the server infrastructure provider’s logging policy.

Data whose retention purpose has ended is deleted, destroyed or irreversibly anonymized.

# 13. Account and data deletion
You can delete the data on your device with Settings → “Delete all data” or by uninstalling the App. To have your device record on the license server deleted, you can write to akincilartechnology@gmail.com; the scope and exceptions are explained in the Account and Data Deletion Policy.

Deletion does not cover Telegram/e-mail correspondence, records subject to a legal retention obligation, or the own records of third-party providers (your IPTV provider, Google, etc.). If the device record is deleted, your trial and Premium entitlement may end.

# 14. Your privacy rights
Depending on applicable law, you have the right to learn whether your data is processed, request information, correct, delete, object to processing and claim compensation for damage. For users in Türkiye, the rights under KVKK Art. 11 and how to apply are explained in detail in the Data Protection Notice. You can send your requests to akincilartechnology@gmail.com.

# 15. Children’s privacy
Bozkurt IPTV Player is not a standalone service directed at children. Kids mode is a parental control tool used by the adult managing the device on their own device; information about a child profile is kept only on the device. We recommend not adding unnecessary information that directly identifies a child to profile fields and supervising use of the App. A parent or guardian who believes a child’s data has been processed without authorization may request deletion or review at akincilartechnology@gmail.com.

# 16. International data processing
The data controller is in Türkiye. Service providers such as Cloudflare, TMDB, Google (including YouTube), Stremio, Wikimedia and Telegram may process data in countries outside Türkiye, mainly the United States and European Union countries. Because the license and proxy server runs on Cloudflare’s global network, the country where data is processed may vary with that network. The recipient roles, data categories and transfer mechanisms under Article 9 of KVKK for transfers abroad are assessed provider by provider.

Movie/series information and AI features are optional; no data is sent to these providers if you do not use them. Connecting directly to your own IPTV provider is not a server transfer directed by Bozkurt IPTV Player; the source provider’s country and data practices fall within your relationship with that provider.

# 17. Automated decisions, advertising and analytics
Bozkurt IPTV Player does not make decisions about you that produce legal or similarly significant effects based solely on automated processing of watch history or list data. The end of the trial and the application of Premium status according to the server record are automatic; if you think there is an error, you can contact us. Watch history, favorites, profiles and lists are not used for behavioral ad targeting or to infer special categories of information. The App contains no third-party software library for advertising, analytics or tracking.

# 18. Changes to this policy
This Policy may be updated when the App’s features, data flows, service providers or legislation change. Significant changes are announced in the App or through a suitable electronic channel; where necessary, the current text is shown again on the consent screen. If a new activity requires explicit consent, consent is requested separately.

# 19. Authoritative text
This Policy was prepared in Turkish. If the language versions differ, the Turkish text prevails. This does not limit your mandatory rights under the law of your country.

# 20. Contact
Data controller and operator: Tolga Vural, Küçükçekmece / Istanbul
Privacy and user requests: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX''',
  ),
  'kvkk': _LegalDoc(
    'KVKK Aydınlatma Metni',
    'Data Protection Notice',
    r'''Sürüm: 2026.12.20-4
Yürürlük tarihi: 20 Aralık 2026

Bu metin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (“KVKK”) m.10 ve Aydınlatma Yükümlülüğünün Yerine Getirilmesinde Uyulacak Usul ve Esaslar Hakkında Tebliğ uyarınca, kişisel verileriniz elde edilirken sizi bilgilendirmek amacıyla hazırlanmıştır. Metni okumanız veya onay ekranından devam etmeniz yalnızca bilgilendirildiğinizi gösterir; açık rıza gerektiren işlemlere rıza verdiğiniz anlamına gelmez.

# 1. Veri sorumlusu
KVKK uyarınca kişisel verileriniz, veri sorumlusu sıfatıyla Tolga Vural (“Bozkurt IPTV Player”) tarafından aşağıda açıklanan kapsamda işlenmektedir.
- Adres: Küçükçekmece / İstanbul
- KVKK ve ilgili kişi başvuruları, telif hakkı bildirimleri ve destek: akincilartechnology@gmail.com
- Satın alma ve destek (Telegram): @giyotinX

# 2. Hizmetin niteliği
Bozkurt IPTV Player yalnızca bağımsız bir medya oynatıcısıdır. Kanal, canlı yayın, film, dizi, IPTV aboneliği, M3U listesi, Xtream veya Stalker hesabı ya da yayın sunucusu sağlamaz, satmaz ve yeniden yayımlamaz.

Uygulamayı kullanmak için üyelik veya hesap açmanız, e-posta adresi ya da telefon numarası vermeniz gerekmez. Eklediğiniz listeler, IPTV hesap bilgileri, profiller, favoriler ve izleme geçmişi cihazınızda kalır; Bozkurt IPTV Player sunucularına gönderilmez.

Oynattığınız medya, sizin eklediğiniz kaynak ile cihazınız arasında doğrudan iletilir. Bozkurt IPTV Player sunucuları oynatılan yayın akışını barındırmaz, kaydetmez ve görmez.

# 3. İşlenen kişisel veri kategorileri
Veriler yalnızca ilgili özelliği kullandığınızda işlenir.

A) Bozkurt IPTV Player sunucusuna (lisans ve vekil sunucusu) gönderilen veya orada oluşan veriler:
- Cihaz tanımlayıcısı: Android kimliğinden (ANDROID_ID) tek yönlü özetleme (SHA-256) ile türetilen, cihaza özgü bir koddur. MAC adresi biçiminde gösterilir ancak cihazınızın gerçek ağ MAC adresi değildir. Ham Android kimliği sunucuya gönderilmez. Satın alma mesajınızda da yer alır.
- Deneme ve Premium bilgisi: deneme başlangıç ve bitiş zamanı, paket türü, bitiş tarihi ve doğrulama zamanı. Sunucunun dijital imzalı yanıtı cihazınızda da saklanır.
- Film/dizi bilgisi istekleri: afiş, özet ve oyuncu bilgisi için baktığınız içeriğin adı veya IMDb/TMDB kimliği, arama ifadesi, dil (Türkçe/İngilizce) ve cihaz tanımlayıcısı. İstekler sunucumuz üzerinden TMDB’ye iletilir.
- Yapay zekâ asistanı: asistana yazdığınız metin; puan ve öneri üretmek için listenizdeki aday film/dizi adları ve cihaz tanımlayıcısı. İstekler sunucumuz üzerinden Google Gemini’ye iletilir. Kendi Gemini anahtarınızı girerseniz istekler sunucumuza uğramadan doğrudan Google’a gider; anahtarınız yalnızca cihazınızda saklanır.
- Güncelleme denetimi: sürüm bilgisi sorgusu (kişisel tanımlayıcı içermez).
- Bağlantı kayıtları: yukarıdaki tüm bağlantılarda IP adresi, istek zamanı ve istek adresi gibi teknik veriler sunucu altyapısında görülür.

B) Cihazınızdan doğrudan üçüncü taraflara giden istekler:
- Cinemeta (Stremio): yedek film/dizi bilgisi için IMDb kimliği veya aranan ad; IP adresiniz.
- Görsel sunucuları: afiş, arka plan ve oyuncu görselleri indirilirken IP adresiniz.
- YouTube: fragman düğmesine bastığınızda içerik adıyla ilgili YouTube araması veya fragman bağlantısı, cihazınızdaki YouTube uygulamasında ya da tarayıcıda açılır.
- Sizin eklediğiniz IPTV sağlayıcısı, liste, EPG (XMLTV) ve yayın adresleri: sunucu/portal adresi, kullanıcı adı, parola ve (Stalker için) MAC adresi bu sağlayıcıya gönderilir.
- Uygulama güncellemesi: güncelleme varsa kurulum dosyası (APK) güncelleme sunucusundan indirilir.

C) Yalnızca cihazınızda kalan veriler:
- Kaynak bilgileri: liste adı ve türü, sunucu/M3U adresi, IPTV kullanıcı adı ve parolası, portal ve MAC adresi.
- Profil ve tercihler: profil adı, avatar, çocuk modu ayarı, profil PIN’inin SHA-256 özeti, favoriler, Listem, gizlenen ve kilitlenen kategoriler.
- İzleme ve ilerleme: son izlenenler ve kaldığınız yer.
- Ayarlar, EPG verisi ve görsel önbelleği.

D) Yazışmalar: Telegram veya e-posta ile satın alma, destek, iade, telif ve KVKK başvurularında paylaştığınız bilgiler (e-posta adresi, Telegram kullanıcı adı, cihaz tanımlayıcısı, seçilen paket, ödeme bildirimi veya dekontu, mesaj içeriği).

Uygulama içinde ödeme alınmaz; kart numarası gibi ödeme aracı bilgileri uygulamaya girilmez ve uygulama tarafından toplanmaz. Özel nitelikli kişisel veri bilerek işlenmez.

# 4. İşlenmeyen veya sunucuya gönderilmeyen veriler
Bozkurt IPTV Player:
- oynatılan video veya ses akışını kendi sunucusunda toplamaz veya kaydetmez;
- ad, e-posta, telefon, T.C. kimlik numarası gibi bilgileri uygulama içinde istemez (yalnızca sizinle yazışırsanız paylaştıklarınız);
- listelerinizi, IPTV hesap bilgilerinizi, favorilerinizi, izleme geçmişinizi ve profillerinizi sunucuya göndermez;
- GPS veya konum servislerini kullanmaz;
- reklam kimliğine erişmez; reklam, kullanım analitiği veya çökme raporlama kitaplığı içermez;
- ham Android kimliğini ve cihazınızın gerçek MAC adresini göndermez.

İnternet bağlantısının doğası gereği IP adresiniz; bağlandığınız IPTV sağlayıcısı, Cloudflare, TMDB, Cinemeta, Google/YouTube ve barındırma sağlayıcılarınca teknik olarak görülebilir.

# 5. İşleme amaçları
- Deneme ve Premium hakkınızı doğrulamak, cihazınıza tanımlamak ve deneme hakkının kötüye kullanımını önlemek;
- film/dizi bilgisi, afiş ve yapay zekâ asistanı gibi isteğe bağlı özellikleri sunmak;
- güncelleme sunmak ve sürüm uyumluluğunu sağlamak;
- satın alma, destek, iade, telif bildirimi ve KVKK başvurularını yürütmek;
- bilgi güvenliğini sağlamak; değiştirilmiş kopyaların kullanımını önlemek (bu kontroller cihazda yapılır, sonucu sunucuya gönderilmez);
- hukuki yükümlülükleri yerine getirmek ve bir hakkı tesis etmek, kullanmak veya korumak.

İzleme geçmişi, favoriler, profiller ve liste bilgileri sunucuya gönderilmediğinden davranışsal reklam, pazarlama profili veya özel nitelikli veri çıkarımı için kullanılmaz. Ticari elektronik ileti gönderilmez; gönderilmesi gündeme gelirse önceden ayrıca onayınız alınır.

# 6. Hukuki sebepler (KVKK m.5/2)
- Deneme, Premium, lisans doğrulama, film/dizi bilgisi, yapay zekâ ve güncelleme hizmetleri: m.5/2-c (sözleşmenin kurulması veya ifasıyla doğrudan ilgili olması).
- Satın alma ve ödeme kayıtlarının mevzuat gereği saklanması: m.5/2-ç (hukuki yükümlülük); kanunlarda öngörülen hâllerde m.5/2-a.
- Destek, telif ve uyuşmazlık süreçleri: m.5/2-c ve m.5/2-e (bir hakkın tesisi, kullanılması veya korunması).
- Sunucu erişim kayıtları, bilgi güvenliği ve deneme hakkının kötüye kullanımının önlenmesi: m.5/2-f (temel hak ve özgürlüklerinize zarar vermemek kaydıyla meşru menfaat).
- Yetkili makam talepleri: m.5/2-ç ve m.5/2-a.
- Açık rıza gerektiren yeni bir işlem olursa: KVKK m.5/1 uyarınca ayrı, belirli, bilgilendirmeye dayalı ve geri alınabilir açık rıza.

Sözleşmenin ifası veya başka bir kanuni şart kapsamındaki işlemler için gereksiz açık rıza istenmez.

# 7. Toplanma yöntemi
Kişisel verileriniz tamamen veya kısmen otomatik yollarla, elektronik ortamda:
- uygulamanın sunucumuzla otomatik bağlantılarından (lisans, film/dizi bilgisi, yapay zekâ, güncelleme);
- yapay zekâ asistanına yazdığınız metinlerden;
- Telegram veya e-posta ile bizimle kurduğunuz iletişimden;
- sunucu erişim kayıtlarından
elde edilir.

# 8. Kişisel verilerin aktarıldığı taraflar
Kişisel verileriniz satılmaz ve reklam amacıyla paylaşılmaz. Veri minimizasyonu ilkesiyle ve ilgili amaç için gerekli olduğu ölçüde:
- Cloudflare (sunucu altyapısı sağlayıcısı): lisans, vekil ve güncelleme sunucusunu çalıştırmak için, veri işleyen sıfatıyla;
- TMDB: film/dizi bilgisi için, sunucumuz üzerinden;
- Google: yapay zekâ özelliği için (Gemini) ve fragman oynatıldığında (YouTube);
- Cinemeta (Stremio): yedek film/dizi bilgisi için, doğrudan cihazınızdan;
- Telegram ve e-posta hizmet sağlayıcınız: yazışmalar için;
- yetkili kamu kurum ve kuruluşlarına, mahkemelere ve hukuki danışmanlara: hukuki yükümlülük veya bir hakkın tesisi, kullanılması ya da korunması için;
- hizmetin devri hâlinde yeni işletmeciye: size önceden bildirilmek kaydıyla
aktarılabilir.

Kendi IPTV veya medya sağlayıcınıza bağlantı, sizin talimatınızla doğrudan cihazınızdan yapılır. Bu sağlayıcı Bozkurt IPTV Player adına veri işleyen değildir; IP adresinizi, kendi erişim bilgilerinizi ve talep edilen medya adresini kendi kuralları kapsamında işleyebilir.

# 9. Yurt dışına veri aktarımı
Cloudflare, TMDB, Google, Stremio ve Telegram gibi sağlayıcıların sunucuları Türkiye dışında olabilir. Lisans ve vekil sunucusu Cloudflare’in küresel ağı üzerinde çalışır; verilerin hangi ülkede işleneceği bu ağa göre değişebilir. Bu nedenle ilgili özelliği kullandığınızda kişisel verileriniz, hizmetin sunulması için gerekli olduğu ölçüde yurt dışında işlenebilir.

Yurt dışına aktarımlar KVKK m.9 hükümlerine uygun olarak yapılır; aktarım mekanizması sağlayıcı bazında değerlendirilir. Film/dizi bilgisi ve yapay zekâ özellikleri isteğe bağlıdır; kullanmadığınızda bu sağlayıcılara veri gönderilmez.

Kendi seçtiğiniz IPTV sağlayıcısına doğrudan bağlanmanız, Bozkurt IPTV Player’ın o sağlayıcıyı veri işleyen olarak kullandığı anlamına gelmez. Kaynak sağlayıcının ülkesi ve gizlilik uygulamaları sizinle kaynak sağlayıcı arasındaki ilişkinin kapsamındadır.

# 10. Güvenlik
- Sunucuyla iletişim HTTPS ile yapılır. Lisans ve sürüm yanıtları sunucunun özel anahtarıyla dijital olarak imzalanır; uygulama imzası doğrulanmayan yanıtları reddeder.
- Film/dizi bilgisi ve yapay zekâ hizmetlerinin gerçek API anahtarları uygulamanın içinde bulunmaz, sunucuda tutulur.
- Profil PIN’i düz metin olarak değil, geri çevrilemez özet (SHA-256) olarak saklanır.
- Cihazdaki veriler uygulamanın özel depolama alanında tutulur; cihazınızı ekran kilidiyle korumanızı öneririz.
- “Telefondan liste yükle (QR)” özelliği kullanıldığında cihazda geçici bir yerel web sunucusu açılır. Yalnızca aynı Wi-Fi ağından, rastgele üretilen bir jetonla erişilir ve ilgili ekran kapatıldığında durdurulur. Bu yerel bağlantı şifrelenmemiştir (HTTP); bu özelliği yalnızca güvendiğiniz bir ağda kullanın.
- Veri sorumlusu lisans kayıtlarını (cihaz tanımlayıcısı, deneme ve paket bilgisi) görebilir; IPTV hesap bilgileriniz sunucumuzda bulunmadığı için bunlara erişemez.

# 11. Saklama ve imha
- Cihazınızdaki veriler: siz silene, uygulamayı kaldırana veya Ayarlar → “Tüm verileri sil” seçeneğini kullanana kadar cihazınızda kalır.
- Lisans kaydı (cihaz tanımlayıcısı, deneme başlangıcı, paket ve bitiş tarihi): deneme ve Premium ilişkisi sürdüğü sürece; deneme hakkının tekrar kullanılmasını önlemek için gerekli süre boyunca. Silme talebinde, yasal saklama yükümlülüğü olan kayıtlar hariç silinir; mevcut Premium ve deneme hakkınız sona erebilir.
- Satın alma ve ödeme kayıtları: ilgili mevzuatta öngörülen süre boyunca.
- Destek, telif, iade ve KVKK yazışmaları: talebin sonuçlanmasından sonra olası uyuşmazlıklar için mevzuattaki zamanaşımı süresi boyunca.
- Sunucu erişim kayıtları (IP adresi, tarih-saat, istek bilgisi): sunucu altyapı sağlayıcısının kayıt politikasına göre sınırlı bir süre.

Saklama süresi sona eren veriler, Kişisel Verilerin Silinmesi, Yok Edilmesi veya Anonim Hale Getirilmesi Hakkında Yönetmelik uyarınca silinir, yok edilir veya anonim hâle getirilir. Ayrıntılar “Hesap ve Veri Silme Politikası”nda açıklanır.

# 12. KVKK kapsamındaki haklarınız
KVKK m.11 uyarınca:
- kişisel verilerinizin işlenip işlenmediğini öğrenme;
- işlenmişse buna ilişkin bilgi talep etme;
- işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme;
- yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme;
- eksik veya yanlış işlenmişse düzeltilmesini isteme;
- KVKK m.7’deki şartlar çerçevesinde silinmesini veya yok edilmesini isteme;
- düzeltme, silme veya yok etme işlemlerinin verilerin aktarıldığı üçüncü kişilere bildirilmesini isteme;
- münhasıran otomatik sistemlerle analiz edilmesi suretiyle aleyhinize bir sonucun ortaya çıkmasına itiraz etme;
- kanuna aykırı işleme sebebiyle zarara uğramanız hâlinde zararın giderilmesini talep etme
haklarına sahipsiniz.

# 13. Başvuru yöntemi
Başvurunuzu, Veri Sorumlusuna Başvuru Usul ve Esasları Hakkında Tebliğ’e uygun olarak akincilartechnology@gmail.com adresine “KVKK İlgili Kişi Başvurusu” konulu e-postayla iletebilirsiniz. Islak imzalı yazılı başvuru yapmak isterseniz, başvurunuzu gönderebileceğiniz posta adresi aynı e-posta adresine yazmanız hâlinde size bildirilir.

Başvuruda; ad-soyad, yazılı başvurularda imza, T.C. kimlik numarası (yabancılar için uyruk ile pasaport veya kimlik numarası), tebligata esas yerleşim yeri veya iş yeri adresi, varsa bildirime esas e-posta adresi ve telefon numarası ve talep konusu bulunmalıdır. Uygulamadaki kaydınızı bulabilmemiz için cihaz tanımlayıcınızı da belirtmeniz gerekebilir. Başvuru vekil aracılığıyla yapılıyorsa yetki belgesi eklenmelidir.

Başvurular, talebin niteliğine göre en kısa sürede ve en geç 30 gün içinde ücretsiz olarak sonuçlandırılır. İşlemin ayrıca bir maliyet gerektirmesi hâlinde yalnızca Kişisel Verileri Koruma Kurulunca belirlenen tarifedeki ücret alınabilir.

Başvurunuzun reddedilmesi, verilen cevabın yetersiz bulunması veya süresinde cevap verilmemesi hâllerinde; cevabı öğrendiğiniz tarihten itibaren 30 gün ve her hâlde başvuru tarihinden itibaren 60 gün içinde Kişisel Verileri Koruma Kuruluna şikâyette bulunabilirsiniz.

# 14. Çocuklar ve çocuk modu
Bozkurt IPTV Player çocuklara yönelik bağımsız bir hizmet değildir; satın alma ve destek yazışmalarını yetişkinlerin yapması gerekir. Çocuk modu, cihazı yöneten yetişkinin kendi cihazında kullandığı bir ebeveyn denetimi aracıdır. Çocuk profiline ilişkin bilgiler yalnızca cihazda tutulur ve sunucuya gönderilmez. Profil adı olarak çocuğu doğrudan tanımlayan gereksiz bilgi kullanmamanızı öneririz.

Bir çocuğa ait verinin yetkisiz biçimde işlendiğini düşünen veli veya vasi, akincilartechnology@gmail.com adresinden silme ya da inceleme talebinde bulunabilir.

# 15. Otomatik karar verme, reklam ve izleme
- Deneme süresinin bitmesi ve Premium durumunun sunucudaki kayda göre uygulanması otomatik işlenir. Bir hata olduğunu düşünüyorsanız yukarıdaki yöntemle itiraz edebilirsiniz.
- Yapay zekâ asistanı yalnızca arama ve öneri üretir; hakkınızda hukuki veya benzer ölçüde önemli sonuç doğuran bir karar vermez. Üretilen sonuçlar hatalı olabilir.
- İzleme geçmişi, favoriler, profiller ve listeler davranışsal reklam hedeflemesi veya özel nitelikli bilgi çıkarımı için kullanılmaz. Uygulamada reklam veya izleme (tracking) amaçlı üçüncü taraf yazılım kitaplığı yoktur.

# 16. Değişiklikler ve iletişim
Veri kategorileri, amaçları, alıcıları veya hukuki sebepleri değişirse bu metin, ilgili yeni işlem başlamadan önce güncellenir ve gerektiğinde uygulamada size yeniden sunulur. Açık rıza gerektiren yeni bir işlem ayrıca onayınıza sunulur.

Veri sorumlusu: Tolga Vural — Bozkurt IPTV Player
KVKK ve ilgili kişi başvuruları: akincilartechnology@gmail.com
Satın alma ve destek: Telegram @giyotinX''',
    r'''Version: 2026.12.20-4
Effective date: 20 December 2026

This notice is prepared under Article 10 of the Turkish Personal Data Protection Law No. 6698 (“KVKK”) and the Communiqué on the Procedures and Principles to be Followed in Fulfilling the Obligation to Inform, to inform you when your personal data is obtained. Reading this notice or continuing from the acceptance screen only shows that you have been informed; it does not mean you have given explicit consent to any processing that requires it.

# 1. Data controller
Under the KVKK, your personal data is processed by Tolga Vural (“Bozkurt IPTV Player”) as the data controller, within the scope described below.
- Address: Küçükçekmece / Istanbul, Türkiye
- KVKK and data subject requests, copyright notices and support: akincilartechnology@gmail.com
- Purchases and support (Telegram): @giyotinX

# 2. Nature of the service
Bozkurt IPTV Player is only an independent media player. It does not provide, sell or rebroadcast channels, live streams, movies, series, IPTV subscriptions, M3U lists, Xtream or Stalker accounts, or stream servers.

You do not need to create a membership or account, or give an email address or phone number, to use the App. The lists, IPTV account details, profiles, favorites and watch history you add stay on your device and are not sent to Bozkurt IPTV Player servers.

The media you play is sent directly between the source you added and your device. Bozkurt IPTV Player servers do not host, record or see the stream being played.

# 3. Categories of personal data processed
Data is processed only when you use the related feature.

A) Data sent to or created on the Bozkurt IPTV Player server (license and proxy server):
- Device identifier: a device-specific code derived from the Android ID (ANDROID_ID) by one-way hashing (SHA-256). It is shown in a MAC-address format but is not your device’s real network MAC address. The raw Android ID is not sent to the server. It is also included in your purchase message.
- Trial and Premium information: trial start and end time, plan type, expiry date and verification time. The server’s digitally signed response is also stored on your device.
- Movie/series information requests: the title or IMDb/TMDB ID of the content you look at, search phrase, language (Turkish/English) and device identifier, used to fetch posters, summaries and cast. Requests are forwarded to TMDB through our server.
- AI assistant: the text you type into the assistant; candidate movie/series titles from your list used to produce ratings and suggestions; and the device identifier. Requests are forwarded to Google Gemini through our server. If you enter your own Gemini key, requests go directly to Google without passing through our server, and your key is stored only on your device.
- Update check: a version query (contains no personal identifier).
- Connection logs: for all of the above, technical data such as IP address, request time and request address is visible in the server infrastructure.

B) Requests sent directly from your device to third parties:
- Cinemeta (Stremio): the IMDb ID or searched title for fallback movie/series information; your IP address.
- Image servers: your IP address when posters, backgrounds and cast images are downloaded.
- YouTube: when you tap the trailer button, a YouTube search or trailer link for the content title opens in the YouTube app or browser on your device.
- The IPTV provider, list, EPG (XMLTV) and stream addresses you add: the server/portal address, username, password and (for Stalker) MAC address are sent to that provider.
- App update: if an update is available, the installation file (APK) is downloaded from the update server.

C) Data that stays only on your device:
- Source details: list name and type, server/M3U address, IPTV username and password, portal and MAC address.
- Profiles and preferences: profile name, avatar, kids mode setting, the SHA-256 hash of the profile PIN, favorites, My List, hidden and locked categories.
- Viewing and progress: recently watched items and where you left off.
- Settings, EPG data and image cache.

D) Correspondence: information you share by Telegram or email in purchase, support, refund, copyright and KVKK requests (email address, Telegram username, device identifier, chosen plan, payment notice or receipt, message content).

No payments are taken inside the App; payment instrument details such as card numbers are not entered into or collected by the App. Special categories of personal data are not knowingly processed.

# 4. Data not processed or not sent to the server
Bozkurt IPTV Player:
- does not collect or record the video or audio stream being played on its own server;
- does not ask for your name, email, phone number or national ID number inside the App (only what you share if you write to us);
- does not send your lists, IPTV account details, favorites, watch history or profiles to the server;
- does not use GPS or location services;
- does not access the advertising ID, and contains no advertising, usage analytics or crash-reporting library;
- does not send the raw Android ID or your device’s real MAC address.

By the nature of an internet connection, your IP address may technically be visible to the IPTV provider you connect to, Cloudflare, TMDB, Cinemeta, Google/YouTube and hosting providers.

# 5. Purposes of processing
- Verifying your trial and Premium rights, assigning them to your device and preventing abuse of the trial;
- providing optional features such as movie/series information, posters and the AI assistant;
- delivering updates and ensuring version compatibility;
- handling purchases, support, refunds, copyright notices and KVKK requests;
- ensuring information security and preventing use of modified copies (these checks run on the device and their result is not sent to the server);
- fulfilling legal obligations and establishing, exercising or protecting a right.

Because watch history, favorites, profiles and list details are not sent to the server, they are not used for behavioral advertising, marketing profiles or inferring special-category data. No commercial electronic messages are sent; if this ever becomes relevant, your separate prior consent will be requested.

# 6. Legal bases (KVKK Art. 5/2)
- Trial, Premium, license verification, movie/series information, AI and update services: Art. 5/2-c (processing directly related to the establishment or performance of a contract).
- Retention of purchase and payment records as required by law: Art. 5/2-ç (legal obligation); Art. 5/2-a where provided for by law.
- Support, copyright and dispute processes: Art. 5/2-c and Art. 5/2-e (establishment, exercise or protection of a right).
- Server access logs, information security and prevention of trial abuse: Art. 5/2-f (legitimate interests, provided your fundamental rights and freedoms are not harmed).
- Requests of competent authorities: Art. 5/2-ç and Art. 5/2-a.
- If a new processing activity requires explicit consent: separate, specific, informed and withdrawable explicit consent under KVKK Art. 5/1.

Unnecessary explicit consent is not requested for processing carried out to perform a contract or under another legal condition.

# 7. Method of collection
Your personal data is obtained wholly or partly by automatic means, in electronic form, from:
- the App’s automatic connections to our server (license, movie/series information, AI, updates);
- the text you type into the AI assistant;
- your communication with us by Telegram or email;
- server access logs.

# 8. Parties to whom personal data is transferred
Your personal data is not sold or shared for advertising. Following the principle of data minimization and only as far as needed for the relevant purpose, it may be transferred to:
- Cloudflare (server infrastructure provider): to run the license, proxy and update server, as a data processor;
- TMDB: for movie/series information, through our server;
- Google: for the AI feature (Gemini) and when a trailer is played (YouTube);
- Cinemeta (Stremio): for fallback movie/series information, directly from your device;
- Telegram and your email service provider: for correspondence;
- competent public authorities, courts and legal advisors: to meet a legal obligation or to establish, exercise or protect a right;
- a new operator if the service is transferred: provided you are notified in advance.

Connections to your own IPTV or media provider are made directly from your device on your instruction. That provider does not process data on behalf of Bozkurt IPTV Player; it may process your IP address, your own access details and the requested media address under its own rules.

# 9. Transfers abroad
The servers of providers such as Cloudflare, TMDB, Google, Stremio and Telegram may be outside Türkiye. The license and proxy server runs on Cloudflare’s global network, so the country where data is processed may vary with that network. When you use the related feature, your personal data may therefore be processed abroad as far as needed to provide the service.

Transfers abroad are made in accordance with KVKK Art. 9; the transfer mechanism is assessed provider by provider. The movie/series information and AI features are optional; if you do not use them, no data is sent to these providers.

Connecting directly to the IPTV provider you chose does not mean Bozkurt IPTV Player uses that provider as its data processor. The provider’s country and privacy practices fall within your relationship with that provider.

# 10. Security
- Communication with the server uses HTTPS. License and version responses are digitally signed with the server’s private key; the App rejects responses whose signature cannot be verified.
- The real API keys for the movie/series information and AI services are not inside the App; they are kept on the server.
- The profile PIN is stored not in plain text but as an irreversible hash (SHA-256).
- Data on the device is kept in the App’s private storage; we recommend protecting your device with a screen lock.
- When “Upload list from phone (QR)” is used, a temporary local web server is opened on the device. It is reachable only from the same Wi-Fi network with a randomly generated token and is stopped when that screen is closed. This local connection is not encrypted (HTTP); use this feature only on a network you trust.
- The data controller can see license records (device identifier, trial and plan information) but cannot access your IPTV account details because they are not on our server.

# 11. Retention and destruction
- Data on your device: stays on your device until you delete it, uninstall the App or use Settings → “Delete all data”.
- License record (device identifier, trial start, plan and expiry date): for as long as the trial and Premium relationship lasts, and for the period needed to prevent re-use of the trial. On a deletion request it is deleted, except records that must be retained by law; your existing Premium and trial rights may end.
- Purchase and payment records: for the period required by the relevant legislation.
- Support, copyright, refund and KVKK correspondence: after the request is concluded, for the statute-of-limitations period required for possible disputes.
- Server access logs (IP address, date-time, request information): for a limited period according to the server infrastructure provider’s logging policy.

Data whose retention period has ended is deleted, destroyed or anonymized under the Regulation on the Deletion, Destruction or Anonymization of Personal Data. Details are explained in the “Account and Data Deletion” policy.

# 12. Your rights under the KVKK
Under KVKK Art. 11 you have the right to:
- learn whether your personal data is processed;
- request information if it has been processed;
- learn the purpose of processing and whether it is used accordingly;
- know the third parties to whom it is transferred in Türkiye or abroad;
- request correction if it is incomplete or incorrect;
- request deletion or destruction within the conditions of KVKK Art. 7;
- request that correction, deletion or destruction be notified to third parties to whom the data was transferred;
- object to an unfavorable result arising from analysis exclusively by automated systems;
- claim compensation for damage caused by unlawful processing.

# 13. How to apply
You can send your application, in accordance with the Communiqué on the Procedures and Principles of Applications to the Data Controller, by email to akincilartechnology@gmail.com with the subject “KVKK Data Subject Request”. If you prefer a written application with a wet signature, the postal address to send it to will be given if you write to the same email address.

The application must include your name and surname, your signature for written applications, your Turkish ID number (nationality and passport or ID number for foreigners), your residence or workplace address for notification, your email address and phone number if any, and the subject of your request. We may also ask for your device identifier so that we can find your record in the App. If the application is made through a representative, a power of attorney must be attached.

Applications are concluded free of charge as soon as possible and within 30 days at the latest, depending on the nature of the request. If the process requires a separate cost, only the fee in the tariff set by the Personal Data Protection Board may be charged.

If your application is rejected, the answer is insufficient or no answer is given in time, you may file a complaint with the Personal Data Protection Board within 30 days of learning the answer and in any case within 60 days of the application date.

# 14. Children and kids mode
Bozkurt IPTV Player is not an independent service directed at children; purchase and support correspondence must be made by adults. Kids mode is a parental-control tool used by the adult who manages the device, on their own device. Information about a kids profile is kept only on the device and is not sent to the server. We recommend not using unnecessary information that directly identifies a child as a profile name.

A parent or guardian who believes a child’s data has been processed without authorization can request deletion or review at akincilartechnology@gmail.com.

# 15. Automated decisions, advertising and tracking
- The end of the trial period and the Premium status being applied according to the server record are processed automatically. If you think there is an error, you can object using the method above.
- The AI assistant only produces searches and suggestions; it does not make decisions about you that have legal or similarly significant effects. Its results may be inaccurate.
- Watch history, favorites, profiles and lists are not used for behavioral ad targeting or for inferring special-category information. The App contains no third-party software library for advertising or tracking.

# 16. Changes and contact
If the data categories, purposes, recipients or legal bases change, this notice is updated before the new processing begins and, where necessary, presented to you again in the App. A new processing activity that requires explicit consent is put to you separately.

Data controller: Tolga Vural — Bozkurt IPTV Player
KVKK and data subject requests: akincilartechnology@gmail.com
Purchases and support: Telegram @giyotinX''',
  ),
  'iade': _LegalDoc(
    'Abonelik İptal ve İade Politikası',
    'Cancellation and Refund Policy',
    r'''BOZKURT IPTV PLAYER ABONELİK İPTAL VE İADE POLİTİKASI

Sürüm: 2026.12.20-4
Son güncelleme ve yürürlük tarihi: 20 Aralık 2026
İşletmeci ve geliştirici: Tolga Vural, Küçükçekmece / İstanbul
Destek ve iade talepleri: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX

# 1. Politikanın kapsamı
Bu politika, Bozkurt IPTV Player’ın (“Uygulama”) Premium planlarının satın alınması, süresi, cihaza tanımlanması, iptali ve iadesiyle ilgili esasları açıklar. Kullanım Koşullarının ve Gizlilik Politikasının tamamlayıcı parçasıdır.

# 2. Premium yalnızca yazılım özellikleridir
Bozkurt IPTV Player Premium, Uygulamada Premium olarak belirtilen yazılım ve kullanıcı deneyimi özelliklerinin kilidini açar. Hangi özelliklerin Premium kapsamında olduğu Uygulamadaki Premium ekranında gösterilir. Premium satın alma:
- televizyon kanalı, canlı yayın, film veya dizi sağlamaz;
- IPTV aboneliği, yayın paketi, M3U listesi, Xtream hesabı veya sunucu erişimi içermez;
- kullanıcının kendi kaynağındaki içerik üzerinde lisans veya kullanım hakkı vermez.

Kullanıcı, oynatacağı kaynağı ve gerekli içerik aboneliğini Bozkurt IPTV Player’dan bağımsız olarak ve hukuka uygun biçimde edinir. Premium’un Telegram üzerinden satılması, işletmecinin IPTV veya içerik sattığı anlamına gelmez.

# 3. Planlar, fiyatlar ve ödeme
Premium şu biçimlerde sunulabilir:
- Aylık plan: satın alındığı tarihten itibaren bir ay geçerlidir.
- Yıllık plan: satın alındığı tarihten itibaren bir yıl geçerlidir.
- Ömür boyu plan: tek seferlik ödemeyle alınır. Bozkurt IPTV Player’ın sunulmaya devam ettiği süre boyunca geçerlidir; kişinin ömrüne bağlı bir taahhüt değildir.

Geçerli planlar ve fiyatlar Uygulamadaki Premium ekranında gösterilir ve ödeme öncesinde Telegram üzerinden sizinle teyit edilir. Plan ve fiyatlar kampanyaya göre değişebilir.

Satın alma Uygulamadan Telegram üzerinden (@giyotinX) yapılır. Uygulamanın içinde kart numarası, kart güvenlik kodu veya başka bir ödeme aracı bilgisi alınmaz. Ödeme sonrası Premium’un cihazınıza tanımlanması birkaç dakika sürebilir.

# 4. Yenileme
Satın alma Telegram üzerinden elle yapıldığı için Premium planları otomatik yenilenmez; kayıtlı kartınızdan veya hesabınızdan kendiliğinden tahsilat yapılmaz. Aylık veya yıllık planın süresi dolduğunda Premium sona erer. Devam etmek isterseniz yeni bir satın alma yapmanız gerekir. Ömür boyu planda yenileme yoktur.

# 5. Deneme süresi, kampanyalar ve hediye Premium
Uygulama, ilk kullanımdan itibaren bir deneme süresi sunar. Deneme süresi ve kalan gün Uygulamada gösterilir; süre bitince Premium yoksa Uygulama kilitlenir. Deneme süresi bedelsizdir, ücretli bir plana kendiliğinden dönüşmez ve iade konusu olmaz.

Deneme hakkı cihaza tanımlıdır; Uygulamayı silip yeniden yüklemek veya “Tüm verileri sil” seçeneğini kullanmak deneme süresini sıfırlamaz. Kampanya hakkı nakde çevrilemez ve devredilemez. İşletmeci tarafından bedelsiz tanımlanan promosyon veya hediye Premium süreleri süresi sonunda kendiliğinden sona erer ve iade konusu olmaz.

# 6. İptal ve Premium’un sona ermesi
Premium otomatik yenilenmediği için iptal edilecek bir abonelik bulunmaz; kullanmayı dilediğiniz zaman bırakabilirsiniz. Ödenen dönem sonuna kadar Premium özelliklerini kullanmaya devam edersiniz. Dönem ortasında kullanımı bırakmak veya Uygulamayı cihazdan kaldırmak, kalan süre için kısmi ya da orantılı iade veya kredi hakkı doğurmaz; emredici tüketici haklarınız saklıdır.

Premium durumu Uygulama tarafından düzenli olarak sunucuyla doğrulanır. Son başarılı doğrulamadan sonra internet bağlantısı yoksa Premium sınırlı bir süre (şu an 7 gün) çevrimdışı çalışır; bu süre dolarsa yeniden doğrulama için internete bağlanmanız gerekir.

# 7. Cihaza bağlı kullanım ve cihaz değişikliği
Bozkurt IPTV Player’da hesap veya üyelik yoktur; Premium hakkı hesaba değil, Premium ekranında “cihaz kimliği” olarak görünen cihaz tanımlayıcısına tanımlanır. Premium yalnızca satın alma sırasında bildirilen cihazda geçerlidir.

Premium’u başka bir cihaza aktarmak istiyorsanız akincilartechnology@gmail.com adresine veya Telegram üzerinden destek isteyebilirsiniz. Taşıma talepleri, kalan süre korunarak ve kötüye kullanım kontrolünden sonra işletmeci tarafından değerlendirilir. Premium hakkı satılamaz, kiralanamaz ve yetkisiz kişilerle paylaşılamaz.

# 8. Yeniden kurulum ve kurtarma
Uygulamayı silip yeniden yüklemek, “Tüm verileri sil” seçeneğini kullanmak veya Uygulamayı güncellemek Premium hakkınızı kaldırmaz; hak sunucuda cihaz kimliğinize tanımlıdır. Yeniden kurulumdan sonra internete bağlandığınızda Premium otomatik olarak doğrulanır. Premium görünmüyorsa Premium ekranındaki “yeniden doğrula” seçeneğini kullanın, hâlâ görünmüyorsa cihaz kimliğinizi bize iletin.

Cihazınızı değiştirirseniz veya cihazın kimliği değişirse (ör. fabrika ayarlarına dönmeyle) cihaz kimliği değişebilir; bu durumda 7. bölümdeki taşıma talebi yapılmalıdır.

# 9. Paylaşım
Premium, Aile Paylaşımı veya benzeri bir paylaşım özelliği içermez. Bir Premium hakkı yalnızca tanımlandığı cihazda kullanılır; başka cihazlarda kullanım için ayrı Premium veya onaylı bir taşıma gerekir.

# 10. İadeler
Premium, satın alma ve aktivasyonla birlikte elektronik ortamda anında ifa edilen bir dijital hizmettir. Türkiye’de Mesafeli Sözleşmeler Yönetmeliği’nin 15. maddesi uyarınca elektronik ortamda anında ifa edilen hizmetlerde ve tüketiciye anında teslim edilen gayrimaddi mallarda cayma hakkı kullanılamaz. Bu nedenle Premium cihazınıza tanımlandıktan sonra, aşağıdaki durumlar dışında iade yapılmaz. Bulunduğunuz ülkenin emredici tüketici hukuku saklıdır.

İade talep edebileceğiniz durumlar:
- ödemenizi yaptığınız hâlde Premium cihazınıza tanımlanmadıysa ve sorun giderilemediyse;
- aynı plan için mükerrer (çift) ödeme yaptıysanız;
- hatalı cihaz kimliği veya yanlış plan nedeniyle yapılan ödeme, Premium kullanılmadan düzeltilemediyse;
- Premium’un temel özelliklerini kullanılamaz kılan ve makul sürede giderilemeyen teknik bir sorun varsa.

İade talebi için; Telegram kullanıcı adınızı veya e-posta adresinizi, cihaz kimliğinizi, planı, ödeme tarihini ve dekontu paylaşın. Talep incelendikten sonra uygun bulunan iade, mümkünse ödemenin yapıldığı yöntemle ve en kısa sürede yapılır. Bir iade onaylandığında ilgili Premium hakkı sona erdirilebilir veya geri alınabilir.

Ödemeniz bir banka, ödeme kuruluşu veya platform üzerinden yapıldıysa itiraz, ters ibraz ve benzeri haklarınız ilgili kuruluşun kurallarına göre saklıdır.

# 11. Fiyat ve plan değişiklikleri
Plan, fiyat veya Premium’un içerdiği yazılım özellikleri değiştirilebilir. Fiyat değişikliği yalnızca değişiklikten sonraki yeni satın almalara uygulanır; ödenmiş bir dönemin fiyatı geriye dönük değişmez. Ödenmiş bir dönemde Premium’un temel niteliğini ortadan kaldıran bir değişiklik yapılması hâlinde vazgeçilemez tüketici haklarınız saklıdır.

# 12. Hizmetin askıya alınması
Kullanım Koşullarının ağır veya tekrarlanan biçimde ihlali (ör. deneme veya Premium kontrollerini atlatmak, Premium’u satmak ya da paylaşmak, korsan içerik ticareti) hâlinde ilgili cihazın deneme veya Premium lisansı askıya alınabilir ya da sonlandırılabilir. Kullanım Koşullarının ihlali nedeniyle yapılan askıya alma, ödenmiş dönem için iade hakkı doğurmaz. Emredici hukuk uyarınca size tanınan iade ve başvuru haklarınız ile itiraz yolunuz saklıdır.

# 13. İletişim
Satın alma, aktivasyon, cihaz değişikliği ve iade talepleri için:
Satıcı ve işletmeci: Tolga Vural, Küçükçekmece / İstanbul
E-posta: akincilartechnology@gmail.com
Telegram: @giyotinX''',
    r'''BOZKURT IPTV PLAYER SUBSCRIPTION CANCELLATION AND REFUND POLICY

Version: 2026.12.20-4
Last updated and effective: 20 December 2026
Operator and developer: Tolga Vural, Küçükçekmece / Istanbul
Support and refund requests: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX

# 1. Scope of this policy
This policy explains the rules on purchasing, duration, activation on your device, cancellation and refunds for the Premium plans of Bozkurt IPTV Player (the “App”). It is a complementary part of the Terms of Use and the Privacy Policy.

# 2. Premium is software features only
Bozkurt IPTV Player Premium unlocks the software and user-experience features marked as Premium in the App. Which features are covered is shown on the Premium screen in the App. A Premium purchase:
- does not provide television channels, live broadcasts, movies or series;
- does not include an IPTV subscription, broadcast package, M3U list, Xtream account or server access;
- does not grant any license or right to use content on the user’s own source.

The user obtains the source they will play and any required content subscription independently of Bozkurt IPTV Player and in a lawful manner. The sale of Premium through Telegram does not mean the operator sells IPTV or content.

# 3. Plans, prices and payment
Premium may be offered in these forms:
- Monthly plan: valid for one month from the date of purchase.
- Yearly plan: valid for one year from the date of purchase.
- Lifetime plan: obtained with a one-time payment. It is valid for as long as Bozkurt IPTV Player continues to be offered; it is not a commitment tied to a person’s lifetime.

Current plans and prices are shown on the Premium screen in the App and are confirmed with you via Telegram before payment. Plans and prices may vary with campaigns.

Purchases are made from the App via Telegram (@giyotinX). No card number, card security code or other payment instrument information is collected inside the App. After payment, activating Premium on your device may take a few minutes.

# 4. Renewal
Because purchases are made manually through Telegram, Premium plans do not renew automatically; no charge is made automatically to a saved card or account. When a monthly or yearly plan ends, Premium ends. If you wish to continue, you need to make a new purchase. There is no renewal on the lifetime plan.

# 5. Trial period, campaigns and gift Premium
The App offers a trial period from first use. The trial period and remaining days are shown in the App; when it ends and there is no Premium, the App is locked. The trial is free of charge, does not convert into a paid plan on its own and is not subject to refund.

The trial entitlement is tied to the device; deleting and reinstalling the App or using “Delete all data” does not reset the trial. A campaign entitlement cannot be converted to cash or transferred. Promotional or gift Premium periods granted free of charge by the operator end on their own when they expire and are not subject to refund.

# 6. Cancellation and end of Premium
Because Premium does not renew automatically, there is no subscription to cancel; you may stop using it at any time. You can keep using Premium features until the end of the paid period. Stopping use mid-period or removing the App from your device does not create a right to a partial or pro-rata refund or credit for the remaining time; your mandatory consumer rights are reserved.

The App regularly verifies Premium status with the server. If there is no internet connection after the last successful verification, Premium works offline for a limited time (currently 7 days); after that you need to connect to the internet to verify again.

# 7. Device-based use and changing devices
Bozkurt IPTV Player has no account or membership; Premium is assigned not to an account but to the device identifier shown as the “device ID” on the Premium screen. Premium is valid only on the device reported at the time of purchase.

If you want to move Premium to another device, you can ask for support at akincilartechnology@gmail.com or via Telegram. Transfer requests are assessed by the operator, preserving the remaining time and after an abuse check. Premium cannot be sold, rented or shared with unauthorized persons.

# 8. Reinstallation and recovery
Deleting and reinstalling the App, using “Delete all data” or updating the App does not remove your Premium entitlement; it is assigned to your device ID on the server. After reinstalling, Premium is verified automatically when you connect to the internet. If Premium does not appear, use the “verify again” option on the Premium screen; if it still does not appear, send us your device ID.

If you change your device or the device’s identifier changes (for example after a factory reset), the device ID may change; in that case a transfer request under section 7 should be made.

# 9. Sharing
Premium does not include Family Sharing or any similar sharing feature. A Premium entitlement is used only on the device it is assigned to; using it on other devices requires a separate Premium or an approved transfer.

# 10. Refunds
Premium is a digital service performed instantly in electronic form upon purchase and activation. Under Article 15 of the Distance Contracts Regulation in Türkiye, the right of withdrawal cannot be exercised for services performed instantly in electronic form and intangible goods delivered instantly to the consumer. Therefore, once Premium is activated on your device, no refund is made except in the cases below. Mandatory consumer law of your country is reserved.

Cases in which you may request a refund:
- you paid but Premium was not activated on your device and the problem could not be resolved;
- you made a duplicate payment for the same plan;
- a payment made for a wrong device ID or the wrong plan could not be corrected without Premium being used;
- a technical problem makes the core Premium features unusable and cannot be fixed within a reasonable time.

For a refund request, share your Telegram username or e-mail address, device ID, the plan, the payment date and the receipt. After the request is reviewed, an approved refund is made, where possible, by the payment method used and as soon as possible. When a refund is approved, the related Premium entitlement may be ended or revoked.

If your payment was made through a bank, payment institution or platform, your rights to dispute, chargeback and similar are reserved under that institution’s rules.

# 11. Price and plan changes
Plans, prices or the software features included in Premium may change. A price change applies only to new purchases made after the change; the price of a period already paid does not change retroactively. If a change removes the essential nature of Premium during a paid period, your non-waivable consumer rights are reserved.

# 12. Suspension of service
In case of serious or repeated violation of the Terms of Use (for example bypassing trial or Premium checks, selling or sharing Premium, or trading pirated content), the trial or Premium license of the relevant device may be suspended or terminated. A suspension due to a violation of the Terms of Use does not create a right to a refund for the paid period. Your refund and complaint rights and your right to object under mandatory law are reserved.

# 13. Contact
For purchases, activation, device changes and refund requests:
Seller and operator: Tolga Vural, Küçükçekmece / Istanbul
E-mail: akincilartechnology@gmail.com
Telegram: @giyotinX''',
  ),
  'silme': _LegalDoc(
    'Hesap ve Veri Silme Politikası',
    'Account and Data Deletion',
    r'''# Cihazınızdaki veriler
Ayarlar → “Tüm verileri sil” seçeneği hesapları, profilleri, favorileri ve ayarları cihazınızdan kalıcı olarak siler.

# Cihaz kaydı
Lisans sunucusundaki cihaz kaydınızın silinmesini istiyorsanız akincilartechnology@gmail.com adresine e-posta ile talep iletin. Yasal saklama yükümlülüğü olan kayıtlar dışında talebiniz makul süre içinde yerine getirilir.

# Not
Cihaz kaydı silinirse mevcut Premium ve deneme hakkınız da sona erebilir.''',
    r'''# Data on your device
Settings → “Delete all data” permanently deletes accounts, profiles, favorites and settings from your device.

# Device record
To have your device record on the license server deleted, send a request by email to akincilartechnology@gmail.com. Except for records that must be retained by law, your request will be fulfilled within a reasonable time.

# Note
If your device record is deleted, your existing Premium and trial rights may also end.''',
  ),
  'telif': _LegalDoc(
    'Telif Hakkı ve İçerik Politikası',
    'Copyright and Content Policy',
    r'''BOZKURT IPTV PLAYER TELİF HAKKI VE İÇERİK POLİTİKASI

Sürüm: 2026.12.20-4
Son güncelleme ve yürürlük tarihi: 20 Aralık 2026
İşletmeci ve geliştirici: Tolga Vural, Küçükçekmece / İstanbul
Telif bildirimleri ve destek: akincilartechnology@gmail.com

# Kısa telif hakkı uyarısı
Bozkurt IPTV Player yalnızca bağımsız bir medya oynatıcısıdır. Uygulama boş olarak sunulur; hiçbir kanal, canlı yayın, film, dizi, video, ses, oynatma listesi, IPTV aboneliği, yayın hesabı, sunucu bilgisi veya içerik sağlayıcısı sunmaz, satmaz, önermez ya da tanıtmaz.

Uygulamada görüntülenen ve oynatılan içerikler, kullanıcının kendi iradesiyle eklediği üçüncü taraf kaynaktan gelir. Medya akışı, ilgili kaynak ile kullanıcının cihazı arasında doğrudan gerçekleşir; Bozkurt IPTV Player sunucuları oynatılabilir medyayı barındırmaz, yayınlamaz, yeniden iletmez veya dağıtmaz. Premium satın alma yalnızca yazılım özelliklerinin kilidini açar ve hiçbir içerik ya da yayın aboneliği içermez.

Kullanıcı, eklediği kaynağa ve oynattığı içeriğe erişmek için gerekli hak, lisans ve izinlere sahip olduğunu; kaynağın koşullarına ve yürürlükteki hukuka uyacağını kabul eder. Kanal adları, eserler, logolar, afişler, görseller, program bilgileri ve markalar ilgili hak sahiplerine aittir. Bunların Uygulamada teknik olarak gösterilmesi, Bozkurt IPTV Player ile hak sahibi arasında sponsorluk, onay, lisans veya ortaklık bulunduğu anlamına gelmez.

Hak sahibi bildirimleri, aşağıdaki ayrıntılı politikada belirtilen bilgilerle birlikte akincilartechnology@gmail.com adresine gönderilmelidir.

# 1. Amaç ve kapsam
Bu Telif Hakkı ve İçerik Politikası (“Politika”), Tolga Vural tarafından geliştirilen ve işletilen Bozkurt IPTV Player uygulamasının Android TV, Android telefon ve Android tablet sürümleri ile bunlara bağlı deneme, Premium ve destek hizmetleri için geçerlidir.

Politikanın amacı; Bozkurt IPTV Player’ın yalnızca teknik bir medya oynatıcısı olduğunu, üçüncü taraf medya kaynaklarının Uygulamayla ilişkisini, kullanıcıların hukuka uygun kullanım yükümlülüklerini ve hak sahiplerinin bildirim yöntemini açıkça belirlemektir.

Bu Politika; Kullanım Koşulları, Gizlilik Politikası ve KVKK Aydınlatma Metni ile birlikte okunmalıdır. Kişisel verilerin işlenmesine ilişkin ayrıntılar bu Politikanın değil, Gizlilik Politikası ile KVKK Aydınlatma Metninin konusudur.

# 2. Hizmetin niteliği: bağımsız ve içeriği bulunmayan medya oynatıcısı
Bozkurt IPTV Player, kullanıcıların hukuka uygun biçimde erişme ve kullanma hakkına sahip oldukları kendi medya kaynaklarını düzenlemelerine ve oynatmalarına yarayan teknik bir yazılımdır. Uygulama ilk kurulumda boş gelir ve kullanıcı kendi kaynak bilgilerini eklemeden oynatılabilir bir katalog oluşturmaz.

Bozkurt IPTV Player:
- kanal, canlı yayın, film, dizi, video, ses veya başka bir oynatılabilir görsel-işitsel içerik sağlamaz;
- hazır oynatma listesi, ortak katalog veya herkese açık içerik kütüphanesi bulundurmaz;
- IPTV aboneliği, yayın paketi, portal, M3U bağlantısı, Xtream hesabı, sunucu adresi, kullanıcı adı, parola veya başka bir kaynak erişimi satmaz, kiralamaz ya da tahsis etmez;
- üçüncü taraf IPTV veya içerik sağlayıcılarını listelemez, sıralamaz, önermez, onaylamaz, tanıtmaz ve bunlara yönlendiren satış ya da referans bağlantısı sunmaz;
- kullanıcı adına içerik lisansı edinmez ve üçüncü taraf içerik üzerinde sahiplik veya lisans iddiasında bulunmaz;
- kullanıcıların eklediği özel kaynakları başka kullanıcılara açmaz veya kullanıcılar arasında kaynak paylaşımı sağlamaz.

Ana ekrandaki raflar, kategoriler veya öne çıkan alanlar yalnızca kullanıcının kendi eklediği kaynaktan gelen katalog üzerinde, cihazda oluşturulan bir sunumdur. Bunlar Bozkurt IPTV Player tarafından sağlanan ortak bir içerik kataloğu değildir.

Bozkurt IPTV Player için yapılan Premium veya benzeri ücretli satın alma yalnızca yazılım özelliklerine erişim sağlar. Ödeme; kanal, yayın, film, dizi, IPTV hizmeti veya üçüncü taraf aboneliği içermez. Premium satışının Telegram üzerinden yapılması işletmecinin IPTV veya içerik sattığı anlamına gelmez.

# 3. Medya akışı ile lisans sunucusunun ayrılığı
Kullanıcı tarafından seçilen medya, kullanıcının eklediği üçüncü taraf kaynak sunucudan doğrudan kullanıcının cihazına iletilir. Bozkurt IPTV Player’a ait lisans, vekil ve güncelleme sunucusu medya akışının arasına girmez; oynatılabilir medya dosyasını barındırmaz, önbelleğe almaz, dönüştürmez, vekil sunucu üzerinden geçirmez, yeniden yayınlamaz veya başka kullanıcılara dağıtmaz.

Listeleriniz, IPTV hesap bilgileriniz, profilleriniz, favorileriniz ve izleme geçmişiniz yalnızca cihazınızda tutulur ve sunucularımıza gönderilmez. Sunucu tarafında işlenen sınırlı veriler (cihaz tanımlayıcısı, deneme ve Premium durumu, isteğe bağlı film/dizi bilgisi ve yapay zekâ istekleri) Gizlilik Politikasında açıklanır. Bu bölümdeki kısa açıklamalar Gizlilik Politikasındaki tam veri envanterinin yerine geçmez.

# 4. Kullanıcı kaynağından gelen katalog ile üçüncü taraf görsel ve fragman kaynakları
Kanal adları ve logoları, film ve dizi kayıtları, program rehberi (EPG) ve esas katalog bilgileri kullanıcının eklediği kaynaktan gelir. Bozkurt IPTV Player kendi EPG hizmetini veya kanal logosu kataloğunu sağlamaz. Altyazılar, oynatılan medyanın kendi içinde bulunan altyazı izleriyle sınırlıdır; Uygulama harici bir altyazı hizmetinden içerik getirmez.

Kullanıcının kaynağında afiş, özet, oyuncu veya künye bilgisi eksik olduğunda Uygulama, yalnızca katalog görünümünü tamamlamak amacıyla Cinemeta (Stremio), TMDB (Bozkurt IPTV Player sunucusu üzerinden) ve oyuncu fotoğrafları için Wikipedia hizmetlerine başvurabilir. Bu sorgular:
- etkin bir kullanıcı listesi ve ilgili bir içerik bağlamı olmadan yapılmaz;
- elde edilen görsel ve sınırlı meta verileri yalnızca cihazın önbelleğinde tutar;
- oynatılabilir film, dizi bölümü, kanal veya yayın sağlamaz.

Görseller yalnızca teknik performans için en-boy oranı korunarak küçültülebilir; filigran veya hak sahipliği işaretleri kaldırılmaz. Bu hizmetler için kaynak, lisans ve bağlantı bilgileri Uygulamadaki Görsel Kaynakları bölümünde gösterilir. Bu hizmetlerin veya görsellerdeki eser ve kişilerin Bozkurt IPTV Player’ı desteklediği ya da onayladığı ileri sürülmez. Bu ürün TMDB API’sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.

Kaynağınız bir fragman bağlantısı bildiriyorsa veya fragman düğmesine basarsanız fragman, YouTube üzerinden cihazınızdaki YouTube uygulamasında ya da tarayıcıda açılır. Bozkurt IPTV Player fragmanı indirmez, kopyalamaz veya kendi sunucusundan yayınlamaz; fragman oynatımında YouTube Hizmet Şartları geçerlidir.

# 5. Kullanıcının beyan ve yükümlülükleri
Kullanıcı, Uygulamanın onay ekranındaki beyanı işaretleyerek, bir kaynak ekleyerek veya Uygulama üzerinden bir içeriği oynatarak aşağıdakileri beyan ve taahhüt eder:
- kaynağa erişmeye ve kaynakta bulunan içeriği amaçlanan biçimde oynatmaya yasal ve sözleşmesel olarak yetkilidir;
- gerekiyorsa hak sahibinden, yayıncıdan veya hizmet sağlayıcıdan geçerli abonelik, lisans ya da izin almıştır;
- kaynağı ve içeriği kullanması telif hakkı, bağlantılı hak, yayın hakkı, marka, sözleşme, bölgesel erişim kuralı veya başka bir üçüncü taraf hakkını ihlal etmez;
- erişim bilgilerini hukuka veya sağlayıcı koşullarına aykırı biçimde edinmemiş, paylaşmamış veya başkasına kullandırmamıştır;
- kaynağın kullanım koşullarına ve bulunduğu yerde geçerli mevzuata uyacaktır;
- bir uyuşmazlık hâlinde erişim ve kullanım yetkisini gösteren makul belgeleri sunacaktır.

Bozkurt IPTV Player’ın teknik olarak bir adresi oynatabilmesi, o adresin hukuka uygun olduğunu doğruladığı veya kullanıcıya o içeriği kullanma hakkı verdiği anlamına gelmez. Kullanıcının kabulü de hukuka aykırı bir kaynağı hukuka uygun hâle getirmez.

Bozkurt IPTV Player; korsan kaynak bulmak veya teşvik etmek, yetkisiz erişim sağlamak, teknik korumayı aşmak, içeriği izinsiz çoğaltmak, yeniden iletmek, umuma iletmek, paylaşmak ya da dağıtmak amacıyla kullanılamaz.

# 6. Kayıt, indirme, koruma aşma, paylaşım ve harici oynatma
Bozkurt IPTV Player:
- canlı yayın kaydı, DVR veya zaman kaydırmalı kayıt işlevi sunmaz;
- film, dizi veya canlı yayın için çevrimdışı indirme işlevi sunmaz;
- catch-up veya geçmiş yayın arşivi hizmeti sağlamaz;
- DRM, yayın şifresi, bölgesel kilit, oturum doğrulaması veya sağlayıcının başka bir erişim kontrolünü kırmaz ya da aşmaz;
- kullanıcının listesini veya medyasını başka bir kullanıcıya gönderme, davet yoluyla paylaşma ya da ortak katalogda yayımlama işlevi sunmaz.

Kullanıcı isterse oynatma adresini kendi seçtiği harici bir oynatıcıya (ör. VLC veya MX Player) açabilir. Bu işlem yalnızca kullanıcının komutuyla başlar; adres doğrudan cihazdan o uygulamaya iletilir ve Bozkurt IPTV Player sunucularından geçmez. Telefondan liste yükleme (QR) özelliği, yalnızca aynı yerel ağdaki kendi cihazlarınız arasında liste bilgisi aktarmak içindir; medya aktarmaz ve içerik paylaşımı için kullanılamaz.

Kullanıcı, oynattığı içeriği gösterdiği ekran ve bulunduğu ortam bakımından da gerekli hak ve izinlere sahip olmalıdır. Uygulamanın kamusal veya ticari gösterim ortamlarında kullanımı bireysel lisansın kapsamında değildir.

# 7. Önceden denetim yapılmaması ve hak sahipliği
Kullanıcının eklediği kaynak özel niteliktedir ve başka kullanıcılara açık değildir. Bozkurt IPTV Player, kaynakların içerik kataloğunu günlük olarak incelemez, kaynaktaki her eserin lisans zincirini önceden doğrulamaz ve kullanıcıların hangi içeriği oynattığını canlı olarak izlemez; listeler zaten sunucumuza gönderilmez.

Bu teknik sınırlama, hak sahibi bildirimlerinin dikkate alınmayacağı anlamına gelmez. Bozkurt IPTV Player, yeterince belirli ve doğrulanabilir bildirimleri kendi teknik ve hukuki kontrol alanı ölçüsünde inceler.

Uygulamada görünen kanal, program, film, dizi, karakter, kişi, logo, afiş, fotoğraf, marka, ticaret unvanı ve diğer üçüncü taraf unsurlar üzerindeki haklar ilgili hak sahiplerine aittir. Bu unsurların teknik olarak görüntülenmesi; Bozkurt IPTV Player ile hak sahibi, yayıncı, kanal, stüdyo, platform veya kaynak sağlayıcı arasında sponsorluk, onay, temsilcilik, lisans, ortaklık ya da ticari bağlantı bulunduğu anlamına gelmez.

# 8. Hak sahipleri için telif hakkı bildirimi
Telif veya bağlantılı haklarınızın Bozkurt IPTV Player’ın teknik kontrol alanında ihlal edildiğine inanıyorsanız, bu sayfanın en altındaki düğmeyle hazır e-posta şablonunu açabilir veya doğrudan akincilartechnology@gmail.com adresine yazabilirsiniz. Konu satırına “Telif Hakkı Bildirimi — Bozkurt IPTV Player” yazılması ve bildirimde aşağıdaki bilgilerin bulunması gerekir:
1. Hak sahibinin adı veya unvanı ile bildirimi yapan kişinin adı ve kendisine ulaşılabilecek güncel e-posta adresi ve diğer iletişim bilgileri.
2. Bildirim hak sahibi adına yapılıyorsa temsil veya yetki belgesi.
3. İhlal edildiği ileri sürülen eserin veya hakkın açık tanımı ve mümkünse hak sahipliğini destekleyen kayıt, lisans ya da diğer belgeler.
4. Şikâyet edilen unsurun bulunmasını sağlayacak kesin konum bilgisi: tam URL, kaynak veya sunucu alan adı ya da adresi, Uygulamadaki ilgili kaynak referansı, ekran görüntüsü ve mümkünse tarih-saat. Yalnızca genel bir kanal, film, dizi veya marka adı inceleme için yeterli olmayabilir.
5. Şikâyet edilen kullanımın hak sahibi, yetkili temsilcisi veya yürürlükteki hukuk tarafından izin verilmediğine iyi niyetle inanıldığına ilişkin beyan.
6. Bildirimdeki bilgilerin doğru ve eksiksiz olduğuna ve bildirimi yapanın hak sahibi ya da hak sahibi adına hareket etmeye yetkili olduğuna ilişkin beyan.
7. Bildirimi yapanın fiziksel veya elektronik imzası.

Parola, tam erişim anahtarı, ödeme bilgisi veya bildirimin incelenmesi için gerekmeyen kişisel verileri e-postayla göndermeyin. Ek teknik bilgi gerekirse uygun yöntem ayrıca bildirilir.

Eksik, belirsiz veya doğrulanamayan bildirimler incelemeyi geciktirebilir; ek bilgi istenebilir. Bildirimin gönderilmesi, iddianın kendiliğinden doğru veya kesinleşmiş kabul edildiği anlamına gelmez.

# 9. Bildirimlerin incelenmesi ve uygulanabilecek önlemler
Bildirim; iddia edilen hak, sunulan belgeler, bildirilen kesin kaynak ve Bozkurt IPTV Player’ın fiili teknik kontrol alanı dikkate alınarak incelenir. Gerekli hâllerde ek bilgi veya hak sahipliği ya da yetki belgesi istenebilir. Yeterince belirli bir bildirimin incelenmesi sırasında, bildirilen adresle sınırlı olarak ve yalnızca yetkili yönetici tarafından, sunucudaki lisans ve destek kayıtlarında eşleştirme yapılabilir. Bu işlem, kullanıcıların kataloglarının genel veya sürekli biçimde izlenmesi amacıyla kullanılmaz.

İddianın güvenilirliği, ağırlığı, tekrarı ve mevcut teknik imkânlara göre Bozkurt IPTV Player:
- kullanıcıyı uyarabilir;
- kullanıcıdan kaynağa ve kullanıma ilişkin lisans veya yetki belgesi isteyebilir;
- ilgili cihazın deneme veya Premium lisansını süresiz olarak askıya alabilir ya da sonlandırabilir;
- kendi oluşturduğu veya doğrudan kontrol ettiği bir uygulama unsurunu sonraki güncellemede düzeltebilir, değiştirebilir ya da kaldırabilir;
- uygulanabilir bir mahkeme, idari makam veya yetkili kamu kurumu kararına, yürürlükteki hukukun gerektirdiği ölçüde uyabilir.

Askıya alma, elle kaldırılıncaya kadar devam eder ve sebebi kullanıcıya bildirilir. Bu işlem yalnızca Bozkurt IPTV Player’ın lisans hizmetine erişimi durdurur. Medya kullanıcının üçüncü taraf kaynağından doğrudan cihaza geldiği için Bozkurt IPTV Player, harici kaynak sunucudaki içeriği silemez, yayını internet genelinde durduramaz veya cihazda daha önce saklanmış yerel bir kaynağın kullanımını teknik olarak her durumda sona erdiremez.

Şikâyet edilen içerik üçüncü taraf bir sunucuda barındırılıyor veya oradan yayımlanıyorsa, kalıcı kaldırma talebinin gerçek içerik, yayın veya barındırma sağlayıcısına da yöneltilmesi gerekebilir. Bozkurt IPTV Player yalnızca kendi hizmeti ve kontrol alanı içinde ölçülü işlem uygulayabilir.

Bir bildirimin incelenmesi veya önlem alınması, Bozkurt IPTV Player’ın ihlali, kusuru ya da hukuki sorumluluğu kabul ettiği anlamına gelmez.

# 10. Kullanıcının itiraz yolu ve tekrarlanan ihlaller
Telif bildirimi nedeniyle lisansı askıya alınan kullanıcı, akincilartechnology@gmail.com adresine e-posta göndererek veya Telegram üzerinden (@giyotinX) itiraz edebilir. İtirazda şunlar bulunmalıdır:
- kullanıcının adı ve iletişim bilgisi (e-posta veya Telegram kullanıcı adı) ile cihaz kimliği;
- mümkünse ilgili bildirim veya işlem referansı;
- bildirilen kaynak veya unsurun açıklaması;
- kaynağa ve ilgili kullanıma ilişkin lisans, abonelik, izin veya diğer hukuki dayanak;
- işlemin neden hata ya da yanlış tanımlama sonucu olduğuna ilişkin açıklama;
- bilgilerin doğru olduğuna ilişkin beyan.

Bozkurt IPTV Player, itirazı ve mevcut belgeleri değerlendirerek askıyı sürdürebilir veya elle kaldırabilir. Güvenilir biçimde belirlenen ağır ya da tekrarlanan ihlallerde ilgili cihazın lisansı süresiz askıda tutulabilir.

# 11. Kötüye kullanım ve bilgi paylaşımı
Telif bildirim ve itiraz süreçleri; kullanıcıyı taciz etmek, hukuka uygun kullanımı engellemek, ticari bir anlaşmazlıkta baskı kurmak veya ilgisiz kişisel verilere erişmek amacıyla kullanılamaz. Bilerek yanlış veya yanıltıcı bildirimde bulunan kişi, yürürlükteki hukuk uyarınca doğabilecek sonuçlardan sorumlu olabilir.

Bildirim ve itiraz kapsamında alınan bilgiler; talebi incelemek, taraflarla iletişim kurmak, kötüye kullanımı önlemek ve hukuki yükümlülükleri yerine getirmek amacıyla işlenebilir. Bilgiler yalnızca hukuken gerekli ve ölçülü olduğu ölçüde ilgili kullanıcı, teknik veya hukuki hizmet sağlayıcı ya da yetkili makamlarla paylaşılabilir. Ayrıntılar Gizlilik Politikası ve KVKK Aydınlatma Metninde açıklanır.

# 12. Bozkurt IPTV Player’a ait haklar ve üçüncü taraf yazılımlar
Bozkurt IPTV Player’ın Tolga Vural tarafından oluşturulan kaynak kodu, özgün kullanıcı arayüzü, logosu ve metinleri üzerindeki haklar işletmeciye aittir. Üçüncü taraf açık kaynak bileşenler, sistem simgeleri, yazı tipleri, markalar, içerikler ve meta veri görselleri bu sahiplik beyanının dışındadır.

Uygulamada kullanılan açık kaynak bileşenler kendi lisans koşullarına tabidir; ilgili lisans ve kaynak bilgileri Uygulamadaki ilgili bölümde sunulur. Bu Politika, açık kaynak lisanslarının kullanıcıya tanıdığı hakları daraltmaz.

Google, YouTube, Android, Android TV, Stremio, Cinemeta, TMDB, Wikipedia, VLC, MX Player, Telegram ve adı geçen diğer üçüncü taraf marka ve hizmet adları ilgili sahiplerinin markalarıdır. Bunların anılması, söz konusu kuruluşların Bozkurt IPTV Player’ı desteklediği, onayladığı veya onunla ortaklık kurduğu anlamına gelmez.

# 13. Değişiklikler, emredici hukuk ve iletişim
Bu Politika; mevzuat, üçüncü taraf hizmet şartları veya Uygulamanın teknik işleyişindeki değişiklikler nedeniyle güncellenebilir. Güncel sürüm Uygulama içinde yayımlanır ve sürüm tarihiyle belirtilir.

Bu Politikadaki hiçbir hüküm, yürürlükteki emredici hukuk uyarınca sınırlandırılamayan bir hakkı veya sorumluluğu ortadan kaldırmaz. Bozkurt IPTV Player’ın hukuki statüsü ve sorumluluğu, yalnızca bu metindeki bir nitelemeye göre değil, hizmetin fiili teknik işleyişi ve uygulanabilir hukuk çerçevesinde belirlenir.

Telif hakkı bildirimleri, kullanıcı itirazları ve destek: akincilartechnology@gmail.com
Satın alma ve destek (Telegram): @giyotinX
© 2026 Bozkurt IPTV Player. Özgün yazılım ve marka unsurları üzerindeki haklar saklıdır. Üçüncü taraf eser, marka ve açık kaynak hakları ilgili hak sahiplerine ve lisans koşullarına tabidir.''',
    r'''BOZKURT IPTV PLAYER COPYRIGHT AND CONTENT POLICY

Version: 2026.12.20-4
Last updated and effective: 20 December 2026
Operator and developer: Tolga Vural, Küçükçekmece / Istanbul
Copyright notices and support: akincilartechnology@gmail.com

# Short copyright notice
Bozkurt IPTV Player is only an independent media player. The App is delivered empty; it does not offer, sell, recommend or promote any channel, live broadcast, movie, series, video, audio, playlist, IPTV subscription, broadcast account, server information or content provider.

The content displayed and played in the App comes from a third-party source that the user adds of their own free will. Media flows directly between that source and the user’s device; Bozkurt IPTV Player servers do not host, publish, retransmit or distribute playable media. A Premium purchase only unlocks software features and includes no content or broadcast subscription.

The user accepts that they hold the rights, licenses and permissions needed to access the source they add and the content they play, and that they will comply with the source’s terms and applicable law. Channel names, works, logos, posters, images, program information and trademarks belong to their respective rights holders. Their technical display in the App does not mean there is any sponsorship, endorsement, license or partnership between Bozkurt IPTV Player and the rights holder.

Rights holder notices must be sent to akincilartechnology@gmail.com with the information described in the detailed policy below.

# 1. Purpose and scope
This Copyright and Content Policy (“Policy”) applies to the Android TV, Android phone and Android tablet versions of the Bozkurt IPTV Player application developed and operated by Tolga Vural, and to the related trial, Premium and support services.

The purpose of the Policy is to state clearly that Bozkurt IPTV Player is only a technical media player, how third-party media sources relate to the App, users’ obligations to use it lawfully, and how rights holders can submit notices.

This Policy should be read together with the Terms of Use, the Privacy Policy and the Data Protection Notice (KVKK). Details on the processing of personal data are the subject of the Privacy Policy and the Data Protection Notice, not of this Policy.

# 2. Nature of the service: an independent media player with no content
Bozkurt IPTV Player is technical software that helps users organize and play their own media sources which they have the lawful right to access and use. The App is empty on first installation and does not create a playable catalog until the user adds their own source details.

Bozkurt IPTV Player:
- does not provide channels, live broadcasts, movies, series, video, audio or any other playable audiovisual content;
- does not maintain ready-made playlists, a shared catalog or a public content library;
- does not sell, rent or allocate IPTV subscriptions, broadcast packages, portals, M3U links, Xtream accounts, server addresses, usernames, passwords or any other source access;
- does not list, rank, recommend, endorse or promote third-party IPTV or content providers, and offers no sales or referral links to them;
- does not acquire content licenses on behalf of users and makes no claim of ownership or license over third-party content;
- does not open users’ private sources to other users or enable sharing of sources between users.

Shelves, categories and featured areas on the home screen are only a presentation built on the device from the catalog of the source the user added. They are not a shared content catalog provided by Bozkurt IPTV Player.

A Premium or similar paid purchase for Bozkurt IPTV Player gives access to software features only. The payment does not include channels, broadcasts, movies, series, IPTV services or third-party subscriptions. Selling Premium through Telegram does not mean the operator sells IPTV or content.

# 3. Separation of the media stream from the license server
The media chosen by the user is delivered directly from the third-party source server added by the user to the user’s device. The license, proxy and update server of Bozkurt IPTV Player does not sit in the media path; it does not host, cache, convert, route through a proxy, rebroadcast or distribute playable media files to other users.

Your lists, IPTV account details, profiles, favorites and watch history are kept only on your device and are not sent to our servers. The limited data processed on the server side (device identifier, trial and Premium status, optional movie/series information and AI requests) is described in the Privacy Policy. The short descriptions in this section do not replace the full data inventory in the Privacy Policy.

# 4. Catalog from the user’s source and third-party image and trailer sources
Channel names and logos, movie and series records, the program guide (EPG) and the main catalog information come from the source the user added. Bozkurt IPTV Player does not provide its own EPG service or channel logo catalog. Subtitles are limited to the subtitle tracks contained in the played media itself; the App does not fetch content from an external subtitle service.

When a poster, synopsis, cast or credits are missing from the user’s source, the App may use Cinemeta (Stremio), TMDB (through the Bozkurt IPTV Player server) and, for cast photos, Wikipedia, solely to complete the catalog view. These queries:
- are not made without an active user list and a related content context;
- keep the resulting images and limited metadata only in the device cache;
- do not provide any playable movie, episode, channel or broadcast.

Images may be reduced only for technical performance while keeping the aspect ratio; watermarks or ownership marks are not removed. Source, license and link information for these services is shown in the Image Sources section of the App. It is not claimed that these services, or the works and people in the images, support or endorse Bozkurt IPTV Player. This product uses the TMDB API but is not endorsed or certified by TMDB.

If your source reports a trailer link or you press the trailer button, the trailer opens via YouTube in the YouTube app on your device or in a browser. Bozkurt IPTV Player does not download, copy or stream the trailer from its own server; the YouTube Terms of Service apply to trailer playback.

# 5. The user’s declarations and obligations
By ticking the declaration on the App’s consent screen, adding a source, or playing content through the App, the user declares and undertakes that:
- they are legally and contractually authorized to access the source and to play the content in it as intended;
- where required, they have obtained a valid subscription, license or permission from the rights holder, broadcaster or service provider;
- their use of the source and the content does not infringe copyright, related rights, broadcasting rights, trademarks, contracts, regional access rules or any other third-party right;
- they have not obtained, shared or allowed others to use access credentials in violation of the law or the provider’s terms;
- they will comply with the source’s terms of use and the legislation applicable where they are;
- in the event of a dispute, they will provide reasonable documents showing their authority to access and use.

That Bozkurt IPTV Player can technically play an address does not mean it has verified that the address is lawful or that it grants the user the right to use that content. The user’s acceptance also does not make an unlawful source lawful.

Bozkurt IPTV Player may not be used to find or encourage pirated sources, gain unauthorized access, bypass technical protection, or copy, retransmit, communicate to the public, share or distribute content without permission.

# 6. Recording, downloading, circumvention, sharing and external playback
Bozkurt IPTV Player:
- does not offer live broadcast recording, DVR or time-shift recording;
- does not offer offline download of movies, series or live broadcasts;
- does not provide catch-up or past broadcast archive services;
- does not break or bypass DRM, broadcast encryption, regional locks, session verification or any other access control of the provider;
- does not offer any function to send the user’s list or media to another user, share it by invitation or publish it in a shared catalog.

If the user wishes, they can open the playback address in an external player of their choice (for example VLC or MX Player). This starts only on the user’s command; the address is passed directly from the device to that app and does not go through Bozkurt IPTV Player servers. The “Upload list from phone (QR)” feature is only for transferring list details between your own devices on the same local network; it does not transfer media and cannot be used to share content.

The user must also hold the necessary rights and permissions for the screen on which they show the content and for the environment they are in. Use of the App in public or commercial display environments is not covered by the individual license.

# 7. No prior review and rights ownership
The source added by the user is private and is not open to other users. Bozkurt IPTV Player does not review the content catalog of sources daily, does not verify in advance the license chain of every work in a source, and does not monitor live which content users play; lists are in any case not sent to our servers.

This technical limitation does not mean that rights holder notices will be disregarded. Bozkurt IPTV Player reviews sufficiently specific and verifiable notices to the extent of its own technical and legal sphere of control.

Rights in channels, programs, movies, series, characters, people, logos, posters, photographs, trademarks, trade names and other third-party elements seen in the App belong to their respective rights holders. Their technical display does not mean there is any sponsorship, endorsement, representation, license, partnership or commercial connection between Bozkurt IPTV Player and a rights holder, broadcaster, channel, studio, platform or source provider.

# 8. Copyright notices for rights holders
If you believe your copyright or related rights are being infringed within the technical sphere of control of Bozkurt IPTV Player, you can open the ready-made e-mail template with the button at the very bottom of this page, or write directly to akincilartechnology@gmail.com. The subject line should read “Copyright Notice — Bozkurt IPTV Player” and the notice must include the following information:
1. The name or title of the rights holder and the name of the person submitting the notice, with a current e-mail address and other contact details.
2. If the notice is made on behalf of the rights holder, a document of representation or authority.
3. A clear description of the work or right claimed to be infringed and, if possible, records, licenses or other documents supporting ownership.
4. Precise location information enabling the complained-of element to be found: the full URL, the domain name or address of the source or server, the relevant source reference in the App, a screenshot and, if possible, date and time. A general channel, movie, series or brand name alone may not be enough for review.
5. A statement of good-faith belief that the complained-of use is not authorized by the rights holder, its authorized representative or applicable law.
6. A statement that the information in the notice is accurate and complete and that the sender is the rights holder or is authorized to act on its behalf.
7. The physical or electronic signature of the sender.

Do not send passwords, full access keys, payment information or personal data not needed to review the notice by e-mail. If additional technical information is needed, an appropriate method will be communicated separately.

Incomplete, unclear or unverifiable notices may delay review; additional information may be requested. Sending a notice does not mean the claim is automatically accepted as true or final.

# 9. Review of notices and measures that may be applied
A notice is reviewed taking into account the claimed right, the documents provided, the precise source reported and the actual technical sphere of control of Bozkurt IPTV Player. Additional information or proof of ownership or authority may be requested where necessary. When reviewing a sufficiently specific notice, matching may be carried out in the server’s license and support records, limited to the reported address and only by the authorized administrator. This is not used to monitor users’ catalogs generally or continuously.

Depending on the credibility, seriousness and repetition of the claim and the available technical means, Bozkurt IPTV Player may:
- warn the user;
- ask the user for a license or authorization document for the source and the use;
- suspend or terminate indefinitely the trial or Premium license of the relevant device;
- correct, change or remove, in a later update, an App element it created or directly controls;
- comply with a decision of an applicable court, administrative authority or competent public body to the extent required by applicable law.

A suspension continues until manually lifted and its reason is communicated to the user. This only stops access to the Bozkurt IPTV Player license service. Because media comes directly from the user’s third-party source to the device, Bozkurt IPTV Player cannot delete content on an external source server, stop a broadcast across the internet, or in every case technically end use of a local source previously stored on the device.

If the complained-of content is hosted or published on a third-party server, a request for permanent removal may also need to be directed to the actual content, broadcast or hosting provider. Bozkurt IPTV Player can apply proportionate measures only within its own service and sphere of control.

Review of a notice or taking of a measure does not mean Bozkurt IPTV Player accepts infringement, fault or legal liability.

# 10. The user’s right to object and repeated violations
A user whose license has been suspended due to a copyright notice can object by sending an e-mail to akincilartechnology@gmail.com or via Telegram (@giyotinX). The objection should include:
- the user’s name and contact details (e-mail or Telegram username) and device ID;
- if possible, the related notice or case reference;
- a description of the reported source or element;
- the license, subscription, permission or other legal basis for the source and the use;
- an explanation of why the measure resulted from an error or misidentification;
- a statement that the information is accurate.

Bozkurt IPTV Player may maintain or manually lift the suspension after evaluating the objection and available documents. In cases of serious or repeated infringement reliably established, the license of the relevant device may be kept suspended indefinitely.

# 11. Abuse and information sharing
Copyright notice and objection processes may not be used to harass users, prevent lawful use, apply pressure in a commercial dispute or access unrelated personal data. A person who knowingly submits a false or misleading notice may be liable for the consequences that arise under applicable law.

Information received within notices and objections may be processed to review the request, communicate with the parties, prevent abuse and fulfil legal obligations. The information may be shared with the relevant user, technical or legal service providers or competent authorities only to the extent legally required and proportionate. Details are explained in the Privacy Policy and the Data Protection Notice.

# 12. Rights belonging to Bozkurt IPTV Player and third-party software
The rights in the source code, original user interface, logo and texts of Bozkurt IPTV Player created by Tolga Vural belong to the operator. Third-party open source components, system icons, fonts, trademarks, content and metadata images are outside this ownership statement.

Open source components used in the App are subject to their own license terms; the relevant license and source information is provided in the relevant section of the App. This Policy does not narrow the rights that open source licenses grant to users.

Google, YouTube, Android, Android TV, Stremio, Cinemeta, TMDB, Wikipedia, VLC, MX Player, Telegram and other third-party brand and service names mentioned are trademarks of their respective owners. Mentioning them does not mean those organizations support, endorse or partner with Bozkurt IPTV Player.

# 13. Changes, mandatory law and contact
This Policy may be updated because of changes in legislation, third-party service terms or the technical operation of the App. The current version is published in the App and is indicated by its version date.

No provision of this Policy removes a right or liability that cannot be limited under applicable mandatory law. The legal status and responsibility of Bozkurt IPTV Player is determined not only by a characterization in this text but by the actual technical operation of the service and within the framework of applicable law.

Copyright notices, user objections and support: akincilartechnology@gmail.com
Purchases and support (Telegram): @giyotinX
© 2026 Bozkurt IPTV Player. Rights in the original software and brand elements are reserved. Third-party works, trademarks and open source rights are subject to their respective rights holders and license terms.''',
  ),
  'gorseller': _LegalDoc(
    'Görsel Kaynakları',
    'Image Sources',
    r'''Film ve dizi bilgileri (açıklama, oyuncular, görseller) TMDB API kullanılarak sağlanır. Afişler TMDB ve Cinemeta kaynaklıdır.

Bu ürün TMDB API'sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.

This product uses the TMDB API but is not endorsed or certified by TMDB.''',
    r'''Movie and series information (descriptions, cast, images) is provided using the TMDB API. Posters come from TMDB and Cinemeta.

This product uses the TMDB API but is not endorsed or certified by TMDB.''',
  ),
  'kaynaklar': _LegalDoc(
    'Harici Kaynaklar',
    'External Sources',
    r'''Uygulama aşağıdaki üçüncü taraf hizmetlerden yararlanabilir:
- TMDB (film/dizi bilgileri ve görselleri)
- Cinemeta (yedek film/dizi bilgisi)
- Google Gemini (yapay zekâ özellikleri)
- Sizin eklediğiniz IPTV sağlayıcıları ve oynatma listeleri

Bu hizmetler ayrı kuruluşlara aittir ve kendi şartlarına tabidir. Uygulama bu hizmetlerin içeriğinden sorumlu değildir.''',
    r'''The App may use the following third-party services:
- TMDB (movie/series information and images)
- Cinemeta (fallback movie/series information)
- Google Gemini (AI features)
- IPTV providers and playlists that you add

These services belong to separate organizations and are subject to their own terms. The App is not responsible for their content.''',
  ),
};

// Yasal metni uygulamanın içinde okutan ekran (tarayıcıya/dış adrese gitmez).
// Kumanda: YUKARI/AŞAĞI satır, SAYFA YUKARI/AŞAĞI sayfa kaydırır; GERİ ile çıkılır.
class LegalDocScreen extends StatefulWidget {
  final String page;
  const LegalDocScreen({super.key, required this.page});
  @override
  State<LegalDocScreen> createState() => _LegalDocScreenState();
}

class _LegalDocScreenState extends State<LegalDocScreen> {
  final ScrollController _sc = ScrollController();
  final FocusNode _fn = FocusNode(debugLabel: 'legalDoc');
  bool _showTop = false;

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      final v = _sc.hasClients && _sc.offset > 300;
      if (v != _showTop && mounted) setState(() => _showTop = v);
    });
  }

  @override
  void dispose() {
    _sc.dispose();
    _fn.dispose();
    super.dispose();
  }

  // Telif sayfasının altındaki düğme: hazır şablonla e-posta uygulamasını açar.
  Future<void> _mail() async {
    const to = 'akincilartechnology@gmail.com';
    final subject = isEn
        ? 'Copyright Notice — Bozkurt IPTV Player'
        : 'Telif Hakkı Bildirimi — Bozkurt IPTV Player';
    final body = isEn
        ? 'Hello,\n\nI am submitting a copyright notice regarding Bozkurt IPTV Player.\n\n'
            '1. Rights holder (name/title) and sender (name, e-mail, other contact details):\n\n'
            '2. Authority/representation document (if sent on behalf of the rights holder):\n\n'
            '3. Work or right claimed to be infringed (with supporting records or licenses if possible):\n\n'
            '4. Exact location of the complained-of element (full URL, source/server address, source reference in the App, screenshot, date/time):\n\n'
            '5. Good-faith statement that the use is not authorized by the rights holder, its representative or the law:\n\n'
            '6. Statement that the information is accurate and complete and that I am the rights holder or authorized to act on its behalf:\n\n'
            '7. Signature (name and surname):\n'
        : 'Merhaba,\n\nBozkurt IPTV Player ile ilgili bir telif hakkı bildirimi iletiyorum.\n\n'
            '1. Hak sahibi (ad/unvan) ve bildirimi yapan kişi (ad, e-posta, diğer iletişim bilgileri):\n\n'
            '2. Yetki/temsil belgesi (hak sahibi adına gönderiliyorsa):\n\n'
            '3. İhlal edildiği ileri sürülen eser veya hak (mümkünse hak sahipliğini destekleyen kayıt veya lisanslar):\n\n'
            '4. Şikâyet edilen unsurun kesin konumu (tam URL, kaynak/sunucu adresi, Uygulamadaki kaynak referansı, ekran görüntüsü, tarih-saat):\n\n'
            '5. Kullanımın hak sahibi, temsilcisi veya hukuk tarafından izin verilmediğine iyi niyetle inandığıma dair beyan:\n\n'
            '6. Bilgilerin doğru ve eksiksiz olduğuna, hak sahibi olduğuma veya hak sahibi adına hareket etmeye yetkili olduğuma dair beyan:\n\n'
            '7. İmza (ad soyad):\n';
    final uri =
        'mailto:$to?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}';
    try {
      await AndroidIntent(action: 'action_sendto', data: uri).launch();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: fm.Text(isEn
            ? 'No e-mail app found. Please write to $to'
            : 'E-posta uygulaması bulunamadı. Lütfen $to adresine yazın'),
      ));
    }
  }

  void _toTop() {
    if (!_sc.hasClients) return;
    _sc.animateTo(0,
        duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  void _by(double d) {
    if (!_sc.hasClients) return;
    final p = _sc.position;
    final t = (p.pixels + d).clamp(p.minScrollExtent, p.maxScrollExtent).toDouble();
    _sc.animateTo(t,
        duration: const Duration(milliseconds: 120), curve: Curves.easeOut);
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final vp = _sc.hasClients ? _sc.position.viewportDimension : 400.0;
    if (k == LogicalKeyboardKey.arrowDown) {
      _by(150);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp) {
      _by(-150);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.pageDown ||
        k == LogicalKeyboardKey.channelDown) {
      _by(vp * 0.85);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.pageUp || k == LogicalKeyboardKey.channelUp) {
      _by(-vp * 0.85);
      return KeyEventResult.handled;
    }
    if (widget.page == 'telif' &&
        (k == LogicalKeyboardKey.select ||
            k == LogicalKeyboardKey.enter ||
            k == LogicalKeyboardKey.numpadEnter ||
            k == LogicalKeyboardKey.gameButtonA)) {
      _mail();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.home) {
      _toTop();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.end && _sc.hasClients) {
      _by(_sc.position.maxScrollExtent);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final d = _kLegalDocs[widget.page];
    final en = isEn;
    final title = d == null ? '' : (en ? d.titleEn : d.titleTr);
    final body = d == null ? '' : (en ? d.bodyEn : d.bodyTr);
    final widgets = <Widget>[];
    for (final raw in body.split('\n')) {
      final line = raw.trimRight();
      if (line.isEmpty) {
        widgets.add(const SizedBox(height: 6));
      } else if (line.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 4),
          child: fm.Text(line.substring(2),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
        ));
      } else {
        widgets.add(fm.Text(line,
            style: const TextStyle(
                color: Colors.white70, fontSize: 14, height: 1.5)));
      }
    }
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0D14),
        foregroundColor: Colors.white,
        title: fm.Text(title),
      ),
      body: Focus(
        focusNode: _fn,
        autofocus: true,
        onKeyEvent: _key,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    controller: _sc,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
                    children: [
                      ...widgets,
                      if (widget.page == 'telif') ...[
                        const SizedBox(height: 22),
                        fm.Text(
                          en
                              ? 'If you are a rights holder, you can send your notice with the button below.'
                              : 'Hak sahibiyseniz bildiriminizi aşağıdaki düğmeyle iletebilirsiniz.',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 14, height: 1.5),
                        ),
                        const SizedBox(height: 12),
                        _GateCard(
                          onTap: _mail,
                          center: true,
                          fill: const Color(0xFFF1F4FA),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.mail_outline_rounded,
                                  color: Color(0xFF0A0D14), size: 22),
                              const SizedBox(width: 10),
                              Flexible(
                                child: fm.Text(
                                    en
                                        ? 'Send Copyright Notice by E-mail'
                                        : 'Telif Bildirimi Gönder (E-posta)',
                                    style: const TextStyle(
                                        color: Color(0xFF0A0D14),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        fm.Text('akincilartechnology@gmail.com',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              ),
              // Aşağı inince tek dokunuşla başa dön (kumandada YUKARI/SAYFA YUKARI/ANA SAYFA tuşları da çalışır).
              Positioned(
                right: 16,
                bottom: 16,
                child: IgnorePointer(
                  ignoring: !_showTop,
                  child: AnimatedOpacity(
                    opacity: _showTop ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Material(
                      color: const Color(0xE61E293B),
                      shape: const CircleBorder(
                          side: BorderSide(color: Color(0x4DFFFFFF))),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        canRequestFocus: false,
                        onTap: _toTop,
                        child: const Padding(
                          padding: EdgeInsets.all(12),
                          child: Icon(Icons.keyboard_arrow_up_rounded,
                              color: Colors.white, size: 28),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
