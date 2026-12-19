part of 'main.dart';

// Yasal metinlerin sürümü. Worker'daki LEGAL_VERSION ile aynı tut; metinler değişince artır,
// kullanıcıdan yeniden onay istenir.
const String kLegalVersion = '2026.12.20-1';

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

  Widget _link(BuildContext context, String label, String page) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => LegalDocScreen(page: page))),
          icon: const Icon(Icons.article_outlined, size: 18),
          label: fm.Text(label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_ok == true) return widget.child;
    if (_ok == null) {
      return const Scaffold(backgroundColor: Color(0xFF0A0D14));
    }
    String t(String tr, String en) => isEn ? en : tr;
    const white = TextStyle(color: Colors.white, fontSize: 14);
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                fm.Text(
                  t('Yasal Bilgilendirme ve Kullanıcı Sorumluluğu',
                      'Legal Notice and User Responsibility'),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                fm.Text(
                  t('Akıncılar IPTV Pro yalnızca bir medya oynatıcıdır; içerik sağlamaz. Devam etmeden önce aşağıdaki metinleri okuyun.',
                      'Akıncılar IPTV Pro is only a media player and provides no content. Please read the documents below before continuing.'),
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 8),
                _link(context, t('Kullanım Koşulları', 'Terms of Use'), 'kosullar'),
                _link(context, t('Gizlilik Politikası', 'Privacy Policy'), 'gizlilik'),
                _link(context, t('KVKK Aydınlatma Metni', 'Data Protection Notice'),
                    'kvkk'),
                _link(context, t('Abonelik İptal ve İade Politikası',
                    'Cancellation and Refund Policy'), 'iade'),
                _link(context, t('Telif Hakkı ve İçerik Politikası',
                    'Copyright and Content Policy'), 'telif'),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _terms,
                  onChanged: (v) => setState(() => _terms = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: fm.Text(
                      t('Kullanım Koşullarını ve Gizlilik Politikasını okudum ve kabul ediyorum.',
                          'I have read and accept the Terms of Use and Privacy Policy.'),
                      style: white),
                ),
                CheckboxListTile(
                  value: _resp,
                  onChanged: (v) => setState(() => _resp = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: fm.Text(
                      t('Eriştiğim IPTV listelerinden, adreslerden ve içerikten sorumlu olduğumu anlıyorum.',
                          'I understand that I am responsible for the IPTV lists, URLs and content I access.'),
                      style: white),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70),
                        onPressed: () => SystemNavigator.pop(),
                        child: fm.Text(t('Reddet ve Çık', 'Decline and Exit')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (_terms && _resp) ? _accept : null,
                        child: fm.Text(
                            t('Kabul Et ve Devam Et', 'Accept and Continue')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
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
    r'''6698 sayılı Kişisel Verilerin Korunması Kanunu (“KVKK”) m.10 uyarınca hazırlanmış aydınlatma metnidir.

# 1. Veri sorumlusu
Tolga Vural (Akıncılar IPTV Player)
Küçükçekmece / İstanbul
E-posta: akincilartechnology@gmail.com

# 2. İşlenen kişisel veriler
- Cihaz kimliği: Android kimliğinden türetilmiş, cihaza özgü bir tanımlayıcı.
- Premium ve deneme bilgisi: deneme başlangıcı, paket türü ve bitiş tarihi.
- Bağlantı bilgisi: sunucuya bağlanırken IP adresi ve istek zamanı gibi teknik bilgiler.
- Yapay zekâ özelliğine yazdığınız arama metni.
- Satın alma, destek, iade ve talep yazışmalarında paylaştığınız bilgiler: e-posta adresi, Telegram kullanıcı adı, ödeme ile ilgili bildirimler.

Hesaplarınız, profilleriniz, favorileriniz, izleme geçmişiniz ve ayarlarınız yalnızca cihazınızda tutulur; bize aktarılmaz. IPTV kullanıcı adı ve şifreniz yalnızca bağlandığınız IPTV sağlayıcısına gönderilir.

# 3. Toplama yöntemi
Veriler; uygulamanın lisans sunucusuyla otomatik bağlantısı yoluyla ve bizimle e-posta veya Telegram üzerinden kurduğunuz iletişim yoluyla toplanır.

# 4. İşleme amaçları
- Premium ve deneme hakkınızın doğrulanması ve cihazınıza tanımlanması,
- Film/dizi bilgisi, yapay zekâ önerileri ve güncelleme kontrolü gibi özelliklerin sunulması,
- Satın alma, destek, iade ve taleplerin yürütülmesi,
- Bilgi güvenliğinin sağlanması ve kötüye kullanımın önlenmesi,
- Hukuki yükümlülüklerin yerine getirilmesi.

# 5. Hukuki sebepler (KVKK m.5/2)
- Sözleşmenin kurulması veya ifası (Premium ve deneme hizmeti),
- Hukuki yükümlülüğün yerine getirilmesi,
- Bir hakkın tesisi, kullanılması veya korunması,
- Veri sorumlusunun meşru menfaati (güvenlik ve kötüye kullanımın önlenmesi).

# 6. Verilerin aktarılması
Veriler, yalnızca hizmetin sunulması için gerekli ölçüde şu taraflara aktarılabilir: sunucu altyapı sağlayıcısı (Cloudflare), film/dizi bilgisi sağlayıcısı (TMDB), yapay zekâ özelliği kullanılırsa Google (Gemini) ve yazışmalar için Telegram veya e-posta hizmet sağlayıcınız. Bu sağlayıcıların bir kısmının sunucuları yurt dışında olabilir; yurt dışına aktarım KVKK m.9 hükümlerine tabidir. Yasal talep olması halinde yetkili kamu kurumlarıyla da paylaşılabilir. Verileriniz satılmaz ve reklam amacıyla kullanılmaz.

# 7. Saklama süresi
Veriler, hizmetin sunulması için gerekli süre boyunca ve ilgili mevzuattaki saklama süreleri kadar tutulur. Süre sonunda silinir veya anonim hale getirilir.

# 8. Haklarınız (KVKK m.11)
- Kişisel verilerinizin işlenip işlenmediğini öğrenme,
- İşlenmişse buna ilişkin bilgi talep etme,
- İşleme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme,
- Yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme,
- Eksik veya yanlış işlenmişse düzeltilmesini isteme,
- KVKK m.7 çerçevesinde silinmesini veya yok edilmesini isteme ve bunun aktarılan üçüncü kişilere bildirilmesini isteme,
- İşlenen verilerin otomatik sistemlerle analiz edilmesi sonucunda aleyhinize bir sonuç çıkmasına itiraz etme,
- Kanuna aykırı işleme nedeniyle zarara uğramanız halinde zararın giderilmesini talep etme.

# 9. Başvuru
Taleplerinizi akincilartechnology@gmail.com adresine e-posta ile iletebilirsiniz. Kimliğinizi doğrulamak için gerekli bilgileri (ör. cihaz kimliği) başvurunuzda belirtmeniz gerekebilir. Başvurular, talebin niteliğine göre en geç otuz gün içinde yanıtlanır.''',
    r'''Notice prepared under Article 10 of the Turkish Personal Data Protection Law No. 6698 (“KVKK”).

# 1. Data controller
Tolga Vural (Akıncılar IPTV Player)
Küçükçekmece / Istanbul, Türkiye
Email: akincilartechnology@gmail.com

# 2. Personal data processed
- Device identifier: a device-specific identifier derived from the Android ID.
- Premium and trial information: trial start, plan type and expiry date.
- Connection information: technical details such as IP address and request time when connecting to the server.
- The search text you type into the AI feature.
- Information you share in purchase, support, refund and request correspondence: email address, Telegram username, payment-related notices.

Your accounts, profiles, favorites, watch history and settings are stored only on your device and are not sent to us. Your IPTV username and password are sent only to the IPTV provider you connect to.

# 3. Collection method
Data is collected through the App's automatic connection to the license server and through your communication with us by email or Telegram.

# 4. Purposes
- Verifying your Premium and trial rights and assigning them to your device,
- Providing features such as movie/series information, AI suggestions and update checks,
- Handling purchases, support, refunds and requests,
- Ensuring information security and preventing abuse,
- Meeting legal obligations.

# 5. Legal bases (KVKK Art. 5/2)
- Establishment or performance of a contract (Premium and trial service),
- Compliance with a legal obligation,
- Establishment, exercise or protection of a right,
- Legitimate interests of the controller (security and abuse prevention).

# 6. Transfers
Data may be shared, only as far as needed to provide the service, with: the server infrastructure provider (Cloudflare), the movie/series information provider (TMDB), Google (Gemini) if the AI feature is used, and Telegram or your email provider for correspondence. Some of these providers may have servers abroad; transfers abroad are subject to KVKK Art. 9. Data may also be shared with competent public authorities when legally required. Your data is not sold and is not used for advertising.

# 7. Retention
Data is kept for as long as needed to provide the service and for the retention periods required by law. After that it is deleted or anonymized.

# 8. Your rights (KVKK Art. 11)
- To learn whether your personal data is processed,
- To request information if it has been processed,
- To learn the purpose of processing and whether it is used accordingly,
- To know the third parties to whom it is transferred in Türkiye or abroad,
- To request correction if incomplete or incorrect,
- To request deletion or destruction under KVKK Art. 7 and to have this notified to third parties to whom data was transferred,
- To object to an unfavorable result arising from analysis exclusively by automated systems,
- To claim compensation for damage caused by unlawful processing.

# 9. Applications
You can send your requests by email to akincilartechnology@gmail.com. You may need to include details needed to verify your identity (e.g. your device identifier). Applications are answered within thirty days at the latest, depending on the nature of the request.''',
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
