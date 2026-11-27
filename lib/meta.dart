part of 'main.dart';

// ---- IMDb puanı + yaş sınırı + içerik simgeleri çözücü (API anahtarı gerekmez) ---
// M3U listelerinde bu bilgiler yoktur. Film-dizi adı temizlenir, IMDb'nin öneri
// servisinde aranır (kimlik + yıl + tür eşleşmesi). Puan Cinemeta'dan; yaş sınırı
// ve içerik simgeleri IMDb "Parents Guide" sayfasından gelir:
//   yaş: 1) Türkiye sınıflandırması  2) ABD (PG-13, R...)  3) sayfadaki şiddet
//   düzeylerinden tahmin ('~' ile işaretli, soluk çerçeveli rozet).
// Sonuç telefona kaydedilir; geçici hata (engel / ağ) kaydedilmez, sonra yeniden denenir.

class _Meta {
  final String id; // IMDb kimliği (tt...) — '' = bulunamadı
  final double rating;
  final String age; // Türkiye biçimi; '~13+' = tahmin
  final String desc; // v = şiddet/korku, s = cinsellik, n = olumsuz örnek
  final bool failed; // eksik/geçici: kaydedilmez, sonra yeniden denenir
  const _Meta(this.id, this.rating, this.age,
      [this.desc = '', this.failed = false]);
}

const String _metaUA =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/120.0 Mobile Safari/537.36';

final Map<String, _Meta> _metaCache = {};
final Map<String, Future<_Meta>> _metaPending = {};
bool _metaLoaded = false;
bool _metaDirty = false;
int _metaRunning = 0;
final List<Completer<void>> _metaWaiters = [];
DateTime _imdbCool = DateTime.fromMillisecondsSinceEpoch(0); // engel sonrası bekleme

String _metaKey(Channel c) {
  final sp = _splitTitle(c.name);
  return '${c.kind == Kind.series ? 's' : 'm'}|${_normT(sp[0])}|${sp[1]}';
}

Future<void> _metaLoad() async {
  if (_metaLoaded) return;
  _metaLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('meta_cache_v3') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) {
        final s = '$v'.split('|');
        if (s.length >= 4) {
          _metaCache.putIfAbsent('$k',
              () => _Meta(s[0], double.tryParse(s[1]) ?? 0, s[2], s[3]));
        }
      });
    }
  } catch (_) {}
}

void _metaSave() {
  if (_metaDirty) return;
  _metaDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _metaDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      var e = _metaCache.entries.toList();
      if (e.length > 8000) e = e.sublist(e.length - 8000);
      await p.setString('meta_cache_v3', jsonEncode({
        for (final x in e)
          x.key: '${x.value.id}|${x.value.rating}|${x.value.age}|${x.value.desc}'
      }));
    } catch (_) {}
  });
}

Future<void> _metaSlot() async {
  if (_metaRunning < 2) {
    _metaRunning++;
    return;
  }
  final w = Completer<void>();
  _metaWaiters.add(w);
  await w.future;
}

void _metaRelease() {
  if (_metaWaiters.isNotEmpty) {
    _metaWaiters.removeAt(0).complete();
  } else {
    _metaRunning--;
  }
}

Future<_Meta> _metaOf(Channel c) {
  if (c.kind == Kind.live) return Future.value(const _Meta('', 0, ''));
  final key = _metaKey(c);
  return _metaPending.putIfAbsent(key, () async {
    await _metaLoad();
    final hit = _metaCache[key];
    if (hit != null) return hit;
    await _metaSlot();
    try {
      final m = await _metaFetch(c);
      if (!m.failed) {
        _metaCache[key] = m;
        _metaSave();
      }
      return m;
    } finally {
      _metaRelease();
    }
  }).whenComplete(() {
    _metaPending.remove(key);
  });
}

// Hiç veri yokken / veri gelene kadar gösterilen yedek rozet: ad + kategori
// ipuçlarından tahmin ('~' = tahmin, soluk çerçeve). İpucu yoksa varsayılan '~Genel'.
String guessAge(Channel c) {
  if (c.kind == Kind.live) return '';
  final t = '${c.name} ${c.group}'.toLowerCase();
  bool has(List<String> k) => k.any((e) => t.contains(e));
  if (has(['erotik', 'erotic', '+18', '18+', 'adult', 'xxx'])) return '~18+';
  if (has(['korku', 'horror', 'gerilim', 'thriller', 'crime', 'suç', 'gore'])) {
    return '~16+';
  }
  if (has(['çocuk', 'cocuk', 'kids', 'animasyon', 'animation', 'cartoon',
      'çizgi', 'cizgi', 'family', 'disney'])) {
    return '~Genel';
  }
  if (has(['aksiyon', 'action', 'macera', 'bilim kurgu', 'sci-fi', 'fantastik'])) {
    return '~13+';
  }
  return '~Genel'; // hiçbir ipucu yoksa varsayılan
}

