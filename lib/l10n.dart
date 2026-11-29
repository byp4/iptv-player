part of 'main.dart';

// ---- Çok dilli arayüz (TR / EN) ----
// Metinler kodda Türkçe yazılı kalır; İngilizce seçiliyken Text widget'ı ve
// tr() bunları aşağıdaki sözlükten çevirir. Yeni bir metin eklerken buraya
// İngilizcesini de ekle; bulunamazsa Türkçe hâliyle görünür.

bool get isEn => app.s('lang', 'tr') == 'en';

/// Dil değişince (veya ayarlar yüklenince) artırılır; Text'ler buna bağlıdır.
final ValueNotifier<int> langTick = ValueNotifier<int>(0);

class LangScope extends InheritedNotifier<ValueNotifier<int>> {
  const LangScope({super.key, required super.notifier, required super.child});
}

void _watchLang(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<LangScope>();

/// Flutter'ın Text'inin yerine geçer: metni seçili dile çevirip çizer.
class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
  });
  @override
  Widget build(BuildContext context) {
    _watchLang(context);
    return fm.Text(
        tr(data),
        style: style,
        textAlign: textAlign,
        overflow: overflow,
        maxLines: maxLines,
        softWrap: softWrap,
      );
  }
}

String? _pre(String s, String p) => s.startsWith(p) ? s.substring(p.length) : null;
String? _suf(String s, String x) =>
    s.endsWith(x) ? s.substring(0, s.length - x.length) : null;

final _epLabel = RegExp(r'^S(\d+) B(\d+)(.*)$');

String tr(String s) {
  if (s.isEmpty || !isEn) return s;
  final d = _kEn[s];
  if (d != null) return d;
  return _trDyn(s);
}

String _trDyn(String s) {
  if (s.length > 220) return s;
  String? r;
  if ((r = _pre(s, 'Hata: ')) != null) return 'Error: ${tr(r!)}';
  if ((r = _suf(s, ' öğe')) != null) return '$r items';
  if ((r = _pre(s, 'Sezon ')) != null) return 'Season $r';
  if ((r = _pre(s, 'Şimdi: ')) != null) return 'Now: $r';
  if ((r = _suf(s, ' Dk Kaldı')) != null) return '$r min left';
  if ((r = _pre(s, 'Bitiş: ')) != null) return 'Expires: $r';
  if ((r = _pre(s, 'Yayın akışı • ')) != null) return 'Schedule • $r';
  if ((r = _pre(s, 'Alındı: ')) != null) return 'Received: $r';
  if ((r = _pre(s, 'Diğer adresler: ')) != null) return 'Other addresses: $r';
  if ((r = _pre(s, 'Şu an: ')) != null) return 'Current: $r';
  if ((r = _pre(s, 'Sunucu hatası: ')) != null) return 'Server error: $r';
  if ((r = _pre(s, 'Portal hatası: ')) != null) return 'Portal error: $r';
  if ((r = _pre(s, 'Portala bağlanılamadı')) != null) {
    return 'Could not connect to the portal$r';
  }
  if ((r = _pre(s, 'Kayıtlı (')) != null) return 'Saved ($r';
  if ((r = _pre(s, 'API anahtarı geçersiz veya yetkisiz olabilir. (')) != null) {
    return 'The API key may be invalid or unauthorized. ($r';
  }
  if ((r = _suf(s, ' yükleniyor…')) != null) return 'Loading ${tr(r!)}…';
  if ((r = _suf(s, ' kategori gizli')) != null) return '$r categories hidden';
  if ((r = _suf(s, ' kategori işaretli')) != null) return '$r categories selected';
  if (s.startsWith('"')) {
    if ((r = _suf(s, '" silinsin mi?')) != null) {
      return 'Delete "${r!.substring(1)}"?';
    }
    if ((r = _suf(s, '", favorileri ve listeleri silinsin mi?')) != null) {
      return 'Delete "${r!.substring(1)}", its favorites and lists?';
    }
    if ((r = _suf(s, '" gizlendi. Ayarlar > IPTV bölümünden geri açabilirsin.')) !=
        null) {
      return '"${r!.substring(1)}" hidden. You can turn it back on under Settings > IPTV.';
    }
  }
  if (s.startsWith('S') && s.contains(' B')) {
    final m = _epLabel.firstMatch(s);
    if (m != null) return 'S${m.group(1)} E${m.group(2)}${m.group(3)}';
  }
  return s;
}

