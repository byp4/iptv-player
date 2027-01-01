part of 'main.dart';

// ======================================================================
//  PREMIUM / DENEME SİSTEMİ
//  - İlk açılıştan itibaren kTrialDays gün deneme.
//  - Deneme bitince ve Premium yoksa uygulama ProfileGate'te durur;
//    onun yerine PremiumScreen(locked: true) gösterilir.
//  - Premium, cihaz MAC adresine sunucudan sorulur (kLicenseApi).
//
//  SUNUCU SÖZLEŞMESİ:  GET {kLicenseApi}?mac=AA:BB:CC:DD:EE:FF
//  Yanıt (JSON):
//    {"active": true, "plan": "monthly|yearly|lifetime", "expires": "2027-11-28",
//     "trial_start": 1764300000000}          // ms (sunucunun ilk gördüğü an)
//    sınırsız plan için "expires" boş/null olabilir; aktif değilse {"active": false}
//  Cihaz kimliği ANDROID_ID'den türetilir: uygulama silinip yüklense de aynı
//  kalır. Deneme başlangıcını sunucu bu kimliğe göre saklar (sıfırlanmaz).
// ======================================================================

// ---- AYARLAR: kendi bilgilerinle değiştir ------------------------------
const int kTrialDays = 7;
// Sunucuyla en son başarılı doğrulamadan sonra internet yoksa Premium kaç gün daha çalışsın.
const int kOfflineDays = 7;
const String kLicenseApi = 'https://giyotin-lisans.cyberprot3st.workers.dev/license';
// Google Play derlemesi (--dart-define=PLAY=true).
const bool kPlayBuild = bool.fromEnvironment('PLAY');
// Play Integrity için Google Cloud proje numarası (0 = kapalı).
const int kCloudProject = int.fromEnvironment('CLOUD_PROJECT');
// Destek yalnızca e-posta ile verilir.
const String kSupportEmail = 'akincilartechnology@gmail.com';
const String kContactText = kSupportEmail;
const String kContactUrl = 'mailto:$kSupportEmail';

// ---- Lisans Worker'ının yanıtını doğrulamak için genel anahtar (public key) --------------
// Bu anahtar açıkta olsa (APK'da gömülü olsa) SORUN DEĞİL: genel anahtarla imza yalnızca
// DOĞRULANIR, ÜRETİLEMEZ. Özel anahtar (private key) yalnızca Worker'ın Secrets'ında durur.
// Birisi kLicenseApi adresini kendi sahte sunucusuna çevirse bile, o sahte sunucu bu imzayı
// üretemeyeceği için "active: true" yanıtı reddedilir (aşağıdaki _verifyLicSig çağrısına bakın).
//
// ECDSA P-256 doğrulaması burada HARİCİ BİR PAKET OLMADAN, yalnızca dart:core BigInt ile elle
// yazılmıştır (standart NIST P-256 eğri denklemi). Bunun nedeni: ilk denemede kullanılan
// 'cryptography' paketi, Android'de gerçek premium kullanıcılarda doğrulamayı sessizce
// başarısız kılıp Premium'u kaybettirdi (muhtemelen bu paketin ECDSA'yı yalnızca tarayıcı/ek
// native eklenti ile çalıştırması, düz Android'de çalışmaması). Elle yazılmış bu sürüm,
// Worker'ın gerçek anahtarıyla üretilmiş imzalara karşı ayrıca (Python'da, bu değişiklikten
// önce) test edildi.
final BigInt _p256P = BigInt.parse(
    'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
    radix: 16);
final BigInt _p256A = _p256P - BigInt.from(3);
final BigInt _p256B = BigInt.parse(
    '5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b',
    radix: 16);
final BigInt _p256N = BigInt.parse(
    'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551',
    radix: 16);
final BigInt _p256Gx = BigInt.parse(
    '6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296',
    radix: 16);
final BigInt _p256Gy = BigInt.parse(
    '4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5',
    radix: 16);

const List<int> _kLicPubX = [
  119, 250, 166, 241, 80, 144, 177, 27, 24, 49, 44, 132, 127, 134, 176, 189,
  133, 89, 97, 81, 66, 73, 11, 197, 193, 171, 24, 162, 228, 116, 157, 69,
];
const List<int> _kLicPubY = [
  71, 244, 28, 51, 96, 120, 109, 90, 4, 23, 89, 192, 132, 5, 219, 176, 186,
  116, 173, 189, 156, 136, 172, 217, 140, 248, 159, 127, 157, 107, 66, 69,
];

BigInt _bytesToBigInt(List<int> bytes) {
  BigInt r = BigInt.zero;
  for (final b in bytes) {
    r = (r << 8) | BigInt.from(b);
  }
  return r;
}

BigInt _modInv(BigInt x, BigInt m) {
  // m asal (p ve n ikisi de asal) → Fermat'nın küçük teoremi: x^-1 = x^(m-2) mod m.
  return x.modPow(m - BigInt.two, m);
}

// P-256 nokta işlemleri JACOBIAN koordinatlarda (X, Y, Z; Z == 0 → sonsuz nokta).
// Eski afin sürüm her toplama/katlamada modPow ile ters alıyordu (imza başına ~770 ters):
// zayıf TV kutularında UI izolatını DAKİKALARCA kilitliyordu. Bu sürümde tek bir ters var.
typedef _J = (BigInt, BigInt, BigInt);
final _J _jInf = (BigInt.one, BigInt.one, BigInt.zero);
final BigInt _b2 = BigInt.two, _b3 = BigInt.from(3), _b4 = BigInt.from(4), _b8 = BigInt.from(8);

_J _jDbl(_J pt) {
  final (x, y, z) = pt;
  if (z == BigInt.zero || y == BigInt.zero) return _jInf;
  final d = (z * z) % _p256P;
  final g = (y * y) % _p256P;
  final be = (x * g) % _p256P;
  final al = (_b3 * (x - d) * (x + d)) % _p256P; // a = -3 eğrisi
  final x3 = (al * al - _b8 * be) % _p256P;
  final z3 = ((y + z) * (y + z) - g - d) % _p256P;
  final y3 = (al * (_b4 * be - x3) - _b8 * g * g) % _p256P;
  return (x3, y3, z3);
}

