part of 'main.dart';

// Yasal metinlerin sürümü. Worker'daki LEGAL_VERSION ile aynı tut; metinler değişince artır,
// kullanıcıdan yeniden onay istenir.
const String kLegalVersion = '2026.12.19-2';

String legalUrl(String page) =>
    Uri.parse(kLicenseApi).replace(path: '/$page').toString();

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

  Widget _link(String label, String page) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => openUrl(legalUrl(page)),
          icon: const Icon(Icons.open_in_new, size: 18),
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
                _link(t('Kullanım Koşulları', 'Terms of Use'), 'kosullar'),
                _link(t('Gizlilik Politikası', 'Privacy Policy'), 'gizlilik'),
                _link(t('KVKK Aydınlatma Metni', 'Data Protection Notice'),
                    'kvkk'),
                _link(t('Abonelik İptal ve İade Politikası',
                    'Cancellation and Refund Policy'), 'iade'),
                _link(t('Telif Hakkı ve İçerik Politikası',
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

// Ayarlar → Hakkında → Yasal bilgiler: tüm yasal metinlerin listesi. Metinler Worker'dan
// (tarayıcıda) açılır; açık kaynak lisansları uygulamanın kendi ekranında gösterilir.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  Widget _head(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
        child: fm.Text(text,
            style: const TextStyle(
                color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
      );

  Widget _tile(IconData icon, String title, String sub, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: const Color(0xFF15171F),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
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
    void web(String page) => openUrl(legalUrl(page));
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0D14),
        foregroundColor: Colors.white,
        title: fm.Text(t('Yasal Metinler', 'Legal')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _head(t('Koşullar ve Politikalar', 'Terms and Policies')),
          _tile(Icons.description, t('Kullanım Koşulları', 'Terms of Use'),
              t('Kullanıcı ve lisans sözleşmesi', 'User and license agreement'),
              () => web('kosullar')),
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