/// Telefona sunulan QR yükleme sayfasını seçili dile çevirir.
String trPage(String html) {
  if (!isEn) return html;
  var h = html;
  for (final p in _kPage) {
    h = h.replaceAll(p[0], p[1]);
  }
  return h;
}

const Map<String, String> _kEn = {
  'Güncellemeleri denetle': 'Check for updates',
  'Yeni sürüm var': 'New version available',
  'Güncelleme gerekli': 'Update required',
  'Sonra': 'Later',
  'Güncelle': 'Update',
  'Uygulaman güncel': 'Your app is up to date',
  'Güncelleme kontrol edilemedi. İnternetini kontrol et.': 'Could not check for updates. Check your connection.',
  'Güncelle\'ye basınca APK indirilir; indirilen dosyaya dokunup kurulumu onayla. Verilerin ve Premium\'un korunur.': 'Tapping Update downloads the APK; open the downloaded file and confirm the install. Your data and Premium are kept.',
  'AKTİF': 'ACTIVE',
  'Premium\'a Geç': 'Go Premium',
  'Cihaz kimliğin': 'Your device ID',
  'Nasıl satın alınır?': 'How to buy',
  'Cihaz kimliğini kopyala': 'Copy the device ID',
  'Yukarıdaki kutuya dokunman yeterli.': 'Just tap the box above.',
  'Paketini seç ve satın al': 'Choose a plan and buy',
  'Sağdaki satın al butonuna dokun.': 'Tap the buy button on the right.',
  'Aktivasyon': 'Activation',
  'Ödemeden sonra Premium bu cihaz kimliğine tanımlanır. Aşağıdan kontrol et.': 'After payment, Premium is assigned to this device ID. Check it below.',
  'Aktivasyonu kontrol et': 'Check activation',
  'Paketini seç': 'Choose your plan',
  'Premium ile neler kazanırsın?': 'What you get with Premium',
  'Aylık': 'Monthly',
  'Yıllık': 'Yearly',
  'Ömür Boyu': 'Lifetime',
  'EN POPÜLER': 'MOST POPULAR',
  'EN AVANTAJLI': 'BEST VALUE',
  '/ ay': '/ month',
  '/ yıl': '/ year',
  'tek sefer': 'one-time',
  '1 ay kullanım': '1 month of use',
  '2 ay bedava': '2 months free',
  'Bir kez öde, hep kullan': 'Pay once, use forever',
  'Sınırsız oynatma listesi': 'Unlimited playlists',
  'Yapay zeka ile arama ve öneri': 'AI search and recommendations',
  'IMDb puanları ve yaş bilgisi': 'IMDb ratings and age info',
  'Çoklu profil': 'Multiple profiles',
  'TV rehberi (EPG)': 'TV guide (EPG)',
  'Tüm güncellemeler dahil': 'All updates included',
  'Öncelikli destek': 'Priority support',
  'Reklamsız, kesintisiz kullanım': 'Ad-free, uninterrupted use',
  'Ödeme satıcı sayfasında yapılır. Premium bu cihaz kimliğine tanımlanır.': 'Payment is made on the seller page. Premium is assigned to this device ID.',
  'Süre bitince devam etmek için Premium gerekir.': 'Premium is required to continue after the trial ends.',
  'Uygulamayı kullanmaya devam etmek için Premium satın al.': 'Buy Premium to keep using the app.',
  'Bu cihaz için aktif Premium bulunamadı. Ödemeden sonra aktivasyon birkaç dakika sürebilir.': 'No active Premium found for this device. Activation may take a few minutes after payment.',
  'Sunucuya ulaşılamadı. İnternet bağlantını kontrol edip tekrar dene.': 'Could not reach the server. Check your connection and try again.',
  'Premium aktif! Keyifli seyirler.': 'Premium is active! Enjoy.',
  'Aktivasyon sunucusu henüz ayarlanmadı.': 'Activation server is not configured yet.',
  'Fragman': 'Trailer',
  'İzleme Listesi': 'Watchlist',
  'Oyuncular': 'Cast',
  'Benzer İçerikler': 'More Like This',
  'Sezonlar': 'Seasons',
  'Dizi': 'Series',
  'Listeme Ekle': 'Add to My List',
  'Listemden Çıkar': 'Remove from My List',
  'Listemden çıkarıldı': 'Removed from My List',
  'Listem > Filmler\'e eklendi': 'Added to My List > Movies',
  'Listem > Diziler\'e eklendi': 'Added to My List > Series',
  'Listende henüz film yok': 'No movies in your list yet',
  'Listende henüz dizi yok': 'No series in your list yet',
  'Film veya dizi sayfasındaki "Listeme Ekle" düğmesini kullan.': 'Use the "Add to My List" button on a movie or series page.',
  "Önizleme için Tamam, tam ekran için tekrar Tamam": "OK to preview, OK again for fullscreen",
  "Kanal Rehberi": "Channel Guide",
  "<< 3 Saat": "<< 3 Hours",
  "3 Saat >>": "3 Hours >>",
  "Şimdi": "Now",
  "Bilgi Yok": "No Info",
  "Program bilgisi yok": "No program info",
  "Rehber önizlemesi": "Guide preview",
  "Kanala basınca küçük ekranda oynat, tekrar basınca tam ekran": "Press a channel to play it in the small screen, press again for fullscreen",
  "Ara": "Search",
  "Temizle": "Clear",
  "Oynatma listesi ekle": "Add playlist",
  "Oynatma listesini yönet": "Manage playlists",
  "Oynatma listesini düzenle": "Edit playlist",
  "Oynatma listesini sil": "Delete playlist",
  "Oynatma Listeleri": "Playlists",
  "Liste": "Playlist",
  "Kullanıcı oluştur": "Create user",
  "Hesabı sil": "Delete account",
  "Vazgeç": "Cancel",
  "Sil": "Delete",
  "M3U • Yüklenen dosya": "M3U • Uploaded file",
  "Hesaplar": "Accounts",
  "Hesap ekle": "Add account",
  "Bu profilde henüz liste yok": "No playlists in this profile yet",
  "Liste adresini gir": "Enter the playlist URL",
  "Sunucu, kullanıcı adı ve şifreyi gir": "Enter server, username and password",
  "Portal adresini gir": "Enter the portal address",
  "MAC adresi AA:BB:CC:DD:EE:FF biçiminde olmalı": "MAC address must be in the format AA:BB:CC:DD:EE:FF",
  "Listem": "My list",
  "Hesabı düzenle": "Edit account",
  "Telefondan yükle (QR)": "Upload from phone (QR)",
  "QR kodu okut, listeyi telefondan gönder": "Scan the QR code and send the list from your phone",
  "Hesap adı (isteğe bağlı)": "Account name (optional)",
  "M3U liste adresi (URL)": "M3U playlist URL",
  "Sunucu (ör. http://ornek.com:8080)": "Server (e.g. http://example.com:8080)",
  "Kullanıcı adı": "Username",
  "Şifre": "Password",
  "Portal adresi (ör. http://ornek.com/c/)": "Portal address (e.g. http://example.com/c/)",
  "MAC adresi": "MAC address",
  "Bu cihazın MAC adresini kullan": "Use this device's MAC address",
  "Sağlayıcının verdiği MAC adresini gir ya da bu cihazın MAC adresini sağlayıcına kayıt ettir.": "Enter the MAC address your provider gave you, or register this device's MAC address with your provider.",
  "Kaydet": "Save",
  "Gemini API anahtarı": "Gemini API key",
  "Anahtarı yapıştır": "Paste the key",
  "Yalnızca bu cihazda saklanır": "Stored only on this device",
  "Canlı TV": "Live TV",
  "Canlı TV kanallarından öner": "Suggest from live TV channels",
  "Bugün spor": "Sports today",
  "Bugün spor yayını yapan kanalları göster": "Show channels broadcasting sports today",
  "Aksiyon filmler": "Action movies",
  "Bir aksiyon filmi göster": "Show me an action movie",
  "Türk kanallar": "Turkish channels",
  "Türk kanallarını göster": "Show Turkish channels",
  "Komedi": "Comedy",
  "Komedi filmleri öner": "Suggest comedy movies",
  "Bir şey öner": "Suggest something",
  "Bana izlemek için bir şey öner": "Suggest something for me to watch",
  "İstek limiti aşıldı, biraz sonra tekrar dene.": "Rate limit exceeded, try again shortly.",
  "Yapay zeka için Gemini API anahtarı gerekli. Aşağıdaki düğmeyle ekleyebilirsin.": "A Gemini API key is required for AI. You can add it with the button below.",
  "Bugünkü 50 sorgu hakkın doldu. Yarın tekrar dene.": "You've used all 50 queries for today. Try again tomorrow.",
  "İşte bulduklarım:": "Here's what I found:",
  "Yapay Zeka Arama": "AI Search",
  "Merhaba! Ben senin AI asistanınım. Yayınlar, filmler veya diziler hakkında sor – örn. \"Futbol nerede yayınlanıyor?\" veya \"Bir aksiyon filmi göster\"": "Hello! I'm your AI assistant. Ask me about channels, movies or series – e.g. \"Where is the football match on?\" or \"Show me an action movie\"",
  "Anahtar ekle": "Add key",
  "Düşünüyor…": "Thinking…",
  "Yayın, film, dizi sor...": "Ask about channels, movies, series...",
  "Gemini tarafından desteklenmektedir · Yapay zeka hata yapabilir. Önemli bilgileri lütfen doğrulayın.": "Powered by Gemini · AI can make mistakes. Please verify important information.",
  "Sırala": "Sort",
  "Bu kategoriyi gizle": "Hide this category",
  "İptal": "Cancel",
  "Tüm Kategoriler": "All Categories",
  "Favoriler": "Favorites",
  "Kategorileri gizle": "Hide categories",
  "Kategori sıralaması": "Category order",
  "Kategorileri gizle / göster": "Hide / show categories",
  "Listeyi yenile": "Refresh list",
  "Bu bölümde içerik yok": "No content in this section",
  "Tümü": "All",
  "Trend Filmler": "Trending Movies",
  "Trend Diziler": "Trending Series",
  "Ara...": "Search...",
  "Kanal ara...": "Search channels...",
  "İçerik bulunamadı": "No content found",
  "Henüz favori yok": "No favorites yet",
  "Henüz izlenen yok": "Nothing watched yet",
  "Kanal, film veya dizi ara": "Search channel, movie or series",
  "En az 2 harf yaz": "Type at least 2 letters",
  "Sonuç yok": "No results",
  "Varsayılan": "Default",
  "En iyi puan": "Top rated",
  "Yeni eklenen": "Recently added",
  "Otomatik": "Auto",
  "Telefon": "Phone",
  "TV / geniş ekran": "TV / large screen",
  "TS (varsayılan)": "TS (default)",
  "Dahili oynatıcı": "Built-in player",
  "Sistem seçici": "System chooser",
  "Küçük": "Small",
  "Orta": "Medium",
  "Büyük": "Large",
  "Çok büyük": "Extra large",
  "Beyaz": "White",
  "Sarı": "Yellow",
  "Yeşil": "Green",
  "Camgöbeği": "Cyan",
  "Filmler": "Movies",
  "Diziler": "Series",
  "Diğer": "Other",
  "Kanal": "Channel",
  "Liste okunuyor…": "Reading list…",
  "Liste yükleniyor…": "Loading list…",
  "Liste işleniyor…": "Processing list…",
  "Listede içerik bulunamadı": "No content found in the list",
  "Hazırlanıyor…": "Preparing…",
  "Portala bağlanılıyor…": "Connecting to portal…",
  "Sınırsız": "Unlimited",
  "Hikâye": "Story",
  "Yönetmen": "Director",
  "Oyuncular & Ekip": "Cast & Crew",
  "Bilgi": "Info",
  "Şimdi İzle": "Watch Now",
  "Fragman İzle": "Watch Trailer",
  "Derece": "Rating",
  "Tür": "Genre",
  "Çıkış": "Release",
  "Süre": "Duration",
  "Bölüm bulunamadı": "No episodes found",
  "Bölümler": "Episodes",
  "EPG kaynağı (XMLTV)": "EPG source (XMLTV)",
  "Yenile": "Refresh",
  "EPG kaynağı": "EPG source",
  "Bu kanal için yayın akışı bulunamadı.\nXtream ve Stalker hesaplarında otomatik gelir. M3U için sağ üstteki bağlantı simgesinden XMLTV (EPG) adresi ekleyebilirsin.": "No program guide found for this channel.\nIt comes automatically with Xtream and Stalker accounts. For M3U, add an XMLTV (EPG) address using the link icon at the top right.",
  "ŞİMDİ": "NOW",
  "Ana Sayfa": "Home",
  "Ayarlar": "Settings",
  "QR ile liste yükle": "Load list via QR",
  "Hesapları yönet": "Manage accounts",
  "Hesap": "Account",
  "Henüz hesap yok": "No accounts yet",
  "Yayın, Film & Dizi ara": "Search channels, movies & series",
  "Son İzlenenler": "Recently Watched",
  "Son izlenenler": "Recently watched",
  "Listeyi Yenile": "Refresh List",
  "Tam ekran (uzat)": "Fill screen (stretch)",
  "Küçült": "Shrink",
  "Yakınlaştır": "Zoom",
  "Önceki": "Previous",
  "Durdur": "Pause",
  "Oynat": "Play",
  "Sonraki": "Next",
  "Altyazı": "Subtitles",
  "Ses": "Audio",
  "Ekran": "Screen",
  "Favori": "Favorite",
  "Kapalı": "Off",
  "Bu yayında altyazı parçası bulunamadı.": "No subtitle track found in this stream.",
  "Ses / dublaj": "Audio / dub",
  "Bu yayında farklı bir ses parçası bulunamadı.": "No alternative audio track found in this stream.",
  "Ekran modu": "Screen mode",
  "Tüm kanallara uygula": "Apply to all channels",
  "Oynatma hızı": "Playback speed",
  "Otomatik (varsayılan)": "Auto (default)",
  "Donanım (kopyalı) – bozuk görüntüde dene": "Hardware (copy) – try if the picture is broken",
  "Yazılım (yavaş)": "Software (slow)",
  "Video çözücü": "Video decoder",
  "Altyazı seç": "Select subtitles",
  "Ses / dublaj seç": "Select audio / dub",
  "Görüntü bozuksa dene": "Try if the picture is broken",
  "Altyazı boyutu": "Subtitle size",
  "Altyazı rengi": "Subtitle color",
  "Harici oynatıcıda aç": "Open in external player",
  "Oynatıcı ayarları": "Player settings",
  "Oynatma hatası, yeniden deneniyor…": "Playback error, retrying…",
  "Oynatma hatası": "Playback error",
  "Hayvanlar": "Animals",
  "Karakterler": "Characters",
  "Medya": "Media",
  "Doğa": "Nature",
  "Profil oluştur": "Create profile",
  "Profilleri yönet": "Manage profiles",
  "Kim izliyor?": "Who's watching?",
  "Profil ekle": "Add profile",
  "Bitti": "Done",
  "Bir isim yaz": "Enter a name",
  "Profili sil": "Delete profile",
  "Profil Ekle": "Add Profile",
  "Profili Düzenle": "Edit Profile",
  "Profil adı": "Profile name",
  "Oluştur": "Create",
  "Sunucu başlatılamadı": "Could not start server",
  "Geçersiz veri": "Invalid data",
  "Sunucu, kullanıcı adı ve şifre gerekli": "Server, username and password are required",
  "Portal adresi gerekli": "Portal address is required",
  "Liste adresi gerekli": "Playlist URL is required",
  "Geçerli bir M3U dosyası değil": "Not a valid M3U file",
  "Yüklenen liste": "Uploaded list",
  "Gecersiz kod": "Invalid code",
  "Telefon bekleniyor…": "Waiting for phone…",
  "Ağ bağlantısı (Wi-Fi / Ethernet) bulunamadı.": "No network connection (Wi-Fi / Ethernet) found.",
  "Telefondan Liste Yükle": "Upload List from Phone",
  "1. Telefonun TV ile aynı Wi-Fi ağında olsun.\n2. Telefonun kamerasıyla QR kodu okut (veya adresi tarayıcıya yaz).\n3. Açılan sayfada listeni ekle ve Gönder'e bas.\n\nModemde port açmana gerek yok. Bu ekran kapanınca bağlantı da kapanır.": "1. Make sure your phone is on the same Wi-Fi network as the TV.\n2. Scan the QR code with your phone camera (or type the address into a browser).\n3. On the page that opens, add your list and tap Send.\n\nNo need to open any ports on your router. The connection closes when this screen closes.",
  "Yeni kod oluştur": "Generate new code",
  "Kapat": "Close",
  "Bekliyor": "Waiting",
  "LİSTEYİ YENİLE": "REFRESH LIST",
  "Açık": "On",
  "Arka plan kutulu": "Boxed background",
  "Kalın": "Bold",
  "Alt": "Bottom",
  "Yüksek": "High",
  "İngilizce": "English",
  "Almanca": "German",
  "Fransızca": "French",
  "Arapça": "Arabic",
  "Rusça": "Russian",
  "Her açılışta": "Every launch",
  "Günlük": "Daily",
  "Haftalık": "Weekly",
  "Yalnızca elle": "Manual only",
  "Donanım (hızlı)": "Hardware (fast)",
  "Donanım (kopyalı)": "Hardware (copy)",
  "Yazılım": "Software",
  "Profiller": "Profiles",
  "Oynatma": "Playback",
  "Dil": "Language",
  "Arayüz": "Interface",
  "Yapay Zeka": "AI",
  "Hakkında": "About",
  "Onayla": "Confirm",
  "Oynatma listesi değiştir": "Switch playlist",
  "Hesap yok": "No account",
  "Liste / portal ekle": "Add list / portal",
  "M3U, Xtream veya Stalker (MAC)": "M3U, Xtream or Stalker (MAC)",
  "Telefondan liste yükle (QR)": "Upload list from phone (QR)",
  "Verileri yenile": "Refresh data",
  "Aktif listeyi şimdi yeniden yükle": "Reload the active list now",
  "Aktif listeyi sil": "Delete active list",
  "Cihaz MAC adresi": "Device MAC address",
  "Sağlayıcına kayıt ettirmek için dokun ve kopyala": "Tap to copy and register with your provider",
  "MAC adresi kopyalandı": "MAC address copied",
  "Profil seçimini atla": "Skip profile selection",
  "Son kullanılan profili otomatik yükle": "Automatically load the last used profile",
  "Profil değiştir": "Switch profile",
  "Profili düzenle": "Edit profile",
  "Ad ve avatarı değiştir": "Change name and avatar",
  "Liste yenileme sıklığı": "List refresh frequency",
  "Liste açılışta ne zaman güncellensin": "When to update the list on launch",
  "Canlı yayın formatı": "Live stream format",
  "Xtream için TS veya HLS (M3U8)": "TS or HLS (M3U8) for Xtream",
  "Global kategorileri gizle": "Hide global categories",
  "Adında 'global' geçen kategorileri gizle": "Hide categories with 'global' in the name",
  "Canlı kategorilerini gizle": "Hide live categories",
  "Film kategorilerini gizle": "Hide movie categories",
  "Dizi kategorilerini gizle": "Hide series categories",
  "Canlı kategori sıralaması": "Live category order",
  "Film kategori sıralaması": "Movie category order",
  "Dizi kategori sıralaması": "Series category order",
  "Canlı yayın sıralama": "Live stream order",
  "Favori kanal sıralaması": "Favorite channel order",
  "Sıralama düzeni": "Sort order",
  "Ebeveyn kontrolü": "Parental controls",
  "PIN ile korunuyor": "Protected with PIN",
  "Geçmiş kanalları temizle": "Clear channel history",
  "Geçmiş filmleri temizle": "Clear movie history",
  "Geçmiş dizileri temizle": "Clear series history",
  "Bu işlem geri alınamaz.": "This action cannot be undone.",
  "Harici oynatıcı": "External player",
  "Yayınları başka bir uygulamada aç": "Open streams in another app",
  "Performans modu": "Performance mode",
  "4K ve 1080p takılmalarını azaltır": "Reduces stuttering in 4K and 1080p",
  "Görüntü bozuksa \"Donanım (kopyalı)\" dene": "If the picture is broken, try \"Hardware (copy)\"",
  "Tampon boyutu": "Buffer size",
  "Otomatik: canlıda 64 MB, filmde 128 MB": "Auto: 64 MB for live, 128 MB for movies",
  "Bazı sunucular için gerekebilir": "May be required by some servers",
  "Eklenmemiş": "Not added",
  "Uygulama dili": "App language",
  "Menü ve etiketlerin dili": "Language of menus and labels",
  "Varsayılan ses": "Default audio",
  "Tercih edilen ses parçası": "Preferred audio track",
  "Varsayılan altyazı": "Default subtitles",
  "Altyazı dilini otomatik seç": "Select subtitle language automatically",
  "Altyazılar için metin boyutu": "Text size for subtitles",
  "Altyazılar için metin rengi": "Text color for subtitles",
  "Altyazı stili": "Subtitle style",
  "Kalın, normal veya arka plan kutulu": "Bold, normal or boxed background",
  "Altyazı konumu": "Subtitle position",
  "Ekrandaki dikey konum": "Vertical position on screen",
  "Stilize kontur": "Stylized outline",
  "Okunabilirlik için gölge ekler": "Adds a shadow for readability",
  "Arayüz modu": "Interface mode",
  "TV, tablet veya telefon düzenini zorla": "Force TV, tablet or phone layout",
  "Saati gizle": "Hide clock",
  "Kaldığın Yerden Devam Et": "Continue Watching",
  "Baştan başlat": "Start over",
  "Kilidi aç": "Unlock",
  "Devam et": "Resume",
  "Sıfırla": "Reset",
  "Kaldığın yer silindi": "Resume point removed",
  "Ekranı kilitle": "Lock screen",
  "Üstteki saati gizle": "Hide the clock at the top",
  "Canlı sayfayı gizle": "Hide live page",
  "Menüden ve ana sayfadan kaldır": "Remove from menu and home page",
  "Film sayfasını gizle": "Hide movies page",
  "Dizi sayfasını gizle": "Hide series page",
  "Eklenmemiş. aistudio.google.com/apikey adresinden ücretsiz alabilirsin": "Not added. You can get one for free at aistudio.google.com/apikey",
  "Varsayılan: gemini-flash-latest": "Default: gemini-flash-latest",
  "Gemini modeli": "Gemini model",
  "Bugünkü kullanım": "Usage today",
  "Anahtarı sil": "Delete key",
  "Sürüm": "Version",
  "Paket adı": "Package name",
  "Ekran çözünürlüğü": "Screen resolution",
  "Akıncılar IPTV Player herhangi bir yayın veya medya içeriği barındırmaz, sağlamaz veya dağıtmaz. Yalnızca sizin eklediğiniz playlist ve yayın kaynaklarını oynatır. Eklediğiniz içeriğe erişim için yasal hakkınız olduğundan emin olmak sizin sorumluluğunuzdadır.": "Akıncılar IPTV Player does not host, provide or distribute any streams or media content. It only plays the playlists and stream sources that you add. It is your responsibility to make sure you have the legal right to access the content you add.",
  "Tüm verileri sil": "Delete all data",
  "Hesaplar, profiller, favoriler ve ayarlar silinir": "Accounts, profiles, favorites and settings will be deleted",
  "Tüm veriler silinsin mi?": "Delete all data?",
  "Hesaplar, profiller, favoriler ve ayarlar kalıcı olarak silinir.": "Accounts, profiles, favorites and settings will be permanently deleted.",
  "Tümünü işaretle": "Select all",
  "Seçimi temizle": "Clear selection",
  "Kategori yok (liste yüklendi mi?)": "No categories (is the list loaded?)",
  "PIN belirle": "Set PIN",
  "PIN değiştir": "Change PIN",
  "Mevcut PIN": "Current PIN",
  "Kilitli kategorileri seç": "Choose locked categories",
  "PIN gir": "Enter PIN",
  "Kilitli kategoriler": "Locked categories",
  "Ebeveyn kontrolünü kapat": "Turn off parental controls",
  "Kilitli kategorilerdeki içerikler açılırken PIN sorulur.": "A PIN is requested when opening content in locked categories.",
  "Tamam": "OK",
  "Yanlış PIN": "Wrong PIN",
  "Yeni PIN": "New PIN",
  "PIN (4-6 rakam)": "PIN (4-6 digits)",
  "PIN tekrar": "Repeat PIN",
  "En az 4 rakam gir": "Enter at least 4 digits",
  "PIN'ler aynı değil": "PINs do not match",
  "Kanal listesi alınamadı (MAC adresi kayıtlı mı?)": "Could not get the channel list (is the MAC address registered?)",
};

const List<List<String>> _kPage = [
  ["Gönderildi! Liste televizyonda yükleniyor.", "Sent! The list is loading on the TV."],
  ["Profil: <b>__N__</b> için liste yükle", "Upload a list for profile: <b>__N__</b>"],
  ["placeholder=\"http://ornek.com", "placeholder=\"http://example.com"],
  ["Liste adı (isteğe bağlı)", "List name (optional)"],
  ["M3U dosyası yükle", "Upload M3U file"],
  ["Gönderiliyor...", "Sending..."],
  ["Kullanıcı adı", "Username"],
  ["Portal adresi", "Portal address"],
  ["Xtream giriş", "Xtream login"],
  ["Liste Yükle", "Upload List"],
  ["M3U dosyası", "M3U file"],
  ["Dosya seçin", "Choose a file"],
  ["Liste türü", "List type"],
  ["M3U adresi", "M3U URL"],
  ["MAC adresi", "MAC address"],
  ["lang=\"tr\"", "lang=\"en\""],
  ["'Hata: '", "'Error: '"],
  ["Sunucu", "Server"],
  ["Gönder", "Send"],
  ["'Hata'", "'Error'"],
  ["Şifre", "Password"],
];