_J _jAdd(_J p1, _J p2) {
  final (x1, y1, z1) = p1;
  final (x2, y2, z2) = p2;
  if (z1 == BigInt.zero) return p2;
  if (z2 == BigInt.zero) return p1;
  final z1z1 = (z1 * z1) % _p256P;
  final z2z2 = (z2 * z2) % _p256P;
  final u1 = (x1 * z2z2) % _p256P;
  final u2 = (x2 * z1z1) % _p256P;
  final s1 = (y1 * z2 % _p256P * z2z2) % _p256P;
  final s2 = (y2 * z1 % _p256P * z1z1) % _p256P;
  final h = (u2 - u1) % _p256P;
  if (h == BigInt.zero) {
    return (s2 - s1) % _p256P == BigInt.zero ? _jDbl(p1) : _jInf;
  }
  final i = ((_b2 * h) * (_b2 * h)) % _p256P;
  final j = (h * i) % _p256P;
  final r = (_b2 * (s2 - s1)) % _p256P;
  final v = (u1 * i) % _p256P;
  final x3 = (r * r - j - _b2 * v) % _p256P;
  final y3 = (r * (v - x3) - _b2 * s1 * j) % _p256P;
  final z3 = (((z1 + z2) * (z1 + z2) - z1z1 - z2z2) * h) % _p256P;
  return (x3, y3, z3);
}

/// Sunucudan gelen imzayı (ECDSA P-256 / SHA-256, ham r||s — Cloudflare Workers'ın
/// crypto.subtle.sign çıktısıyla aynı biçim) doğrular. [mac] cihazın KENDİ kimliği olmalı:
/// yanıttaki "mac" alanı buna eşit değilse (başka bir cihaza ait yanıtın yeniden kullanılması
/// ihtimaline karşı) doğrulamaya hiç girmeden reddedilir.
Future<bool> _verifyLicSig({
  required String mac,
  required String respMac,
  required bool active,
  required String plan,
  required String expires,
  required String sigB64,
  required String nonce,
  required String respNonce,
  required String trialEnd,
  required String iat, // sunucunun imzaladığı saat (sn): çevrimdışı süre buna göre sayılır
}) async {
  try {
    if (respMac.trim().toUpperCase() != mac.trim().toUpperCase()) return false;
    // Yanıt BU isteğin rastgele sayısını taşımalı: eski bir yanıt tekrar oynatılamaz.
    if (nonce.isEmpty || respNonce != nonce) return false;
    if (trialEnd.isEmpty || iat.isEmpty) return false;
    return _ecdsaVerify('$mac|$active|$plan|$expires|$nonce|$trialEnd|$iat', sigB64);
  } catch (_) {
    return false; // Bozuk/eksik imza = güvenilmez yanıt.
  }
}

/// ECDSA P-256 / SHA-256 (ham r||s) imza doğrulaması; lisans ve güncelleme yanıtları ortak kullanır.
/// Hesap ARKA PLAN izolatında yapılır: arayüz (UI) ve oynatma takılmaz.
Future<bool> _ecdsaVerify(String msg, String sigB64) async {
  try {
    return await Isolate.run<bool>(() => _ecdsaVerifySync(msg, sigB64));
  } catch (_) {
    // İzolat açılamazsa (hızlı algoritma sayesinde yine de kısa sürer) doğrudan hesapla.
    return _ecdsaVerifySync(msg, sigB64);
  }
}

bool _ecdsaVerifySync(String msg, String sigB64) {
  try {
    if (sigB64.isEmpty) return false;
    final sigBytes = base64Decode(sigB64);
    if (sigBytes.length != 64) return false; // P-256 ham imza = 32 + 32 bayt.
    final r = _bytesToBigInt(sigBytes.sublist(0, 32));
    final s = _bytesToBigInt(sigBytes.sublist(32, 64));
    if (r < BigInt.one || r >= _p256N || s < BigInt.one || s >= _p256N) {
      return false;
    }
    final z = _bytesToBigInt(sha256.convert(utf8.encode(msg)).bytes);
    final w = _modInv(s, _p256N);
    final u1 = (z * w) % _p256N;
    final u2 = (r * w) % _p256N;
    final g = (_p256Gx, _p256Gy, BigInt.one);
    final q = (_bytesToBigInt(_kLicPubX), _bytesToBigInt(_kLicPubY), BigInt.one);
    final gq = _jAdd(g, q);
    // Shamir hilesi: u1*G + u2*Q tek döngüde.
    var acc = _jInf;
    final bits = u1.bitLength > u2.bitLength ? u1.bitLength : u2.bitLength;
    for (var i = bits - 1; i >= 0; i--) {
      acc = _jDbl(acc);
      final b1 = (u1 >> i) & BigInt.one == BigInt.one;
      final b2 = (u2 >> i) & BigInt.one == BigInt.one;
      if (b1 && b2) {
        acc = _jAdd(acc, gq);
      } else if (b1) {
        acc = _jAdd(acc, g);
      } else if (b2) {
        acc = _jAdd(acc, q);
      }
    }
    final (ax, _, az) = acc;
    if (az == BigInt.zero) return false;
    final zi = _modInv(az, _p256P);
    final x = (ax * zi % _p256P) * zi % _p256P;
    return (x % _p256N) == (r % _p256N);
  } catch (_) {
    return false; // Bozuk/eksik imza = güvenilmez yanıt.
  }
}

class PlanInfo {
  final String id, title, price, per, note, badge;
  const PlanInfo(this.id, this.title, this.price, this.per, this.note,
      [this.badge = '']);
}

