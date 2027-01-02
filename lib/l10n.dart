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
  // Teşhis metinleri (EPG durumu, liste açılış süresi, oynatma bilgisi) uzun olabilir.
  if (s.startsWith('EPG veritabanı') ||
      s.startsWith('Motor: ') ||
      RegExp(r'(^|• )(ilk açılış|canlı \d+|\d+ içerik)').hasMatch(s)) {
    return _trFrag(s);
  }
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
    if ((r = _suf(s, '" gizlendi. Ayarlar > Portal bölümünden geri açabilirsin.')) !=
        null) {
      return '"${r!.substring(1)}" hidden. You can turn it back on under Settings > Portal.';
    }
  }

  // --- yeni: dinamik metinler ---
  if ((r = _pre(s, 'Eşleşen: ')) != null && s.endsWith(' kategori')) {
    return 'Matches: ${r!.substring(0, r!.length - ' kategori'.length)} categories';
  }
  if ((r = _pre(s, 'Canlı Yayınlar\n')) != null) {
    return 'Live TV\n${r!.replaceAll(' Kanal • Yayın Akışı', ' Channels • Schedule')}';
  }
  final bgm = RegExp(r'^(\d\d\.\d\d \d\d:\d\d) • (.*)$').firstMatch(s);
  if (bgm != null) return '${bgm.group(1)} • ${_trBgNote(bgm.group(2)!)}';
  if ((r = _pre(s, 'Bağlantı: ')) != null) return 'Connections: $r';
  if ((r = _pre(s, 'Portal yanıtı: ')) != null) return 'Portal response: $r';
  if ((r = _pre(s, 'Kaldığın yerden devam: ')) != null) return 'Resume from: $r';
  if ((r = _pre(s, 'Premium aktif · ')) != null) return 'Premium active · ${_trParts(r!)}';
  if ((r = _pre(s, 'Aktif · ')) != null) return 'Active · ${_trParts(r!)}';
  if ((r = _pre(s, 'Satın al · ')) != null) return 'Buy · ${_trParts(r!)}';
  if ((r = _pre(s, 'Deneme: ')) != null && s.endsWith(' gün kaldı · Paketleri gör')) {
    return 'Trial: ${r!.substring(0, r!.length - ' gün kaldı · Paketleri gör'.length)} days left · View plans';
  }
  if ((r = _pre(s, 'Deneme süresi: ')) != null && s.endsWith(' gün kaldı')) {
    return 'Trial: ${r!.substring(0, r!.length - ' gün kaldı'.length)} days left';
  }
  if ((r = _suf(s, ' günlük deneme süren sona erdi')) != null) return 'Your $r-day trial has ended';
  if ((r = _pre(s, 'Yardım: ')) != null) return 'Help: $r';
  if ((r = _pre(s, 'Sürüm: ')) != null) return 'Version: $r';
  if ((r = _pre(s, 'Sürüm ')) != null) return 'Version $r';
  if (s.startsWith('DENEME ') && s.endsWith(' GÜN')) {
    return 'TRIAL ${s.substring(7, s.length - 4)} DAYS';
  }
  if ((r = _pre(s, 'Bölüm ')) != null && RegExp(r'^\d+$').hasMatch(r!)) return 'Episode $r';
  if ((r = _pre(s, 'Başla S')) != null) {
    final m2 = RegExp(r'^(\d+)B(\d+)$').firstMatch(r!);
    if (m2 != null) return 'Start S${m2.group(1)}E${m2.group(2)}';
  }
  if ((r = _pre(s, 'Sıradaki: ')) != null) return 'Next: $r';
  if (s.startsWith('ŞİMDİ  •  ')) return 'NOW  •  ${s.substring(10).replaceAll(' dk', ' min')}';
  if (s.startsWith('SIRADAKİ  •  ')) return 'NEXT  •  ${s.substring(13)}';
  if ((r = _pre(s, 'Yükleniyor (%')) != null && s.endsWith(')')) {
    return 'Loading (${r!.substring(0, r!.length - 1)}%)';
  }
  if ((r = _pre(s, 'Program rehberi hazırlanıyor… ')) != null) {
    return 'Preparing the program guide… ${_trFrag(r!)}';
  }
  if ((r = _pre(s, 'ÇÖZÜLEMEDİ (')) != null) return 'CANNOT DECODE ($r';
  if ((r = _pre(s, 'Görüntü biçimi (')) != null && s.endsWith(') bu cihazda çözülemiyor')) {
    return 'Video format (${r!.substring(0, r!.length - ') bu cihazda çözülemiyor'.length)}) cannot be decoded on this device';
  }
  if ((r = _pre(s, 'Ses biçimi (')) != null && s.endsWith(') bu cihazda çözülemiyor')) {
    return 'Audio format (${r!.substring(0, r!.length - ') bu cihazda çözülemiyor'.length)}) cannot be decoded on this device';
  }
  if ((r = _suf(s, '\n(IMDB puanına göre yüksekten düşüğe)')) != null) {
    return '${tr(r!)}\n(highest to lowest IMDB rating)';
  }
  if ((r = _pre(s, 'Film • ')) != null) return 'Movie • $r';
  if ((r = _pre(s, 'Dizi • ')) != null) return 'Series • $r';
  if ((r = _pre(s, 'Canlı • ')) != null) return 'Live • $r';
  if ((r = _pre(s, 'Otomatik (ŞU AN: ')) != null && s.endsWith('). Rehber ileri ise geri alınır.')) {
    return 'Automatic (CURRENT: ${r!.substring(0, r!.length - '). Rehber ileri ise geri alınır.'.length).replaceAll(' sa', ' h').replaceAll('Yok', 'None')}). If the guide is ahead it is moved back.';
  }
  if ((r = _pre(s, 'Gemini sunucusuna bağlanılamadı. İnternet bağlantını, VPN/DNS ayarını kontrol et. (')) != null) {
    return 'Could not reach the Gemini server. Check your internet connection and VPN/DNS settings. ($r';
  }
  if ((r = _pre(s, 'Yapay zeka modeline şu an ulaşılamıyor, biraz sonra tekrar dene. (')) != null) {
    return 'The AI model is unavailable right now, try again shortly. ($r';
  }
  final qm = RegExp(r'^Bugünkü (\d+) (ücretsiz )?sorgu hakkın doldu\. (.*)$').firstMatch(s);
  if (qm != null) {
    final n = qm.group(1);
    return qm.group(2) != null
        ? "You've used all $n free queries for today. Get Premium for 15 queries a day or try again tomorrow."
        : "You've used all $n queries for today. Try again tomorrow.";
  }
  if (s.startsWith('EPG veritabanı') ||
      RegExp(r'(^|• )(ilk açılış|canlı \d+|\d+ içerik)').hasMatch(s) ||
      s.startsWith('Motor: ')) {
    return _trFrag(s);
  }
  if (s.startsWith('S') && s.contains(' B')) {
    final m = _epLabel.firstMatch(s);
    if (m != null) return 'S${m.group(1)} E${m.group(2)}${m.group(3)}';
  }
  return s;
}


