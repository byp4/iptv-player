part of 'main.dart';

// Yasal metinlerin sürümü. Worker'daki LEGAL_VERSION ile aynı tut; metinler değişince artır,
// kullanıcıdan yeniden onay istenir.
const String kLegalVersion = '2026.12.20-2';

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

  Widget _doc(BuildContext context, String label, String page,
          {bool autofocus = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _GateCard(
          autofocus: autofocus,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => LegalDocScreen(page: page))),
          child: Row(
            children: [
              const Icon(Icons.description_outlined,
                  color: Color(0xFFE3E8F1), size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: fm.Text(label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFFC3CCDB), size: 26),
            ],
          ),
        ),
      );

  Widget _check(String text, bool value, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _GateCard(
          onTap: onTap,
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: value ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                      color: value ? Colors.white : const Color(0x99FFFFFF),
                      width: 2),
                ),
                child: value
                    ? const Icon(Icons.check_rounded,
                        size: 20, color: Color(0xFF0A0D14))
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: fm.Text(text,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 15, height: 1.3)),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_ok == true) return widget.child;
    if (_ok == null) {
      return const Scaffold(backgroundColor: Color(0xFF0A0D14));
    }
    String t(String tr, String en) => isEn ? en : tr;
    final can = _terms && _resp;
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: GlassBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0x26FFFFFF),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0x4DFFFFFF)),
                        ),
                        child: const Icon(Icons.info_outline_rounded,
                            color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: fm.Text(
                          t('Yasal Bilgilendirme ve Kullanıcı Sorumluluğu',
                              'Legal Notice and User Responsibility'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  fm.Text(
                    t('Akıncılar Media Hub yalnızca bir medya oynatıcıdır, içerik sağlamaz. Devam etmeden önce aşağıdaki metinleri okuyun.',
                        'Akıncılar Media Hub is only a media player and provides no content. Please read the documents below before continuing.'),
                    style: const TextStyle(
                        color: Color(0xFFC3CCDB), fontSize: 15, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  _doc(context, t('Kullanım Koşulları', 'Terms of Use'),
                      'kosullar',
                      autofocus: true),
                  _doc(context, t('Gizlilik Politikası', 'Privacy Policy'),
                      'gizlilik'),
                  _doc(
                      context,
                      t('KVKK Aydınlatma Metni', 'Data Protection Notice'),
                      'kvkk'),
                  _doc(
                      context,
                      t('Abonelik İptal ve İade Politikası',
                          'Cancellation and Refund Policy'),
                      'iade'),
                  _doc(
                      context,
                      t('Telif Hakkı ve İçerik Politikası',
                          'Copyright and Content Policy'),
                      'telif'),
                  const SizedBox(height: 4),
                  _check(
                      t('Kullanım Koşullarını ve Gizlilik Politikasını okudum ve kabul ediyorum.',
                          'I have read and accept the Terms of Use and Privacy Policy.'),
                      _terms,
                      () => setState(() => _terms = !_terms)),
                  _check(
                      t('Eriştiğim IPTV listelerinden, adreslerden ve içerikten sorumlu olduğumu anlıyorum.',
                          'I understand that I am responsible for the IPTV lists, URLs and content I access.'),
                      _resp,
                      () => setState(() => _resp = !_resp)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: _GateCard(
                          onTap: () => SystemNavigator.pop(),
                          center: true,
                          child: fm.Text(t('Reddet ve Çık', 'Decline and Exit'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        flex: 3,
                        child: _GateCard(
                          onTap: can ? _accept : null,
                          center: true,
                          fill: can
                              ? const Color(0xFFF1F4FA)
                              : const Color(0x33FFFFFF),
                          child: fm.Text(
                              t('Kabul Et ve Devam Et', 'Accept and Continue'),
                              style: TextStyle(
                                  color: can
                                      ? const Color(0xFF0A0D14)
                                      : const Color(0x88FFFFFF),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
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
  final Color fill;
  const _GateCard({
    required this.child,
    required this.onTap,
    this.autofocus = false,
    this.center = false,
    this.fill = const Color(0xB31E293B),
  });
  @override
  State<_GateCard> createState() => _GateCardState();
}

class _GateCardState extends State<_GateCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    const r = 18.0;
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
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
    r'''# 1. Hizmetin tanımı
Akıncılar IPTV Player (“Uygulama”) bir medya oynatıcıdır. Herhangi bir kanal, film, dizi veya yayın içeriği barındırmaz, sağlamaz, satmaz veya dağıtmaz. Yalnızca kullanıcının kendi eklediği oynatma listelerini (M3U, Xtream, Stalker vb.) ve yayın kaynaklarını oynatır.

# 2. Kullanıcının sorumluluğu
Eklediğiniz liste, adres ve içeriğe erişmek için gerekli yasal haklara sahip olduğunuzdan emin olmak sizin sorumluluğunuzdadır. Uygulamayı yürürlükteki mevzuata aykırı biçimde kullanmamayı kabul edersiniz.

# 3. Deneme ve Premium
Uygulama belirli bir deneme süresi sunabilir. Deneme sonrasında bazı özellikler Premium gerektirebilir. Premium, cihazınıza tanımlanır ve paket süresince geçerlidir. Fiyat ve paketler uygulama içinde gösterilir.

# 4. Fikri mülkiyet
Uygulamanın yazılımı, tasarımı ve markası Akıncılar'a aittir. İzinsiz kopyalanması, çoğaltılması, tersine mühendislik yapılması veya dağıtılması yasaktır. Üçüncü taraf bileşenler kendi lisanslarına tabidir (bkz. Açık Kaynak Lisansları).

# 5. Hizmetin sürekliliği
Uygulama “olduğu gibi” sunulur. Kesintisiz veya hatasız çalışacağı garanti edilmez. Özellikler önceden haber verilmeksizin değiştirilebilir veya kaldırılabilir.

# 6. Değişiklikler
Bu koşullar güncellenebilir. Önemli değişikliklerde uygulama içinde yeniden onayınız istenir.

# 7. Hizmet sağlayıcı ve iletişim
Tolga Vural, Küçükçekmece / İstanbul
Sorularınız için: akincilartechnology@gmail.com''',
    r'''# 1. The service
Akıncılar IPTV Player (the “App”) is a media player. It does not host, provide, sell or distribute any channels, movies, series or stream content. It only plays the playlists (M3U, Xtream, Stalker, etc.) and stream sources that you add yourself.

# 2. Your responsibility
You are responsible for making sure you have the legal right to access the lists, addresses and content you add. You agree not to use the App in violation of applicable law.

# 3. Trial and Premium
The App may offer a trial period. After the trial, some features may require Premium. Premium is assigned to your device and is valid for the duration of the plan. Prices and plans are shown inside the App.

# 4. Intellectual property
The App's software, design and brand belong to Akıncılar. Copying, reproducing, reverse engineering or distributing it without permission is prohibited. Third-party components are subject to their own licenses (see Open Source Licenses).

# 5. Availability
The App is provided “as is”. Uninterrupted or error-free operation is not guaranteed. Features may be changed or removed without notice.

# 6. Changes
These terms may be updated. For important changes you will be asked to accept them again inside the App.

# 7. Service provider and contact
Tolga Vural, Küçükçekmece / Istanbul
Questions: akincilartechnology@gmail.com''',
  ),
  'gizlilik': _LegalDoc(
    'Gizlilik Politikası',
    'Privacy Policy',
    r'''# Veri sorumlusu
Tolga Vural, Küçükçekmece / İstanbul · akincilartechnology@gmail.com

# Toplanan ve saklanan veriler
Hesaplar, profiller, favoriler, izleme geçmişi ve ayarlarınız cihazınızda saklanır. Bu veriler Akıncılar sunucularına gönderilmez.

# Sunucuya giden bilgiler
Premium ve deneme durumunun doğrulanması için cihaza özgü bir kimlik (Android kimliğinden türetilmiş cihaz tanımlayıcısı) lisans sunucusuna gönderilir. Film/dizi bilgileri ve yapay zekâ özellikleri kullanıldığında, istekler aynı sunucu üzerinden ilgili hizmete (ör. TMDB, Gemini) iletilebilir. Sürüm denetimi için de sunucuya bağlanılır. Bu bağlantılarda IP adresiniz sunucu tarafından görülür.

# Eklediğiniz listeler
IPTV hesap bilgileriniz ve liste adresleriniz yalnızca sizin cihazınızda tutulur; yalnızca ilgili sağlayıcıya bağlanmak için kullanılır.

# Üçüncü taraflar
Uygulama; TMDB, Cinemeta ve (kullanılırsa) Google Gemini gibi hizmetleri kullanabilir. Bu hizmetler kendi gizlilik politikalarına tabidir.

# Saklama ve silme
Cihazınızdaki verileri Ayarlar → “Tüm verileri sil” ile silebilirsiniz. Cihaz kaydınızın silinmesi için “Hesap ve Veri Silme Politikası”na bakın.

# İletişim
Satın alma ve destek yazışmalarında paylaştığınız bilgiler (e-posta adresi, Telegram kullanıcı adı) yalnızca talebinizi yürütmek için kullanılır. Ayrıntılar için KVKK Aydınlatma Metni'ne bakın.
akincilartechnology@gmail.com''',
    r'''# Data controller
Tolga Vural, Küçükçekmece / Istanbul · akincilartechnology@gmail.com

# Data collected and stored
Your accounts, profiles, favorites, watch history and settings are stored on your device. This data is not sent to Akıncılar servers.

# Information sent to the server
To verify Premium and trial status, a device-specific identifier (derived from the Android ID) is sent to the license server. When movie/series info and AI features are used, requests may be forwarded through the same server to the relevant service (e.g. TMDB, Gemini). The App also contacts the server to check for updates. Your IP address is visible to the server during these connections.

# Lists you add
Your IPTV account details and list addresses are kept only on your device and are used only to connect to your provider.

# Third parties
The App may use services such as TMDB, Cinemeta and (if used) Google Gemini. These services are subject to their own privacy policies.

# Retention and deletion
You can delete the data on your device via Settings → “Delete all data”. See the “Account and Data Deletion” policy for removing your device record.

# Contact
Information you share in purchase and support correspondence (email address, Telegram username) is used only to handle your request. See the Data Protection Notice for details.
akincilartechnology@gmail.com''',
  ),
  'kvkk': _LegalDoc(
    'KVKK Aydınlatma Metni',
    'Data Protection Notice',
    r'''Sürüm: 2026.12.20-2
Yürürlük tarihi: 20 Aralık 2026

Bu metin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (“KVKK”) m.10 ve Aydınlatma Yükümlülüğünün Yerine Getirilmesinde Uyulacak Usul ve Esaslar Hakkında Tebliğ uyarınca, kişisel verileriniz elde edilirken sizi bilgilendirmek amacıyla hazırlanmıştır. Metni okumanız veya onay ekranından devam etmeniz yalnızca bilgilendirildiğinizi gösterir; açık rıza gerektiren işlemlere rıza verdiğiniz anlamına gelmez.

# 1. Veri sorumlusu
KVKK uyarınca kişisel verileriniz, veri sorumlusu sıfatıyla Tolga Vural (“Akıncılar Media Hub”) tarafından aşağıda açıklanan kapsamda işlenmektedir.
- Adres: Küçükçekmece / İstanbul
- KVKK ve ilgili kişi başvuruları, telif hakkı bildirimleri ve destek: akincilartechnology@gmail.com
- Satın alma ve destek (Telegram): @giyotinX

# 2. Hizmetin niteliği
Akıncılar Media Hub yalnızca bağımsız bir medya oynatıcısıdır. Kanal, canlı yayın, film, dizi, IPTV aboneliği, M3U listesi, Xtream veya Stalker hesabı ya da yayın sunucusu sağlamaz, satmaz ve yeniden yayımlamaz.

Uygulamayı kullanmak için üyelik veya hesap açmanız, e-posta adresi ya da telefon numarası vermeniz gerekmez. Eklediğiniz listeler, IPTV hesap bilgileri, profiller, favoriler ve izleme geçmişi cihazınızda kalır; Akıncılar sunucularına gönderilmez.

Oynattığınız medya, sizin eklediğiniz kaynak ile cihazınız arasında doğrudan iletilir. Akıncılar sunucuları oynatılan yayın akışını barındırmaz, kaydetmez ve görmez.

# 3. İşlenen kişisel veri kategorileri
Veriler yalnızca ilgili özelliği kullandığınızda işlenir.

A) Akıncılar sunucusuna (lisans ve vekil sunucusu) gönderilen veya orada oluşan veriler:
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
Akıncılar Media Hub:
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

Kendi IPTV veya medya sağlayıcınıza bağlantı, sizin talimatınızla doğrudan cihazınızdan yapılır. Bu sağlayıcı Akıncılar Media Hub adına veri işleyen değildir; IP adresinizi, kendi erişim bilgilerinizi ve talep edilen medya adresini kendi kuralları kapsamında işleyebilir.

# 9. Yurt dışına veri aktarımı
Cloudflare, TMDB, Google, Stremio ve Telegram gibi sağlayıcıların sunucuları Türkiye dışında olabilir. Lisans ve vekil sunucusu Cloudflare’in küresel ağı üzerinde çalışır; verilerin hangi ülkede işleneceği bu ağa göre değişebilir. Bu nedenle ilgili özelliği kullandığınızda kişisel verileriniz, hizmetin sunulması için gerekli olduğu ölçüde yurt dışında işlenebilir.

Yurt dışına aktarımlar KVKK m.9 hükümlerine uygun olarak yapılır; aktarım mekanizması sağlayıcı bazında değerlendirilir. Film/dizi bilgisi ve yapay zekâ özellikleri isteğe bağlıdır; kullanmadığınızda bu sağlayıcılara veri gönderilmez.

Kendi seçtiğiniz IPTV sağlayıcısına doğrudan bağlanmanız, Akıncılar Media Hub’ın o sağlayıcıyı veri işleyen olarak kullandığı anlamına gelmez. Kaynak sağlayıcının ülkesi ve gizlilik uygulamaları sizinle kaynak sağlayıcı arasındaki ilişkinin kapsamındadır.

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
Akıncılar Media Hub çocuklara yönelik bağımsız bir hizmet değildir; satın alma ve destek yazışmalarını yetişkinlerin yapması gerekir. Çocuk modu, cihazı yöneten yetişkinin kendi cihazında kullandığı bir ebeveyn denetimi aracıdır. Çocuk profiline ilişkin bilgiler yalnızca cihazda tutulur ve sunucuya gönderilmez. Profil adı olarak çocuğu doğrudan tanımlayan gereksiz bilgi kullanmamanızı öneririz.

Bir çocuğa ait verinin yetkisiz biçimde işlendiğini düşünen veli veya vasi, akincilartechnology@gmail.com adresinden silme ya da inceleme talebinde bulunabilir.

# 15. Otomatik karar verme, reklam ve izleme
- Deneme süresinin bitmesi ve Premium durumunun sunucudaki kayda göre uygulanması otomatik işlenir. Bir hata olduğunu düşünüyorsanız yukarıdaki yöntemle itiraz edebilirsiniz.
- Yapay zekâ asistanı yalnızca arama ve öneri üretir; hakkınızda hukuki veya benzer ölçüde önemli sonuç doğuran bir karar vermez. Üretilen sonuçlar hatalı olabilir.
- İzleme geçmişi, favoriler, profiller ve listeler davranışsal reklam hedeflemesi veya özel nitelikli bilgi çıkarımı için kullanılmaz. Uygulamada reklam veya izleme (tracking) amaçlı üçüncü taraf yazılım kitaplığı yoktur.

# 16. Değişiklikler ve iletişim
Veri kategorileri, amaçları, alıcıları veya hukuki sebepleri değişirse bu metin, ilgili yeni işlem başlamadan önce güncellenir ve gerektiğinde uygulamada size yeniden sunulur. Açık rıza gerektiren yeni bir işlem ayrıca onayınıza sunulur.

Veri sorumlusu: Tolga Vural — Akıncılar Media Hub
KVKK ve ilgili kişi başvuruları: akincilartechnology@gmail.com
Satın alma ve destek: Telegram @giyotinX''',
    r'''Version: 2026.12.20-2
Effective date: 20 December 2026

This notice is prepared under Article 10 of the Turkish Personal Data Protection Law No. 6698 (“KVKK”) and the Communiqué on the Procedures and Principles to be Followed in Fulfilling the Obligation to Inform, to inform you when your personal data is obtained. Reading this notice or continuing from the acceptance screen only shows that you have been informed; it does not mean you have given explicit consent to any processing that requires it.

# 1. Data controller
Under the KVKK, your personal data is processed by Tolga Vural (“Akıncılar Media Hub”) as the data controller, within the scope described below.
- Address: Küçükçekmece / Istanbul, Türkiye
- KVKK and data subject requests, copyright notices and support: akincilartechnology@gmail.com
- Purchases and support (Telegram): @giyotinX

# 2. Nature of the service
Akıncılar Media Hub is only an independent media player. It does not provide, sell or rebroadcast channels, live streams, movies, series, IPTV subscriptions, M3U lists, Xtream or Stalker accounts, or stream servers.

You do not need to create a membership or account, or give an email address or phone number, to use the App. The lists, IPTV account details, profiles, favorites and watch history you add stay on your device and are not sent to Akıncılar servers.

The media you play is sent directly between the source you added and your device. Akıncılar servers do not host, record or see the stream being played.

# 3. Categories of personal data processed
Data is processed only when you use the related feature.

A) Data sent to or created on the Akıncılar server (license and proxy server):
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
Akıncılar Media Hub:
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

Connections to your own IPTV or media provider are made directly from your device on your instruction. That provider does not process data on behalf of Akıncılar Media Hub; it may process your IP address, your own access details and the requested media address under its own rules.

# 9. Transfers abroad
The servers of providers such as Cloudflare, TMDB, Google, Stremio and Telegram may be outside Türkiye. The license and proxy server runs on Cloudflare’s global network, so the country where data is processed may vary with that network. When you use the related feature, your personal data may therefore be processed abroad as far as needed to provide the service.

Transfers abroad are made in accordance with KVKK Art. 9; the transfer mechanism is assessed provider by provider. The movie/series information and AI features are optional; if you do not use them, no data is sent to these providers.

Connecting directly to the IPTV provider you chose does not mean Akıncılar Media Hub uses that provider as its data processor. The provider’s country and privacy practices fall within your relationship with that provider.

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
Akıncılar Media Hub is not an independent service directed at children; purchase and support correspondence must be made by adults. Kids mode is a parental-control tool used by the adult who manages the device, on their own device. Information about a kids profile is kept only on the device and is not sent to the server. We recommend not using unnecessary information that directly identifies a child as a profile name.

A parent or guardian who believes a child’s data has been processed without authorization can request deletion or review at akincilartechnology@gmail.com.

# 15. Automated decisions, advertising and tracking
- The end of the trial period and the Premium status being applied according to the server record are processed automatically. If you think there is an error, you can object using the method above.
- The AI assistant only produces searches and suggestions; it does not make decisions about you that have legal or similarly significant effects. Its results may be inaccurate.
- Watch history, favorites, profiles and lists are not used for behavioral ad targeting or for inferring special-category information. The App contains no third-party software library for advertising or tracking.

# 16. Changes and contact
If the data categories, purposes, recipients or legal bases change, this notice is updated before the new processing begins and, where necessary, presented to you again in the App. A new processing activity that requires explicit consent is put to you separately.

Data controller: Tolga Vural — Akıncılar Media Hub
KVKK and data subject requests: akincilartechnology@gmail.com
Purchases and support: Telegram @giyotinX''',
  ),
  'iade': _LegalDoc(
    'Abonelik İptal ve İade Politikası',
    'Cancellation and Refund Policy',
    r'''# Premium
Premium, seçtiğiniz paketin süresi boyunca cihazınıza tanımlanır. Süre bitince otomatik olarak sona erer.

# İptal
Premium'u dilediğiniz zaman kullanmayı bırakabilirsiniz. Ödenen süre sonuna kadar kullanım devam eder.

# İade
Dijital hizmet olduğundan, Premium cihazınıza tanımlandıktan sonra iade yapılmaz. Ancak aşağıdaki durumlarda iade talep edebilirsiniz:
- Ödemeye rağmen Premium tanımlanmadıysa ve sorun giderilemediyse,
- Aynı paket için mükerrer ödeme yapıldıysa.

# Talep
Satıcı: Tolga Vural, Küçükçekmece / İstanbul
İade ve iptal talepleriniz için akincilartechnology@gmail.com adresine e-posta gönderin.''',
    r'''# Premium
Premium is assigned to your device for the duration of the plan you choose. It ends automatically when the period is over.

# Cancellation
You can stop using Premium at any time. Use continues until the end of the paid period.

# Refunds
As this is a digital service, refunds are not given once Premium has been assigned to your device. You may request a refund if:
- Premium was not assigned despite payment and the issue could not be resolved,
- A duplicate payment was made for the same plan.

# Requests
Seller: Tolga Vural, Küçükçekmece / Istanbul
Email us at akincilartechnology@gmail.com for cancellation and refund requests.''',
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
    r'''# İçerik
Uygulama herhangi bir yayın veya medya içeriği barındırmaz. Oynatılan içerik, kullanıcının eklediği kaynaklardan gelir.

# Telif hakkı
Telif hakkıyla korunan içeriklere yalnızca hak sahibinin izni veya yasal dayanak varsa erişmelisiniz. Telif haklarını ihlal eden kullanım yasaktır.

# Bildirim
Uygulamanın telif hakkınızı ihlal ettiğini düşünüyorsanız akincilartechnology@gmail.com adresine, eser ve talebinizi belirterek e-posta ile bildirebilirsiniz. Bildirimler incelenir.''',
    r'''# Content
The App does not host any stream or media content. The content played comes from sources added by the user.

# Copyright
You should only access copyrighted content with the permission of the rights holder or a legal basis. Use that infringes copyright is prohibited.

# Notices
If you believe the App infringes your copyright, you can notify us by email at akincilartechnology@gmail.com, stating the work and your request. Notices are reviewed.''',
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

  @override
  void dispose() {
    _sc.dispose();
    _fn.dispose();
    super.dispose();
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
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                controller: _sc,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
                children: widgets,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