const List<PlanInfo> kPlans = [
  PlanInfo('monthly', 'Aylık', '₺79', '/ ay', '1 ay kullanım'),
  PlanInfo('yearly', 'Yıllık', '₺499', '/ yıl', '5 ay bedava', 'EN POPÜLER'),
  PlanInfo('lifetime', 'Sınırsız', '₺1.299', 'tek sefer', 'Tek seferlik ödeme',
      'EN AVANTAJLI'),
];

class PerkInfo {
  final IconData icon;
  final String text;
  const PerkInfo(this.icon, this.text);
}

const List<PerkInfo> kPerks = [
  PerkInfo(Icons.playlist_play, 'Sınırsız oynatma listesi'),
  PerkInfo(Icons.auto_awesome, 'Yapay zeka ile arama ve öneri'),
  PerkInfo(Icons.star_rate_rounded, 'IMDb puanları'),
  PerkInfo(Icons.group, 'Çoklu profil'),
  PerkInfo(Icons.event_note, 'TV rehberi (EPG)'),
  PerkInfo(Icons.system_update, 'Tüm güncellemeler dahil'),
  PerkInfo(Icons.support_agent, 'Öncelikli destek'),
  PerkInfo(Icons.hd, 'Reklamsız, kesintisiz kullanım'),
];

final lic = LicenseState();
final navKey = GlobalKey<NavigatorState>();

class LicenseState extends ChangeNotifier {
  bool loaded = false;
  bool checking = false;
  String message = '';
  bool messageOk = false; // mesaj başarı mı (yeşil, büyük gösterilir)
  String mac = ''; // Premium cihaz kimliği (silip yükleyince değişmez)
  String plan = ''; // '', monthly, yearly, lifetime
  DateTime? until; // sınırsız plan için null
  DateTime? _trialStart;
  DateTime? _verifiedAt; // sunucuyla son başarılı (imzası doğrulanmış) kontrol
  DateTime? _trialEnd; // sunucunun İMZALADIĞI deneme bitişi (yoksa deneme yok)
  DateTime _lastSeen = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _lastCheck;
  bool _wasAllowed = true;
  int _lastDays = -1;
  Timer? _timer;
  bool _busy = false;

  // Saat geri alınarak denemenin uzatılmasını engeller.
  DateTime get now {
    final n = DateTime.now();
    var m = n.isAfter(_lastSeen) ? n : _lastSeen;
    // _verifiedAt = sunucunun İMZALADIĞI son doğrulama saati (iat): sahte olamaz,
    // bu yüzden cihaz saati ne kadar geri alınırsa alınsın bunun gerisine inilemez.
    final v = _verifiedAt;
    if (v != null && v.isAfter(m)) m = v;
    return m;
  }

  DateTime get trialEnd => _trialEnd ?? now;
  bool tampered = false; // APK başka bir anahtarla imzalanmış