/// Arka plan EPG güncellemesinin durum notunu çevirir ("rehber güncellendi • ..." vb.).
const List<List<String>> _kBgNote = [
  ['rehber güncellendi', 'guide updated'],
  ['rehber güncel', 'guide up to date'],
  ['rehber alınamadı', 'guide could not be fetched'],
  ['stalker rehberi güncel', 'stalker guide up to date'],
  ['EPG adresi bulunamadı', 'EPG address not found'],
  ['veritabanı açılamadı', 'database could not be opened'],
  ['etkin liste bulunamadı', 'no active list found'],
  ['EPG yenilendi', 'EPG refreshed'],
  ['EPG yenilenemedi', 'EPG could not be refreshed'],
  ['hata:', 'error:'],
];

String _trBgNote(String s) {
  var o = _trFrag(s);
  for (final p in _kBgNote) {
    o = o.replaceAll(p[0], p[1]);
  }
  return o;
}

/// "A · B · C" biçimli birleşik metinlerin her parçasını ayrı çevirir.
String _trParts(String s) => s.split(' · ').map(tr).join(' · ');

/// Teşhis metinlerinde (EPG durumu, liste açılış süresi, oynatma bilgisi) bilinen
/// Türkçe parçaları İngilizceye çevirir. Yalnızca bu metinlere uygulanır.
const List<List<String>> _kFrag = [
  ['EPG veritabanı AÇILAMADI', 'EPG database COULD NOT BE OPENED'],
  ['EPG veritabanı okunamadı', 'EPG database could not be read'],
  ['EPG veritabanı tamam', 'EPG database OK'],
  ['liste yüklenirken indiriliyor…', 'downloading while the list loads…'],
  ['liste hazırlanıyor, EPG bekliyor…', 'preparing the list, waiting for EPG…'],
  ['oynatıcı açık, sonra denenecek', 'player is open, will retry later'],
  ['stalker: portal toplu rehber vermedi (kanal bazlı çalışır)', 'stalker: portal gave no bulk guide (works per channel)'],
  ['stalker rehberi indiriliyor…', 'downloading stalker guide…'],
  ['stalker rehberi hazır:', 'stalker guide ready:'],
  ['stalker rehberi alınamadı:', 'stalker guide failed:'],
  ['otomatik saat farkı:', 'automatic time offset:'],
  ['indiriliyor…', 'downloading…'],
  ['işleniyor…', 'processing…'],
  ['başlıyor…', 'starting…'],
  ['indirme ', 'download '],
  ['hazır:', 'ready:'],
  ['işleme ', 'processing '],
  ['ayrıştırma ', 'parsing '],
  ['yazma ', 'writing '],
  ['bekleme ', 'waiting '],
  ['diğer ', 'other '],
  [' sn', ' s'],
  ['Son hata:', 'Last error:'],
  ['hata:', 'error:'],
  ['açılış:', 'open:'],
  ['dosya ', 'file '],
  [' program', ' programs'],
  [' dk', ' min'],
  ['ilk açılış', 'first open'],
  ['okuma+çözme', 'read+parse'],
  ['gruplama', 'grouping'],
  ['toplam', 'total'],
  ['canlı ', 'live '],
  [' içerik', ' items'],
  ['Motor:', 'Engine:'],
  ['Çözücü:', 'Decoder:'],
  ['Kodek:', 'Codec:'],
  ['Çözünürlük:', 'Resolution:'],
  ['HDR: EVET', 'HDR: YES'],
  ['HDR: HAYIR', 'HDR: NO'],
  ['FFmpeg: VAR', 'FFmpeg: YES'],
  ['FFmpeg: YOK', 'FFmpeg: NO'],
  ['Kare/sn:', 'FPS:'],
  ['kaynak', 'source'],
  ['Ses:', 'Audio:'],
  ['Atlanan: ekran', 'Dropped: display'],
  ['çözücü', 'decoder'],
  ['geciken', 'late'],
  ['A/V farkı:', 'A/V offset:'],
  ['Tampon:', 'Buffer:'],
  ['Durum:', 'State:'],
  ['hazır/çalıyor', 'ready/playing'],
  ['hazır/duraklatıldı', 'ready/paused'],
  ['çalıyor', 'playing'],
  ['duraklatıldı', 'paused'],
  ['ilk kare:', 'first frame:'],
  ['Arayüz:', 'UI:'],
  ['kare yok', 'no frames'],
  ['kare/sn', 'fps'],
  ['en uzun', 'longest'],
  ['takılan', 'janks'],
  [' sn', ' s'],
];