// Önbellekteki IMDb puanı (ağ isteği yapmaz). 0 = bilinmiyor.
double ratingCached(Channel c) {
  if (c.rating > 0) return c.rating;
  if (c.kind == Kind.live) return 0;
  return _metaCache[_metaKey(c)]?.rating ?? 0;
}

// Afiş / detay için puan: listedeki puan varsa o, yoksa IMDb'den.
Future<double> ratingFor(Channel c) async {
  if (c.rating > 0) return c.rating;
  if (c.kind == Kind.live) return 0;
  return (await _metaOf(c)).rating;
}

// İçerik simgesi kodları (önbellek / IMDb).
String descCached(Channel c) {
  if (c.kind == Kind.live) return '';
  return _metaCache[_metaKey(c)]?.desc ?? '';
}

Future<String> descFor(Channel c) async {
  if (c.kind == Kind.live) return '';
  return (await _metaOf(c)).desc;
}

int _sevLevel(String s) {
  switch (s.toUpperCase()) {
    case 'MILD':
      return 1;
    case 'MODERATE':
      return 2;
    case 'SEVERE':
      return 3;
  }
  return 0;
}

// "Parents Guide" sayfasından ülke sınıflandırması (JSON ya da HTML biçimi).
String _certFrom(String body, String code, String name) {
  var m = RegExp('"id"\\s*:\\s*"$code"[\\s\\S]{0,250}?"rating"\\s*:\\s*"([^"]+)"')
      .firstMatch(body);
  if (m != null) return m.group(1)!.trim();
  m = RegExp('certificates=$code[^>]*>\\s*$name\\s*:\\s*([^<]+)<',
          caseSensitive: false)
      .firstMatch(body);
  return m?.group(1)?.trim() ?? '';
}

// Şiddet düzeylerinden yaş tahmini (yalnızca sınıflandırma hiç bulunamazsa).
String _estimateAge(Map<String, int> sev) {
  int g(String k) => sev[k] ?? 0;
  if (g('NUDITY') >= 3 || g('VIOLENCE') >= 3) return '18+';
  if (g('FRIGHTENING') >= 3 || g('PROFANITY') >= 3) return '16+';
  if (g('NUDITY') >= 2 || g('VIOLENCE') >= 2) return '13+';
  if (g('FRIGHTENING') >= 2 || g('PROFANITY') >= 2 || g('ALCOHOL') >= 2) {
    return '10+';
  }
  return 'Genel';
}