  // Açılışta yalnızca HIZLI imza kontrolü beklenir. Ağır kontroller (ortam taraması,
  // libapp.so özeti) açılışı ve ilk yayını yavaşlatmasın diye gecikmeli, arka planda çalışır.
  Future<void> _checkSignature() async {
    const want = String.fromEnvironment('CERT_SHA');
    if (want.isEmpty) return; // yerel derleme: kontrol yok
    const ch = MethodChannel('akincilar/sig');
    // İmza: okunamazsa da kilitlenir (2 deneme; geçici aksaklık kullanıcıyı kilitlemesin).
    List<String>? got;
    for (var i = 0; i < 2 && got == null; i++) {
      try {
        got = await ch.invokeListMethod<String>('certs');
      } catch (_) {
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }
    // CERT_SHA virgülle ayrılmış birden çok parmak izi olabilir (Play anahtar değişimi).
    final allowed = want.split(',').toSet();
    if (got == null || got.isEmpty || !got.every(allowed.contains)) {
      tampered = true;
    }
  }

  Future<void> _checkEnvLater() async {
    const want = String.fromEnvironment('CERT_SHA');
    if (want.isEmpty || tampered) return;
    const ch = MethodChannel('akincilar/sig');
    var bad = false;
    // Ortam: hata ayıklayıcı, Frida, Xposed/LSPosed, debuggable APK.
    // (Yalnızca root TEK BAŞINA engellenmez: root'lu TV kutuları yaygındır.)
    try {
      final env = await ch.invokeListMethod<String>('env');
      if (env == null || env.isNotEmpty) bad = true;
    } catch (_) {
      bad = true;
    }
    // libapp.so (Dart kodu) bütünlüğü. 'na' = bu derlemede parmak izi yok / okunamadı → engellenmez.
    if (!bad) {
      try {
        final r = await ch.invokeMethod<String>('integrity');
        if (r == 'bad') bad = true;
      } catch (_) {
        bad = true;
      }
    }
    if (bad) {
      tampered = true;
      message = 'Bu kopya değiştirilmiş. Lütfen orijinal uygulamayı yükleyin.';
      notifyListeners();
    }
  }

  bool get trialActive => !tampered && _trialEnd != null && now.isBefore(_trialEnd!);
  int get trialDaysLeft {
    final d = trialEnd.difference(now);
    if (d.isNegative) return 0;
    return (d.inHours / 24).ceil();
  }

  bool get _verifiedFresh {
    final v = _verifiedAt;
    return v != null && now.difference(v) < const Duration(days: kOfflineDays);
  }

  bool get premium {
    if (tampered || plan.isEmpty || !_verifiedFresh) return false;
    if (plan == 'lifetime') return true;
    final u = until;
    return u != null && now.isBefore(u);
  }

  bool get allowed => premium || trialActive;

  /// İkinci, bağımsız kapı: oynatma başlarken ayrıca sorulur. `allowed` ile aynı
  /// sonucu verir (yeni bir kilitlenme yaratmaz), ama farklı kodla yazıldığı için
  /// tek bir getter'ı yamalamak yetmez.
  bool get gateOk {
    if (tampered || !loaded) return false;
    final te = _trialEnd;
    if (te != null && now.isBefore(te)) return true;
    if (plan.isEmpty || !_verifiedFresh) return false;
    if (plan == 'lifetime') return true;
    final u = until;
    return u != null && now.isBefore(u);
  }

  String get planTitle {
    if (plan == 'trial') return 'Deneme';
    for (final p in kPlans) {
      if (p.id == plan) return p.title;
    }
    return 'Premium';
  }

  /// Ana ekran sağ üstteki rozet: lifetime = SINIRSIZ, aylık/yıllık = paket adı,
  /// yöneticiden verilen deneme = DENEME N GÜN.
  String get badgeText {
    switch (plan) {
      case 'lifetime':
        return 'SINIRSIZ';
      case 'monthly':
        return 'AYLIK';
      case 'yearly':
        return 'YILLIK';
      case 'trial':
        final u = until;
        final d = u == null ? 1 : (u.difference(now).inHours / 24).ceil();
        return 'DENEME ${d < 1 ? 1 : d} GÜN';
      default:
        return 'PREMIUM';
    }
  }

  String get untilLabel {
    final u = until;
    if (plan == 'lifetime' || u == null) return 'Süresiz';
    String t(int v) => v.toString().padLeft(2, '0');
    final l = u.toLocal();
    if (plan == 'trial') {
      return '${t(l.day)}.${t(l.month)}.${l.year} ${t(l.hour)}:${t(l.minute)}';
    }
    return '${t(u.day)}.${t(u.month)}.${u.year}';
  }

  Future<String> _stableMac(SharedPreferences p) async {
    String? id;
    try {
      id = await const AndroidId().getId();
    } catch (_) {}
    if (id != null && id.isNotEmpty) {
      final h = sha256.convert(utf8.encode('giyotin-lic:$id')).bytes;
      String x(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
      final m = [0x02, ...h.take(5)].map(x).join(':');
      await p.setString('lic_mac', m);
      return m;
    }
    var m = p.getString('lic_mac');
    if (m == null || m.isEmpty) {
      m = genMac();
      await p.setString('lic_mac', m);
    }
    return m;
  }

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    mac = await _stableMac(p);
    _lastSeen = DateTime.fromMillisecondsSinceEpoch(p.getInt('lic_last_seen') ?? 0);
    final n = DateTime.now();
    final ts = p.getInt('lic_trial_start');
    if (ts == null) {
      _trialStart = n;
      await p.setInt('lic_trial_start', n.millisecondsSinceEpoch);
    } else {
      _trialStart = DateTime.fromMillisecondsSinceEpoch(ts);
    }
    // Eski sürümlerin düz metin kaydı artık güvenilmez: silinir. Eski Premium kullanıcısı
    // bir kereliğine sunucudan yeniden doğrulanır.
    await p.remove('lic_plan');
    await p.remove('lic_until');
    final hasBlob = await _loadBlob(p);
    await _touch(p);
    if (!hasBlob && kLicenseApi.isNotEmpty) {
      // İlk kurulum: sunucu bu cihazı daha önce gördüyse deneme süresi oradan gelir.
      await refresh();
      if (_trialEnd == null) {
        message =
            'Deneme ve Premium doğrulaması için internet bağlantısı gerekli. Bağlanınca otomatik devam eder.';
      }
    }
    await _checkSignature();
    if (tampered) {
      message = 'Bu kopya değiştirilmiş. Lütfen orijinal uygulamayı yükleyin.';
    }
    loaded = true;
    _wasAllowed = allowed;
    _lastDays = trialDaysLeft;
    notifyListeners();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
    if (_lastCheck == null) refresh();
    // Ağır güvenlik kontrolleri: açılış ve ilk yayın bittikten sonra, arka planda.
    Future.delayed(const Duration(seconds: 60), _checkEnvLater);
  }

  Future<void> _touch([SharedPreferences? sp]) async {
    final n = DateTime.now();
    if (n.isAfter(_lastSeen)) {
      _lastSeen = n;
      final p = sp ?? await SharedPreferences.getInstance();
      await p.setInt('lic_last_seen', n.millisecondsSinceEpoch);
    }
  }

  // Sunucunun imzalı yanıtı (deneme bitişi + Premium durumu) cihazda olduğu gibi saklanır;
  // her açılışta imzası yeniden doğrulanır. Elle değiştirilmiş kayıt reddedilir.
  // Dönüş: geçerli imzalı kayıt var mı.
  Future<bool> _loadBlob(SharedPreferences p) async {
    plan = '';
    until = null;
    _verifiedAt = null;
    _trialEnd = null;
    final raw = p.getString('lic_blob');
    if (raw == null) return false;
    try {
      final b = jsonDecode(raw);
      if (b is! Map || b['v'] != 3) return false; // eski kayıt: sunucudan yeniden doğrulanır
      final n = '${b['n'] ?? ''}';
      final te = '${b['te'] ?? ''}';
      final iat = '${b['iat'] ?? ''}';
      final ok = await _verifyLicSig(
        mac: mac,
        respMac: '${b['mac'] ?? ''}',
        active: b['active'] == true,
        plan: '${b['plan'] ?? ''}',
        expires: '${b['expires'] ?? ''}',
        sigB64: '${b['sig'] ?? ''}',
        nonce: n,
        respNonce: n,
        trialEnd: te,
        iat: iat,
      );
      final teSec = int.tryParse(te);
      final iatSec = int.tryParse(iat);
      if (!ok || teSec == null || iatSec == null) return false;
      _trialEnd = DateTime.fromMillisecondsSinceEpoch(teSec * 1000);
      _verifiedAt = DateTime.fromMillisecondsSinceEpoch(iatSec * 1000); // imzalı: elle değiştirilemez
      if (b['active'] != true) return true; // imzalı ama Premium yok: yalnızca deneme
      final pl = '${b['plan'] ?? ''}'.toLowerCase();
      final exs = '${b['expires'] ?? ''}'.trim();
      var ex = DateTime.tryParse(exs);
      if (ex != null && exs.length == 10) {
        ex = ex.add(const Duration(hours: 23, minutes: 59));
      }
      if (pl != 'lifetime' && ex == null) return true;
      plan = pl.isEmpty ? 'monthly' : pl;
      until = pl == 'lifetime' ? null : ex;
      return true;
    } catch (_) {
      plan = '';
      until = null;
      _trialEnd = null;
      return false;
    }
  }

  // Süre bittiyse oynatıcı gibi açık sayfaları kapatıp kapıya döner.
  void _sync() {
    final a = allowed;
    final d = trialDaysLeft;
    if (a != _wasAllowed) {
      _wasAllowed = a;
      if (!a) navKey.currentState?.popUntil((r) => r.isFirst);
      notifyListeners();
    } else if (d != _lastDays) {
      _lastDays = d;
      notifyListeners();
    }
  }

  void _tick() {
    _touch();
    _sync();
    final lc = _lastCheck;
    if (lc == null || DateTime.now().difference(lc).inHours >= 6) refresh();
  }

  static DateTime? _parseTs(dynamic v) {
    if (v == null) return null;
    final n = num.tryParse('$v');
    if (n != null && n > 0) {
      final ms = n < 100000000000 ? n * 1000 : n;
      return DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    }
    return DateTime.tryParse('$v');
  }

  Future<void> refresh({bool manual = false, bool silent = false}) async {
    if (checking || _busy) return;
    if (kLicenseApi.isEmpty) {
      if (manual) {
        message = 'Aktivasyon sunucusu henüz ayarlanmadı.';
        notifyListeners();
      }
      return;
    }
    _busy = true;
    checking = !silent; // sessiz kontrolde düğmede dönen çark görünmez
    final wasPremium = premium;
    if (manual) {
      message = '';
      messageOk = false;
    }
    if (!silent) notifyListeners();
    try {
      final base = Uri.parse(kLicenseApi);
      final rnd = math.Random.secure();
      final nonce = base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)))
          .replaceAll('=', '');
      final uri = base.replace(
          queryParameters: {...base.queryParameters, 'mac': mac, 'n': nonce, 'v': '3'});
      final headers = {'User-Agent': 'Mozilla/5.0'};
      // Günde bir kez bütünlük token'ı eklenir (günlük kota sınırlı). Alınamazsa
      // lisans kontrolü token'sız devam eder.
      var sentIntegrity = false;
      if (kPlayBuild && kCloudProject > 0) {
        final sp = await SharedPreferences.getInstance();
        final last = sp.getInt('integrity_sent') ?? 0;
        if (DateTime.now().millisecondsSinceEpoch - last > 86400000) {
          try {
            final token = await Media3Player.integrityToken(
                    kCloudProject, '${sha256.convert(utf8.encode('$mac|$nonce'))}')
                .timeout(const Duration(seconds: 8));
            if (token != null) {
              headers['X-Integrity'] = token;
              sentIntegrity = true;
            }
          } catch (_) {}
        }
      }
      final r = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
      if (sentIntegrity) {
        (await SharedPreferences.getInstance())
            .setInt('integrity_sent', DateTime.now().millisecondsSinceEpoch);
      }
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      if (j is! Map) throw Exception('Geçersiz yanıt');
      // İmza doğrulamadan geçmeyen yanıt tamamen reddedilir (fail-closed): sahte sunucu ne
      // Premium ne deneme verebilir. Gerçek özel anahtar yalnızca Worker'da.
      final rawActive = j['active'] == true;
      final rawPlanStr = '${j['plan'] ?? ''}';
      final rawExpiresRaw = j['expires'];
      final rawExpiresStr = rawExpiresRaw == null ? '' : '$rawExpiresRaw';
      final respMac = '${j['mac'] ?? ''}';
      final sigB64 = '${j['sig'] ?? ''}';
      final respTe = '${j['trial_end'] ?? ''}';
      final respIat = '${j['iat'] ?? ''}';
      final sigOk = await _verifyLicSig(
        mac: mac,
        respMac: respMac,
        active: rawActive,
        plan: rawPlanStr,
        expires: rawExpiresStr,
        sigB64: sigB64,
        nonce: nonce,
        respNonce: '${j['n'] ?? ''}',
        trialEnd: respTe,
        iat: respIat,
      );
      if (kDebugMode && !sigOk) {
        debugPrint('LİSANS İMZASI GEÇERSİZ — sunucu adresi/anahtar uyuşmuyor olabilir.');
      }
      final teSec = int.tryParse(respTe);
      final iatSec = int.tryParse(respIat);
      if (!sigOk || teSec == null || iatSec == null) throw Exception('Geçersiz imza');
      final pl = rawPlanStr.toLowerCase();
      final exs = rawExpiresStr.trim();
      var ex = DateTime.tryParse(exs);
      if (ex != null && exs.length == 10) {
        ex = ex.add(const Duration(hours: 23, minutes: 59)); // gün sonu dahil
      }
      final prefs = await SharedPreferences.getInstance();
      _trialEnd = DateTime.fromMillisecondsSinceEpoch(teSec * 1000);
      _verifiedAt = DateTime.fromMillisecondsSinceEpoch(iatSec * 1000); // sunucu saati (imzalı)
      await prefs.setString(
          'lic_blob',
          jsonEncode({
            'v': 3,
            'iat': respIat,
            'mac': respMac,
            'active': rawActive,
            'plan': rawPlanStr,
            'expires': rawExpiresStr,
            'n': nonce,
            'te': respTe,
            'sig': sigB64,
          }));
      await prefs.remove('lic_verified_at'); // artık güvenilmeyen düz kayıt
      if (rawActive && (pl == 'lifetime' || ex != null)) {
        plan = pl.isEmpty ? 'monthly' : pl;
        until = pl == 'lifetime' ? null : ex;
        if (manual || (silent && !wasPremium)) {
          message = 'Premium aktif! Keyifli seyirler.';
          messageOk = true;
        }
      } else {
        plan = '';
        until = null;
        message = manual
            ? 'Bu cihaz için aktif Premium bulunamadı. Ödemeden sonra aktivasyon birkaç dakika sürebilir.'
            : '';
      }
    } catch (_) {
      if (manual) {
        message = 'Sunucuya ulaşılamadı. İnternet bağlantını kontrol edip tekrar dene.';
      }
    } finally {
      checking = false;
      _busy = false;
      _lastCheck = DateTime.now();
      _sync();
      notifyListeners();
    }
  }
}