String _trFrag(String s) {
  var o = s;
  for (final p in _kFrag) {
    o = o.replaceAll(p[0], p[1]);
  }
  return o;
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
  'Güncelle\'ye basınca yeni sürüm uygulamanın içinde indirilir ve kurulum ekranı açılır. Verilerin ve Premium\'un korunur.': 'Tapping Update downloads the new version inside the app and opens the install screen. Your data and Premium are kept.',
  'İndiriliyor…': 'Downloading…',
  'Premium bulunamadı': 'Premium not found',
  'Ödemeden sonra aktivasyon birkaç dakika sürebilir.': 'Activation can take a few minutes after payment.',
  'YENİ': 'NEW',
  'Güncelle\'ye bas': 'Tap Update',
  'Yeni sürüm uygulamanın içinde iner.': 'The new version downloads inside the app.',
  'Yükle\'ye dokun': 'Tap Install',
  'İndirme bitince kurulum ekranı otomatik açılır.': 'When the download finishes the install screen opens automatically.',
  'İzin isterse onayla': 'Allow if it asks',
  'Hazır!': 'All set!',
  'Uygulama yenilenir; verilerin ve Premium\'un korunur.': 'The app is refreshed; your data and Premium are kept.',
  'Tema rengi': 'Theme color',
  'Seçtiğin renk anında uygulanır.': 'The color you pick is applied instantly.',
  'Siyah-Beyaz': 'Black & White',
  'Mavi': 'Blue',
  'Mor': 'Purple',
  'Kırmızı': 'Red',
  'Turuncu': 'Orange',
  'Pembe': 'Pink',
  'Altın': 'Gold',
  'Turkuaz': 'Teal',
  'Yenilikler': 'What\'s new',
  'Nasıl güncellenir?': 'How to update',
  'Devam etmek için bu güncelleme gerekli.': 'This update is required to continue.',
  'Aşağıdaki Güncelle butonuna bas.': 'Tap the Update button below.',
  'Güncelleme uygulamanın içinde iner, bitince kurulum ekranı otomatik açılır.': 'The update downloads inside the app and the install screen opens automatically.',
  'Açılan ekranda Yükle\'ye dokun.': 'On the screen that opens, tap Install.',
  'İlk seferde izin isterse izni verip geri dön ve Tekrar dene\'ye bas.': 'If it asks for permission the first time, allow it, come back and tap Try again.',
  'Kurulum bitince uygulama yenilenir. Verilerin ve Premium\'un korunur.': 'When the install finishes the app is refreshed. Your data and Premium are kept.',
  'Kurulum başlatılıyor…': 'Starting install…',
  'Tekrar dene': 'Try again',
  'İndirme başarısız. İnternetini kontrol edip tekrar dene.': 'Download failed. Check your connection and try again.',
  'Kurulum için "bu kaynaktan yüklemeye izin ver" ayarını aç, sonra geri dönüp tekrar dene.': 'Turn on "Allow from this source" in the settings, then come back and try again.',
  'Kurulum başlatılamadı. Tekrar dene.': 'Could not start the install. Try again.',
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
  'EN POPÜLER': 'MOST POPULAR',
  'EN AVANTAJLI': 'BEST VALUE',
  '/ ay': '/ month',
  '/ yıl': '/ year',
  'tek sefer': 'one-time',
  '1 ay kullanım': '1 month of use',
  '2 ay bedava': '2 months free',
  '5 ay bedava': '5 months free',
  'Bir kez öde, hep kullan': 'Pay once, use forever',
  'Sınırsız oynatma listesi': 'Unlimited playlists',
  'Yapay zeka ile arama ve öneri': 'AI search and recommendations',
  'IMDb puanları': 'IMDb ratings',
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
  "Açıklama yok": "No description",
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
  "Kategorilerde ara": "Search categories",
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
  "Oynatma listesi ekleniyor…": "Adding playlist…",
  "Başarılı": "Success",
  "Yükleniyor…": "Loading…",
  "İlerleme durumu": "Progress",
  "Anlık işlem": "Current task",
  "Kategoriler düzenleniyor…": "Organizing categories…",
  "Kumanda ile yönet: [Geri] İptal": "Remote: [Back] Cancel",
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
  "Uygulamada dene": "Try in the app",
  "Harici oynatıcı bulunamadı": "No external player found",
  "Bu videoyu harici olarak açmak için VLC veya MX Player yüklü olmalı.": "You need VLC or MX Player installed to open this video externally.",
  "VLC yükle": "Install VLC",
  "MX Player yükle": "Install MX Player",
  "Cihazınız 4K desteklemiyor": "Your device doesn't support 4K",
  "Bu film yalnızca 4K.": "This movie is only available in 4K.",
  "Bu bölüm yalnızca 4K.": "This episode is only available in 4K.",
  "Cihazınızın işlemcisi bu çözünürlükte donanımsal video çözmeyi desteklemiyor. Sorun uygulamadan kaynaklanmıyor.": "Your device's processor can't hardware-decode video at this resolution. This isn't a problem with the app.",
  "Video": "Video",
  "Cihazın en büyük genişliği": "Device's maximum width",
  "Yine de izlemek için VLC veya MX Player ile deneyebilirsiniz. Orada da takılabilir.": "You can still try VLC or MX Player. It may stutter there too.",
  "Geri dön": "Go back",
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
  "Oynatma Listesi Ekle": "Add Playlist",
  "Bu uygulama yalnızca bir medya oynatıcıdır; hiçbir kanal, film, dizi veya yayın içeriği barındırmaz ve sağlamaz. Eklenen listelerin sorumluluğu kullanıcıya aittir.": "This app is only a media player; it does not host or provide any channels, movies, series or broadcasts. Users are responsible for the playlists they add.",
  "Yayın, Film & Dizi ara": "Search channels, movies & series",
  "Son İzlenenler": "Recently Watched",
  "Son Eklenenler": "Recently Added",
  "Film ara...": "Search movies...",
  "Dizi ara...": "Search series...",
  "Sonuçlar": "Results",
  "Altyazı ayarları": "Subtitle settings",
  "Sonraki bölüm": "Next episode",
  "Otomatik: Açık": "Auto: On",
  "Otomatik: Kapalı": "Auto: Off",
  "Bölüm bitince otomatik geçer": "Plays automatically when one ends",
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
  "Ses çözücü": "Audio decoder",
  "Donanım": "Hardware",
  "libVLC sesi her zaman yazılımla çözer": "libVLC always decodes audio in software",
  "Oynatıcı motoru": "Player engine",
  "Film ve dizide kullanılır": "Used for movies and series",
  "Oynatma hatası, yeniden deneniyor…": "Playback error, retrying…",
  "Oynatma hatası": "Playback error",
  "Hayvanlar": "Animals",
  "Karakterler": "Characters",
  "Medya": "Media",
  "Doğa": "Nature",
  "Portreler": "Portraits",
  "Medya & Oyun": "Media & Games",
  "Doğa & Elementler": "Nature & Elements",
  "Avatar Seç": "Choose Avatar",
  "Profil oluştur": "Create profile",
  "Profilleri yönet": "Manage profiles",
  "Kim izliyor?": "Who's watching?",
  "İzlemeye devam etmek için bir profil seçin": "Choose a profile to keep watching",
  "Düzenlemek istediğin profili seç": "Choose the profile you want to edit",
  "Başlamak için ilk profilini ekle": "Add your first profile to get started",
  "Profilleri Yönet": "Manage Profiles",
  "Ebeveyn Kontrolü": "Parental Controls",
  "Son İzlenen: ": "Last watched: ",
  "Çocuk Modu Aktif": "Kids Mode On",
  "Profil şifresi": "Profile password",
  "Çocuk modu": "Kids mode",
  "Yanlış şifre": "Wrong password",
  "Ebeveyn PIN": "Parent PIN",
  "Şifreyi değiştir": "Change password",
  "Şifreyi kaldır": "Remove password",
  "Şifre yok": "No password",
  "Girişte şifre sorulur": "Password asked on entry",
  "Yetişkin içerik gizlenir, Ayarlar PIN ister": "Adult content hidden, Settings asks for PIN",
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
    "© 2026 Akıncılar IPTV Player. Tüm hakları saklıdır.": "© 2026 Akıncılar IPTV Player. All rights reserved.",
  "Akıncılar IPTV Player’a aittir. İzinsiz kopyalanması, çoğaltılması veya dağıtılması yasaktır.": "Akıncılar IPTV Player is owned by its developer. Copying, reproducing or distributing it without permission is prohibited.",
  "Program rehberi (EPG) hazırlanıyor, birkaç dakika sürebilir. En fazla 8 dakika beklenir.": "Preparing the program guide (EPG), this can take a few minutes. The wait is limited to 8 minutes.",
  "Liste eklenirken program rehberi (EPG) de indirilir. Liste büyükse bu işlem birkaç dakika sürebilir; lütfen bekle. En fazla 8 dakika beklenir. Bu süre dolarsa liste açılır, ancak rehber arka planda işlenmeye devam edebilir ve bazı programlar biraz geç görünebilir.": "While the playlist is being added, the program guide (EPG) is downloaded too. For large lists this can take a few minutes; please wait. The wait is limited to 8 minutes. After that the list opens, but the guide may keep processing in the background and some programs may appear a little later.",
  "Liste eklenirken program rehberi (EPG) de indirilir. Liste büyükse bu işlem birkaç dakika sürebilir; lütfen bekle.": "While the playlist is being added, the program guide (EPG) is downloaded too. For large lists this can take a few minutes; please wait.",
  "Program rehberi (EPG) hazırlanıyor, birkaç dakika sürebilir. En fazla 8 dakika beklenir; sonrasında rehber arka planda işlenmeye devam edebilir.": "The program guide (EPG) is being prepared and may take a few minutes. The wait is limited to 8 minutes; after that the guide may keep processing in the background.",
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
  "4K/1080p: oynatıcıda ışık ve cam efektlerini kapatır, tamponu büyütür, EPG işlemini yayında durdurur": "4K/1080p: turns off glow and glass effects in the player, enlarges the buffer, pauses EPG processing while playing",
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
  "Ses gecikmesi": "Audio delay",
  "Sesi öne al": "Play audio earlier",
  "Sesi geciktir": "Delay audio",
  "Saati göster": "Show clock",
  "Kaldığın Yerden Devam Et": "Continue Watching",
  "Baştan başlat": "Start over",
  "Kilidi aç": "Unlock",
  "Devam et": "Resume",
  "Sıfırla": "Reset",
  "Kaldığın yer silindi": "Resume point removed",
  "Ekranı kilitle": "Lock screen",
  "Üstte saati göster": "Show the clock at the top",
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
  "Türkçe": "Turkish",
  "Flutter Texture (varsayılan, metin altyazı)": "Flutter Texture (default, text subtitles)",
  "Oynatıcı": "Player",
  "Yok": "None",
  "EPG arka planda güncelleme": "Background EPG update",
  "Uygulama kapalıyken de güncellenir": "Also updates while the app is closed",
  "Yalnızca uygulama açıkken güncellenir": "Updates only while the app is open",
  "Son arka plan güncellemesi": "Last background update",
  "Henüz çalışmadı": "Has not run yet",
  "EPG arka planda güncellensin mi?": "Update the EPG in the background?",
  "Uygulama kapalıyken rehber yaklaşık 6 saatte bir güncellenir. İnternet ve pil kullanır.": "While the app is closed, the guide updates about every 6 hours. Uses internet and battery.",
  "Evet, arka planda güncellensin": "Yes, update in the background",
  "Hayır, eski şekilde devam et": "No, keep it as before",
  "EPG saat farkı": "EPG time offset",
  "Rehber gerçek yayından ileride ise (sırası gelmemiş program \"şimdi\" görünüyorsa) eksi değer ver.": "If the guide is ahead of the real broadcast (an upcoming program shows as \"now\"), use a negative value.",
  "EPG'yi yenile": "Refresh EPG",
  "Rehberi baştan indirir ve işler": "Re-downloads and processes the guide from scratch",
  "EPG yenileniyor, birkaç dakika sürebilir…": "Refreshing the EPG, this may take a few minutes…",
  "Elle ayarlandı. Rehber ileride görünüyorsa − değer ver.": "Set manually. If the guide appears ahead, use a negative value.",
  "Video yüzeyi (Media3)": "Video surface (Media3)",
  "Varsayılan Flutter Texture. Görüntü/altyazı sorunu olursa TextureView veya SurfaceView dene; sonra içeriği yeniden aç": "Default is Flutter Texture. If you have picture or subtitle problems, try TextureView or SurfaceView, then reopen the content",
  "Cam efekti (bulanıklık)": "Glass effect (blur)",
  "Oynatıcı arayüzünde bulanık cam görünümü. Zayıf cihazda takılırsa kapat": "Blurred glass look in the player UI. Turn it off if it stutters on a weak device",
  "Arayüz stili": "Interface style",
  "Neon • dokununca Klasik olur": "Neon • tap to switch to Classic",
  "Klasik (varsayılan) • dokununca Neon olur": "Classic (default) • tap to switch to Neon",
  "Klasik": "Classic",
  "Neon": "Neon",
  "Yapay zekayı sınırlarına kadar kullan ✨": "Push AI to its limits ✨",
  "Ücretsiz günlük 5 sorgu hakkın var. Premium satın al, günde 15 sorguyla yapay zekayla keşfetmeye daha çok devam et.": "You get 5 free queries a day. Get Premium for 15 queries a day and keep exploring with AI.",
  "Liste açılış süresi": "List load time",
  "Henüz ölçülmedi (liste önbellekten açılınca görünür)": "Not measured yet (shown once the list opens from cache)",
  "EPG durumu": "EPG status",
  "Açık kaynak lisansları": "Open-source licenses",
  "Film ve dizi bilgileri (açıklama, oyuncular, görseller) TMDB API kullanılarak sağlanır. Bu ürün TMDB API'sini kullanır ancak TMDB tarafından onaylanmamış veya sertifikalandırılmamıştır.\n\nThis product uses the TMDB API but is not endorsed or certified by TMDB.": "Movie and series information (descriptions, cast, images) is provided using the TMDB API. This product uses the TMDB API but is not endorsed or certified by TMDB.",
  "Tek seferlik ödeme": "One-time payment",
  "Satın alma yalnızca Google Play üzerinden yapılır ve bu sürümde henüz etkin değil.": "Purchases are made only through Google Play and are not yet enabled in this version.",
  "Satın alma Google Play üzerinden yapılır.": "Purchases are made through Google Play.",
  "E-posta gönder": "Send e-mail",
  "Aşağıdaki mesajı e-posta ile bize gönder, sana yardımcı olalım.": "E-mail us the message below and we will help you.",
  "Yardım al (E-posta)": "Get help (E-mail)",
  "Telefonunla QR kodu okutarak e-postayı telefonundan da gönderebilirsin.": "Scan the QR code to send the e-mail from your phone.",
  "E-posta uygulaması bulunamadı. Adres kopyalandı.": "No e-mail app found. Address copied.",
  "Yardım ve destek": "Help and support",
  "Satın alımı geri yükle": "Restore purchase",
  "Google Play’e ulaşılamadı. Daha sonra tekrar deneyin.": "Could not reach Google Play. Please try again later.",
  "Satın alma yalnızca Google Play sürümünde yapılır.": "Purchases are only available in the Google Play version.",
  "Süresiz": "Unlimited",
  "Geçersiz yanıt": "Invalid response",
  "Mesaj kopyalandı": "Message copied",
  "Mesajı kopyala": "Copy message",
  "Cihaz kimliği kopyalandı": "Device ID copied",
  "Bu cihaz için aktif Premium bulunamadı": "No active Premium found for this device",
  "Hesap kontrol ediliyor…": "Checking account…",
  "Son İzlenen": "Recently Watched",
  "Canlı Yayınlar\nYayın Akışı": "Live TV\nSchedule",
  "Tüm Filmler • Kategoriler • 4K Ultra HD": "All Movies • Categories • 4K Ultra HD",
  "Bu sayfa gizli. Ayarlar > Arayüz bölümünden açabilirsin.": "This page is hidden. You can turn it back on in Settings > Interface.",
  "Haber": "News",
  "Spor": "Sports",
  "Belgesel": "Documentary",
  "Dram": "Drama",
  "Bilim Kurgu": "Sci-Fi",
  "Yerli": "Local",
  "Detay": "Details",
  "Yasal bilgiler": "Legal information",
  "Koşullar, gizlilik, KVKK, iade, veri silme, telif": "Terms, privacy, data protection, refunds, data deletion, copyright",
  "Yeni Eklenenler": "Recently Added",
  "Diziler • Sezonlar • Yeni Eklenenler": "Series • Seasons • Recently Added",
  "Yabancı": "Foreign",
  "Popüler": "Popular",
  "Suç": "Crime",
  "Kategoriyi gizle": "Hide category",
  "Afişleri sırala": "Sort posters",
  "Film": "Movie",
  "Yaratıcı": "Creator",
  "Güncelleme Gerekli": "Update Required",
  "Yeni Bir Güncelleme Mevcut": "A New Update Is Available",
  "İndiriliyor… lütfen bekleyin": "Downloading… please wait",
  "Korku filmleri": "Horror movies",
  "Aksiyon": "Action",
  "Bilim kurgu": "Sci-fi",
  "Dizi öner": "Recommend a series",
  "Korku filmleri öner": "Recommend horror movies",
  "Aksiyon filmleri öner": "Recommend action movies",
  "Bilim kurgu filmleri öner": "Recommend sci-fi movies",
  "Merhaba! Ben senin AI asistanınım. \"Korku filmleri öner\" yaz; seçili listendeki o türün en yüksek IMDB puanlı 3 filmini getireyim. Her \"öner\" dediğinde sıradaki 3 filmi veririm.": "Hi! I'm your AI assistant. Type \"Recommend horror movies\" and I'll bring the 3 highest IMDB-rated movies of that genre from your selected list. Each time you say \"recommend\" I give you the next 3.",
  "Örn: korku filmleri öner": "e.g. recommend horror movies",
  "Gemini tarafından desteklenmektedir · Yapay zeka hata yapabilir.": "Powered by Gemini · AI can make mistakes.",
  "İşte spor kanalları:": "Here are the sports channels:",
  "Seçili listede bu türe uygun film bulamadım. Başka bir tür dene.": "I couldn't find a matching movie for this genre in the selected list. Try another genre.",
  "Seçili listede bu türe uygun dizi bulamadım. Başka bir tür dene.": "I couldn't find a matching series for this genre in the selected list. Try another genre.",
  "Bu türdeki tüm önerileri gösterdim. Tekrar \"öner\" dersen en yüksek puanlıdan yeniden başlarım.": "I've shown all suggestions for this genre. If you say \"recommend\" again I'll start over from the highest rated.",
  "İşte bu listeden önerilerim": "Here are my picks from this list",
  "Sıradaki 3 öneri (IMDB puanına göre):": "Next 3 picks (by IMDB rating):",
  "Gemini yanıt vermedi (zaman aşımı). İnternet bağlantını ve VPN/DNS ayarını kontrol edip tekrar dene.": "Gemini did not respond (timeout). Check your internet connection and VPN/DNS settings and try again.",
  "Yapay zekâdan boş yanıt geldi, tekrar dene.": "The AI returned an empty response, please try again.",
  "Gemini şu an yoğun, tüm modeller denendi. Birkaç saniye sonra tekrar dene.": "Gemini is busy right now, all models were tried. Try again in a few seconds.",
  "Yapay zeka şu an kullanılamıyor (uygulamada anahtar tanımlı değil).": "AI is unavailable right now (no key is configured in the app).",
  "Oynat/Durdur": "Play/Pause",
  "donmuş": "frozen",
  "kaldığın yerden devam ediliyor": "resuming where you left off",
  "kare yok": "no frames",
  "5 sn geri": "5 s back",
  "5 sn ileri": "5 s forward",
  "Hızlı (az bekleme)": "Fast (short wait)",
  "Güvenli (takılmaya karşı)": "Safe (anti-stutter)",
  "Dengeli": "Balanced",
  "Hızlı – kanal hemen açılır, takılma olabilir": "Fast – the channel opens right away, may stutter",
  "Dengeli – önerilen": "Balanced – recommended",
  "Güvenli – kanal geç açılır ama takılma azalır": "Safe – the channel opens later but stuttering is reduced",
  "Canlı yayın tamponu": "Live stream buffer",
  "Oynatma bilgisi": "Playback info",
  "Okunuyor…": "Reading…",
  "Baştan başlat (Tamam)": "Start over (OK)",
  "Baştan başlat ▼": "Start over ▼",
  "CANLI": "LIVE",
  "Önek ile işaretle": "Select by prefix",
  "Önek ile kategori seç": "Select categories by prefix",
  "Önek (örn. DE, AU, TR)": "Prefix (e.g. DE, AU, TR)",
  "Algılanan önekler": "Detected prefixes",
  "Bunları işaretle (gizle)": "Select these (hide)",
  "Bunların işaretini kaldır (göster)": "Deselect these (show)",
  "Sadece bunları göster (diğerlerini gizle)": "Show only these (hide the rest)",
  "Bunları kilitle": "Lock these",
  "Bunların kilidini kaldır": "Unlock these",
  "Sadece bunlar açık kalsın (diğerlerini kilitle)": "Keep only these open (lock the rest)",
  "SINIRSIZ": "UNLIMITED",
  "AYLIK": "MONTHLY",
  "YILLIK": "YEARLY",
  "Deneme": "Trial",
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