Future<_Meta> _metaFetch(Channel c) async {
  final sp = _splitTitle(c.name);
  final title = sp[0], year = sp[1];
  final want = _normT(title);
  if (title.length < 2 || want.isEmpty) return const _Meta('', 0, '');
  final isSeries = c.kind == Kind.series;
  final yr = int.tryParse(year) ?? 0;

  // 1) IMDb öneri servisi: başlık -> tt kimliği
  var id = '';
  try {
    final first = title.toLowerCase().substring(0, 1);
    final letter = RegExp(r'[a-z0-9]').hasMatch(first) ? first : 'x';
    final q = Uri.encodeComponent(title.toLowerCase());
    final r = await http.get(
        Uri.parse('https://v3.sg.media-imdb.com/suggestion/$letter/$q.json'),
        headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return const _Meta('', 0, '', '', true);
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final d = j is Map ? j['d'] : null;
    var best = -1;
    if (d is List) {
      for (final e in d) {
        if (e is! Map) continue;
        final tid = '${e['id'] ?? ''}';
        if (!tid.startsWith('tt')) continue;
        final qid = '${e['qid'] ?? ''}';
        final okType = isSeries
            ? (qid == 'tvSeries' || qid == 'tvMiniSeries')
            : (qid == 'movie' || qid == 'tvMovie' || qid == 'video');
        if (!okType) continue;
        final label = _normT('${e['l'] ?? ''}');
        final ey = int.tryParse('${e['y'] ?? ''}') ?? 0;
        final exact = label == want;
        final near = yr > 0 &&
            ey > 0 &&
            (ey - yr).abs() <= 1 &&
            want.length >= 4 &&
            (label.contains(want) || want.contains(label)) &&
            label.length >= 4;
        if (!exact && !near) continue;
        var sc = exact ? 4 : 1;
        if (yr > 0 && ey > 0) {
          if (ey == yr) {
            sc += 3;
          } else if ((ey - yr).abs() <= 1) {
            sc += 1;
          } else if (exact) {
            sc -= 3; // yıl tutmuyor: büyük olasılıkla başka yapım
          }
        }
        if (sc > best) {
          best = sc;
          id = tid;
        }
      }
    }
    if (best < 1) id = '';
  } catch (_) {
    return const _Meta('', 0, '', '', true);
  }
  if (id.isEmpty) return const _Meta('', 0, '');

  // 2) Puan: Cinemeta (IMDb puanını anahtarsız verir)
  var rating = 0.0;
  try {
    final r = await http.get(
        Uri.parse(
            'https://v3-cinemeta.strem.io/meta/${isSeries ? 'series' : 'movie'}/$id.json'),
        headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 8));
    if (r.statusCode == 200) {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final m = j is Map ? j['meta'] : null;
      if (m is Map) rating = double.tryParse('${m['imdbRating'] ?? ''}') ?? 0;
    }
  } catch (_) {}

  // 3) Parents Guide: sınıflandırmalar + şiddet düzeyleri (tek istek)
  if (DateTime.now().isBefore(_imdbCool)) {
    return _Meta(id, rating, '', '', true); // IMDb az önce engelledi: bekle
  }
  String body;
  try {
    await Future.delayed(const Duration(milliseconds: 150));
    final r = await http.get(
        Uri.parse('https://www.imdb.com/title/$id/parentalguide/'),
        headers: {
          'User-Agent': _metaUA,
          'Accept-Language': 'en-US,en;q=0.9',
        }).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) {
      _imdbCool = DateTime.now().add(const Duration(seconds: 90));
      return _Meta(id, rating, '', '', true);
    }
    body = utf8.decode(r.bodyBytes, allowMalformed: true);
  } catch (_) {
    return _Meta(id, rating, '', '', true);
  }

  final sev = <String, int>{};
  for (final x in RegExp(
          r'"(?:id|categoryId)"\s*:\s*"(NUDITY|VIOLENCE|PROFANITY|ALCOHOL|FRIGHTENING)"[\s\S]{0,700}?"severity"\s*:\s*(?:\{[\s\S]{0,200}?"(?:id|text|value)"\s*:\s*)?"(None|Mild|Moderate|Severe)"',
          caseSensitive: false)
      .allMatches(body)) {
    sev.putIfAbsent(x.group(1)!.toUpperCase(), () => _sevLevel(x.group(2)!));
  }
  if (sev.isEmpty) {
    for (final x in RegExp(
            r'advisory-(nudity|violence|profanity|alcohol|frightening)[\s\S]{0,2500}?ipl-status-pill[^>]*>\s*(None|Mild|Moderate|Severe)',
            caseSensitive: false)
        .allMatches(body)) {
      sev.putIfAbsent(x.group(1)!.toUpperCase(), () => _sevLevel(x.group(2)!));
    }
  }

  // Yaş: Türkiye > ABD > (title sayfası contentRating) > tahmin
  var age = trAge(_certFrom(body, 'TR', 'Turkey'));
  if (age.isEmpty) age = _ageFromRatingLabel(_certFrom(body, 'US', 'United States'));
  if (age.isEmpty) {
    try {
      final r = await http.get(Uri.parse('https://www.imdb.com/title/$id/'),
          headers: {
            'User-Agent': _metaUA,
            'Accept-Language': 'en-US,en;q=0.9',
          }).timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        final t = utf8.decode(r.bodyBytes, allowMalformed: true);
        final cr = RegExp(r'"contentRating"\s*:\s*"([^"]+)"').firstMatch(t);
        if (cr != null) age = _ageFromRatingLabel(cr.group(1)!);
        if (rating <= 0) {
          final rv = RegExp(
                  r'"aggregateRating"\s*:\s*\{[^}]*?"ratingValue"\s*:\s*"?([0-9.]+)')
              .firstMatch(t);
          if (rv != null) rating = double.tryParse(rv.group(1)!) ?? 0;
        }
      }
    } catch (_) {}
  }
  if (age.isEmpty && sev.isNotEmpty) age = '~${_estimateAge(sev)}';

  // İçerik simgeleri: "Orta" ve üstü
  final sb = StringBuffer();
  if ((sev['VIOLENCE'] ?? 0) >= 2 || (sev['FRIGHTENING'] ?? 0) >= 2) sb.write('v');
  if ((sev['NUDITY'] ?? 0) >= 2) sb.write('s');
  if ((sev['ALCOHOL'] ?? 0) >= 2 || (sev['PROFANITY'] ?? 0) >= 3) sb.write('n');

  // Sayfa hiç okunamadıysa (ne sınıflandırma ne düzey) kaydetme: yeniden denensin.
  if (age.isEmpty && sev.isEmpty) return _Meta(id, rating, '', '', true);
  return _Meta(id, rating, age, sb.toString());
}

// Türkiye işaretlerine benzer yuvarlak simgeler: şiddet/korku, cinsellik, olumsuz örnek.
Widget descBadges(String codes, {double size = 11}) {
  if (codes.isEmpty) return const SizedBox.shrink();
  final d = size * 2.3;
  Widget one(IconData ic) => Container(
        width: d,
        height: d,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          color: const Color(0xE6000000),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.6),
        ),
        child: Icon(ic, size: d * 0.62, color: Colors.white),
      );
  return Row(mainAxisSize: MainAxisSize.min, children: [
    if (codes.contains('v')) one(Icons.flare), // şiddet veya korku
    if (codes.contains('s')) one(Icons.transgender), // cinsellik veya çıplaklık
    if (codes.contains('n')) one(Icons.remove), // olumsuz örnek
  ]);
}