// ------------------------------------------------------------ PREMIUM EKRANI

class PremiumScreen extends StatefulWidget {
  /// true: deneme bitti, kapatılamaz (uygulamanın geri kalanına geçilmez).
  final bool locked;
  const PremiumScreen({super.key, this.locked = false});
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  String _sel = 'yearly';
  Timer? _auto;
  final ScrollController _leftSc = ScrollController();
  // Paket kartları için açık odak düğümleri: sol/sağ tuşları geometriye bırakılmadan
  // doğrudan komşu karta geçer (kumandayla paket seçilemiyordu).
  final Map<String, FocusNode> _planFn = {
    for (final p in kPlans) p.id: FocusNode(debugLabel: 'plan_${p.id}'),
  };

  // Paket satırında sol/sağ: komşu karta geç. Kenarlarda varsayılan gezinme çalışsın.
  KeyEventResult _planKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final dir = k == LogicalKeyboardKey.arrowLeft
        ? -1
        : (k == LogicalKeyboardKey.arrowRight ? 1 : 0);
    if (dir == 0) return KeyEventResult.ignored;
    final i = kPlans.indexWhere((p) => _planFn[p.id]!.hasFocus);
    if (i < 0) return KeyEventResult.ignored;
    final j = i + dir;
    if (j < 0 || j >= kPlans.length) return KeyEventResult.ignored;
    _planFn[kPlans[j].id]!.requestFocus();
    return KeyEventResult.handled;
  }

  // Sol sütundan sağa basınca seçili paket kartına geç.
  KeyEventResult _leftKey(FocusNode node, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final fn = _planFn[_sel];
    if (fn == null || !fn.canRequestFocus) return KeyEventResult.ignored;
    fn.requestFocus();
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    // Ekran açıkken her 10 saniyede bir aktivasyonu sessizce kontrol et:
    // Premium tanımlanınca kullanıcı butona basmadan görür.
    _auto = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!lic.premium) lic.refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    _resultTimer?.cancel();
    _leftSc.dispose();
    for (final n in _planFn.values) {
      n.dispose();
    }
    super.dispose();
  }

  // Aktivasyon sonucu, butonun yerinde birkaç saniye gösterilir.
  bool _showResult = false;
  Timer? _resultTimer;

  Future<void> _checkActivation() async {
    _resultTimer?.cancel();
    if (_showResult) setState(() => _showResult = false);
    await lic.refresh(manual: true);
    if (!mounted || lic.message.isEmpty) return;
    setState(() => _showResult = true);
    _resultTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _showResult = false);
    });
  }

  int _msgIdx = 0;
  PlanInfo get _plan => kPlans.firstWhere((p) => p.id == _sel);

  // E-posta yardım isteği: hazır mesaj (satışla ilgili ifade içermez).
  String _helpMessage() {
    final tail = '\n\n📺 Cihaz kimliğim: ${lic.mac}';
    final msgs = <String>[
      'Merhaba! 👋 Akıncılar IPTV Player ile ilgili yardıma ihtiyacım var. Yardımcı olur musunuz?$tail',
      'Selamlar, uygulamayı kullanırken bir konuda desteğe ihtiyacım oldu. Bakabilir misiniz?$tail',
      'İyi günler, Akıncılar IPTV Player hakkında bir sorum var. Yardımcı olabilir misiniz?$tail',
    ];
    return msgs[_msgIdx % msgs.length];
  }

  String _mailLink() =>
      'mailto:$kSupportEmail?subject=${Uri.encodeComponent('Akıncılar IPTV Player - Destek')}'
      '&body=${Uri.encodeComponent(_helpMessage())}';

  Future<void> _sendMail() async {
    try {
      await AndroidIntent(action: 'action_sendto', data: _mailLink()).launch();
    } catch (_) {
      // E-posta uygulaması yoksa (ör. TV) adres panoya alınır.
      await Clipboard.setData(const ClipboardData(text: kSupportEmail));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('E-posta uygulaması bulunamadı. Adres kopyalandı.')));
    }
  }

  // Yardım: QR kod ve kopyalanabilir mesaj (TV'de e-posta uygulaması olmayabilir).
  Future<void> _help() async {
    _msgIdx = math.Random().nextInt(100); // her açılışta farklı mesaj
    final msg = _helpMessage();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF14141A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Yardım ve destek',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text(
                      'Aşağıdaki mesajı e-posta ile bize gönder, sana yardımcı olalım.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.white70)),
                  const SizedBox(height: 8),
                  const SelectableText(kSupportEmail,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14)),
                        child: QrImageView(
                            data: _mailLink(),
                            size: 150,
                            backgroundColor: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SelectableText(msg,
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text('Telefonunla QR kodu okutarak e-postayı telefonundan da gönderebilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: Colors.white54)),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      FocusCard(
                        autofocus: true,
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        onTap: _sendMail,
                        child: const Text('E-posta gönder',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      FocusCard(
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: msg));
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Mesaj kopyalandı')));
                        },
                        child: const Text('Mesajı kopyala',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      FocusCard(
                        radius: 14,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        onTap: () => Navigator.pop(ctx),
                        child: const Text('Kapat',
                            style: TextStyle(fontWeight: FontWeight.w700)),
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

  // Satış yalnızca Google Play üzerinden.
  Future<void> _buy() async {
    final err = kPlayBuild
        ? await PlayBilling.buy(_sel)
        : 'Satın alma yalnızca Google Play sürümünde yapılır.';
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  static const Color _gold = Color(0xFFFFC928);
  static const Color _green = Color(0xFF22E04B);
  static const Color _card = Color(0xFF12151C);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.locked,
      child: Bg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: ListenableBuilder(
              listenable: lic,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                // Sayfa sabit ölçüde çizilip ekrana göre ölçeklenir: telefonda da
                // TV'de de kaydırmadan sığar.
                child: LayoutBuilder(builder: (context, box) {
                  final left = SizedBox(
                      width: 390,
                      child: Focus(
                          canRequestFocus: false,
                          skipTraversal: true,
                          onKeyEvent: _leftKey,
                          child: _leftCol(context)));
                  final right =
                      SizedBox(width: 390, child: _rightCol(context));
                  if (box.maxWidth < box.maxHeight) {
                    // Dikey ekran: iki sütun alt alta.
                    return SingleChildScrollView(
                      controller: _leftSc,
                      child: Column(children: [
                        FittedBox(fit: BoxFit.scaleDown, child: right),
                        const SizedBox(height: 14),
                        FittedBox(fit: BoxFit.scaleDown, child: left),
                      ]),
                    );
                  }
                  return SizedBox.expand(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [left, const SizedBox(width: 24), right],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Odaklanınca beyaz çerçeve alan kart (kumanda ve dokunma).
  Widget _box({
    required Widget child,
    required Color border,
    VoidCallback? onTap,
    VoidCallback? onFocus,
    FocusNode? focusNode,
    bool autofocus = false,
    bool glow = false,
    double radius = 18,
    double? height,
    List<Color> colors = const [_card, _card],
  }) =>
      _PBox(
        border: border,
        onTap: onTap,
        onFocus: onFocus,
        focusNode: focusNode,
        autofocus: autofocus,
        glow: glow,
        radius: radius,
        height: height,
        colors: colors,
        child: child,
      );

  Widget _divider() => Container(
      width: 1,
      height: 40,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      color: Colors.white24);

  // ---- Sol sütun: başlık, durum, cihaz kimliği, aktivasyon
  Widget _leftCol(BuildContext context) {
    final Color c;
    final String t1;
    final String t2;
    if (lic.premium) {
      c = _green;
      t1 = 'Premium aktif · ${lic.planTitle}';
      t2 = 'Bitiş: ${lic.untilLabel}';
    } else if (lic.trialActive) {
      c = _gold;
      t1 = 'Deneme süresi: ${lic.trialDaysLeft} gün kaldı';
      t2 = 'Süre bitince devam etmek için Premium gerekir.';
    } else {
      c = const Color(0xFFE5484D);
      t1 = '$kTrialDays günlük deneme süren sona erdi';
      t2 = 'Uygulamayı kullanmaya devam etmek için Premium satın al.';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _card,
                  border: Border.all(color: _gold, width: 2),
                ),
                child: const Center(
                    child: Icon(Icons.workspace_premium,
                        color: _gold, size: 30)),
              ),
              const SizedBox(width: 10),
              const Text('Premium',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              if (lic.premium) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B4A1C),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _green, width: 1.4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle,
                            size: 18, color: Colors.white),
                        const SizedBox(width: 6),
                        const Text('AKTİF',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        const Text(' · ',
                            style:
                                TextStyle(fontSize: 14, color: Colors.white)),
                        Flexible(
                          child: Text(lic.planTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _box(
          border: c,
          glow: true,
          height: 100,
          colors: [Color.lerp(_card, c, 0.22)!, Color.lerp(_card, c, 0.06)!],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                PremiumGem(size: 44, color: c),
                _divider(),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t1,
                          maxLines: 2,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(t2,
                          maxLines: 2,
                          style: const TextStyle(
                              fontSize: 14, color: Colors.white)),
                    ],
                  ),
                ),
                if (lic.premium)
                  const Icon(Icons.check_circle_outline,
                      color: _green, size: 32),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _box(
          border: const Color(0x33FFFFFF),
          height: 74,
          onTap: () {
            Clipboard.setData(ClipboardData(text: lic.mac));
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cihaz kimliği kopyalandı')));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                const Icon(Icons.desktop_windows_outlined, size: 30),
                _divider(),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Cihaz kimliğin',
                          style:
                              TextStyle(fontSize: 12, color: Colors.white60)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(lic.mac.isEmpty ? '…' : lic.mac,
                            style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                fontFamily: 'monospace')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.copy_rounded, size: 24),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _box(
          border: _showResult && lic.messageOk ? _green : _gold,
          glow: true,
          radius: 30,
          height: 60,
          onTap: _checkActivation,
          child: _showResult && !lic.checking
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                          lic.messageOk
                              ? Icons.check_circle
                              : Icons.info_outline,
                          color: lic.messageOk ? _green : _gold,
                          size: 26),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(lic.message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: lic.messageOk ? 16 : 12,
                                fontWeight: FontWeight.w700,
                                color: lic.messageOk ? _green : Colors.white)),
                      ),
                    ],
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (lic.checking)
                      const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: _gold))
                    else
                      const Icon(Icons.sync, color: _gold, size: 28),
                    _divider(),
                    const Text('Aktivasyonu kontrol et',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                  ],
                ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: _help,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.support_agent, size: 17, color: Colors.white60),
                const SizedBox(width: 8),
                Text('Yardım: $kContactText',
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white60)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---- Sağ sütun: kapat, paketler, satın al
  Widget _rightCol(BuildContext context) {
    final p = _plan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: Align(
            alignment: Alignment.centerRight,
            child: widget.locked
                ? null
                : SizedBox(
                    width: 52,
                    child: _box(
                      border: _gold,
                      radius: 26,
                      height: 52,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const Center(child: Icon(Icons.close, size: 26)),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _planKey,
          child: Row(
            children: [
              for (int i = 0; i < kPlans.length; i++) ...[
                if (i > 0) const SizedBox(width: 9),
                Expanded(child: _plan3(kPlans[i])),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _box(
          border: const Color(0xFFFFE08A),
          colors: const [Color(0xFFFFD86B), Color(0xFFC8921A)],
          glow: true,
          radius: 30,
          height: 56,
          onTap: _buy,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.shopping_cart_checkout,
                  color: Color(0xFF2A220B)),
              const SizedBox(width: 10),
              Flexible(
                child: Text('Satın al · ${p.title} · ${p.price}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Color(0xFF2A220B),
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        if (kPlayBuild) ...[
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: PlayBilling.restore,
              child: const Text('Satın alımı geri yükle',
                  style: TextStyle(fontSize: 12, color: Colors.white70)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _plan3(PlanInfo p) {
    final on = p.id == _sel;
    final icon = p.id == 'monthly'
        ? Icons.star_rounded
        : (p.id == 'yearly' ? Icons.calendar_month : Icons.diamond_outlined);
    final noteIcon = p.id == 'monthly'
        ? Icons.person
        : (p.id == 'yearly' ? Icons.card_giftcard : Icons.all_inclusive);
    return SizedBox(
      height: 232,
      child: Stack(
        children: [
          Positioned.fill(
            top: 11,
            child: _box(
              border: on ? _gold : const Color(0x33FFFFFF),
              glow: on,
              radius: 16,
              colors: on ? const [Color(0xFF2A2208), _card] : const [_card, _card],
              focusNode: _planFn[p.id],
              autofocus: p.id == 'yearly',
              onFocus: () {
                if (_sel != p.id) setState(() => _sel = p.id);
              },
              onTap: () => setState(() => _sel = p.id),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: _gold, size: 40),
                    Text(p.title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(p.price,
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w900)),
                    ),
                    Text(p.per, style: const TextStyle(fontSize: 13)),
                    Container(height: 1, color: Colors.white24),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Icon(noteIcon, size: 16, color: _gold),
                          const SizedBox(width: 5),
                          Text(p.note,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: on ? _gold : Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (p.badge.isNotEmpty)
            Positioned(
              top: 0,
              left: 8,
              right: 8,
              child: IgnorePointer(
                child: Container(
                  height: 23,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: _gold, borderRadius: BorderRadius.circular(8)),
                  child: Text(p.badge,
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF12151C))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Premium ekranı kartı: koyu/altın zemin, odakta beyaz çerçeve.
class _PBox extends StatefulWidget {
  final Widget child;
  final Color border;
  final List<Color> colors;
  final VoidCallback? onTap, onFocus;
  final FocusNode? focusNode;
  final bool autofocus, glow;
  final double radius;
  final double? height;
  const _PBox({
    required this.child,
    required this.border,
    required this.colors,
    required this.onTap,
    required this.onFocus,
    required this.focusNode,
    required this.autofocus,
    required this.glow,
    required this.radius,
    required this.height,
  });
  @override
  State<_PBox> createState() => _PBoxState();
}

class _PBoxState extends State<_PBox> {
  bool _f = false;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.radius);
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
            colors: widget.colors,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter),
        border: Border.all(
            color: _f ? Colors.white : widget.border, width: _f ? 3 : 1.6),
      ),
      child: Material(
        color: Colors.transparent,
        child: widget.onTap == null
            ? widget.child
            : InkWell(
                borderRadius: r,
                focusNode: widget.focusNode,
                autofocus: widget.autofocus,
                focusColor: Colors.transparent,
                onFocusChange: (v) {
                  setState(() => _f = v);
                  if (v) widget.onFocus?.call();
                },
                onTap: widget.onTap,
                child: widget.child,
              ),
      ),
    );
  }
}

// ---- Google Play satın alma ---------------------------------------------------------------
// Premium'u yalnızca lisans sunucusu açar: satın alma belirteci sunucuya gönderilir, sunucu
// Google'dan doğrular. Doğrulanmadan satın alma tamamlanmaz (Google parayı otomatik iade eder).
class PlayBilling {
  static StreamSubscription<List<iap.PurchaseDetails>>? _sub;
  static iap.InAppPurchase get _store => iap.InAppPurchase.instance;

  static void init() {
    _sub ??= _store.purchaseStream.listen(_onPurchases, onError: (_) {});
  }

  /// Hata varsa kullanıcıya gösterilecek metni döndürür.
  static Future<String?> buy(String id) async {
    const fail = 'Google Play’e ulaşılamadı. Daha sonra tekrar deneyin.';
    try {
      init();
      if (!await _store.isAvailable()) return fail;
      final r = await _store.queryProductDetails({id});
      if (r.productDetails.isEmpty) return fail;
      // Abonelikler de bu çağrıyla alınır (eklentinin kuralı).
      await _store.buyNonConsumable(
          purchaseParam:
              iap.PurchaseParam(productDetails: r.productDetails.first));
      return null;
    } catch (_) {
      return fail;
    }
  }

  static Future<void> restore() async {
    try {
      init();
      await _store.restorePurchases();
    } catch (_) {}
  }

  static Future<void> _onPurchases(List<iap.PurchaseDetails> list) async {
    for (final p in list) {
      if (p.status != iap.PurchaseStatus.purchased &&
          p.status != iap.PurchaseStatus.restored) {
        continue;
      }
      try {
        final res = await http
            .post(Uri.parse('$kLicenseApi/play'),
                headers: {'content-type': 'application/json'},
                body: jsonEncode({
                  'mac': lic.mac,
                  'productId': p.productID,
                  'token': p.verificationData.serverVerificationData,
                }))
            .timeout(const Duration(seconds: 20));
        if (res.statusCode == 200 && jsonDecode(res.body)['ok'] == true) {
          if (p.pendingCompletePurchase) await _store.completePurchase(p);
          await lic.refresh();
        }
      } catch (_) {
        // Sonraki açılışta / geri yüklemede yeniden denenir.
      }
    }
  }
}
