part of 'main.dart';

// ---- IMDb puanı + yaş sınırı çözücü (API anahtarı gerekmez) ---------------------
// M3U listelerinde puan / yaş bilgisi yoktur. Film-dizi adı temizlenir, IMDb'nin
// öneri servisinde aranır (kimlik + yıl + tür eşleşmesi), puan Cinemeta'dan,
// yaş sınırı (PG-13, R, TV-MA ...) IMDb sayfasındaki "contentRating"den okunur.
// Sonuç telefona kaydedilir; aynı yapım bir daha sorulmaz. Eşleşme emin değilse
// hiçbir şey gösterilmez.

class _Meta {
  final String id; // IMDb kimliği (tt...) — '' = bulunamadı
  final double rating;
  final String age;
  final bool failed; // geçici ağ hatası: kaydedilmez, sonra yeniden denenir
  const _Meta(this.id, this.rating, this.age, [this.failed = false]);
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

String _metaKey(Channel c) {
  final sp = _splitTitle(c.name);
  return '${c.kind == Kind.series ? 's' : 'm'}|${_normT(sp[0])}|${sp[1]}';
}

Future<void> _metaLoad() async {
  if (_metaLoaded) return;
  _metaLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('meta_cache_v2') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) {
        final s = '$v'.split('|');
        if (s.length >= 3) {
          _metaCache.putIfAbsent(
              '$k', () => _Meta(s[0], double.tryParse(s[1]) ?? 0, s[2]));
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
      await p.setString('meta_cache_v2', jsonEncode({
        for (final x in e) x.key: '${x.value.id}|${x.value.rating}|${x.value.age}'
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
    if (r.statusCode != 200) return const _Meta('', 0, '', true);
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
    return const _Meta('', 0, '', true);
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

  // 3) Yaş sınırı (ve puan yedeği): IMDb başlık sayfasındaki JSON-LD
  var age = '';
  try {
    final r = await http.get(Uri.parse('https://www.imdb.com/title/$id/'),
        headers: {
          'User-Agent': _metaUA,
          'Accept-Language': 'en-US,en;q=0.9',
        }).timeout(const Duration(seconds: 10));
    if (r.statusCode == 200) {
      final body = utf8.decode(r.bodyBytes, allowMalformed: true);
      final cr = RegExp(r'"contentRating"\s*:\s*"([^"]+)"').firstMatch(body);
      if (cr != null) age = _ageFromRatingLabel(cr.group(1)!);
      if (rating <= 0) {
        final rv = RegExp(
                r'"aggregateRating"\s*:\s*\{[^}]*?"ratingValue"\s*:\s*"?([0-9.]+)')
            .firstMatch(body);
        if (rv != null) rating = double.tryParse(rv.group(1)!) ?? 0;
      }
    }
  } catch (_) {}
  return _Meta(id, rating, age);
}

// ---- İçerik simgeleri (Şiddet/Korku, Cinsellik/Çıplaklık, Olumsuz örnek) -------
// IMDb "Parents Guide" sayfasındaki şiddet düzeyine göre Türkiye'deki üç içerik
// simgesine çevrilir. Kodlar: v = şiddet veya korku, s = cinsellik veya çıplaklık,
// n = olumsuz örnek (alkol/uyuşturucu/sigara, ağır küfür). "Orta" ve üstü gösterilir.

final Map<String, String> _descCache = {}; // metaKey -> kodlar ('' = yok)
final Map<String, Future<String>> _descPending = {};
bool _descLoaded = false;
bool _descDirty = false;

Future<void> _descLoad() async {
  if (_descLoaded) return;
  _descLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('desc_cache_v1') ?? '{}');
    if (j is Map) j.forEach((k, v) => _descCache.putIfAbsent('$k', () => '$v'));
  } catch (_) {}
}

void _descSave() {
  if (_descDirty) return;
  _descDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _descDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      var e = _descCache.entries.toList();
      if (e.length > 8000) e = e.sublist(e.length - 8000);
      await p.setString(
          'desc_cache_v1', jsonEncode({for (final x in e) x.key: x.value}));
    } catch (_) {}
  });
}

// Önbellekteki simge kodları (ağ isteği yapmaz).
String descCached(Channel c) {
  if (c.kind == Kind.live) return '';
  return _descCache[_metaKey(c)] ?? '';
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

// Detay sayfası açılınca çağrılır (afişler için istek yapılmaz, ağır sayfa).
Future<String> descFor(Channel c) {
  if (c.kind == Kind.live) return Future.value('');
  final key = _metaKey(c);
  return _descPending.putIfAbsent(key, () async {
    await _descLoad();
    final hit = _descCache[key];
    if (hit != null) return hit;
    final m = await _metaOf(c);
    if (m.failed) return '';
    if (m.id.isEmpty) {
      _descCache[key] = '';
      _descSave();
      return '';
    }
    await _metaSlot();
    try {
      final r = await http.get(
          Uri.parse('https://www.imdb.com/title/${m.id}/parentalguide/'),
          headers: {
            'User-Agent': _metaUA,
            'Accept-Language': 'en-US,en;q=0.9',
          }).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return '';
      final body = utf8.decode(r.bodyBytes, allowMalformed: true);
      final sev = <String, int>{};
      // Yeni sayfa (JSON): kategori kimliği ve ardından şiddet düzeyi
      for (final x in RegExp(
              r'"(?:id|categoryId)"\s*:\s*"(NUDITY|VIOLENCE|PROFANITY|ALCOHOL|FRIGHTENING)"[\s\S]{0,700}?"severity"\s*:\s*(?:\{[\s\S]{0,200}?"(?:id|text|value)"\s*:\s*)?"(None|Mild|Moderate|Severe)"',
              caseSensitive: false)
          .allMatches(body)) {
        sev.putIfAbsent(x.group(1)!.toUpperCase(), () => _sevLevel(x.group(2)!));
      }
      // Eski sayfa (HTML) yedeği
      if (sev.isEmpty) {
        for (final x in RegExp(
                r'advisory-(nudity|violence|profanity|alcohol|frightening)[\s\S]{0,2500}?ipl-status-pill[^>]*>\s*(None|Mild|Moderate|Severe)',
                caseSensitive: false)
            .allMatches(body)) {
          sev.putIfAbsent(
              x.group(1)!.toUpperCase(), () => _sevLevel(x.group(2)!));
        }
      }
      if (sev.isEmpty) return ''; // sayfa okunamadı: kaydetme, sonra yeniden dene
      final sb = StringBuffer();
      if ((sev['VIOLENCE'] ?? 0) >= 2 || (sev['FRIGHTENING'] ?? 0) >= 2) {
        sb.write('v');
      }
      if ((sev['NUDITY'] ?? 0) >= 2) sb.write('s');
      if ((sev['ALCOHOL'] ?? 0) >= 2 || (sev['PROFANITY'] ?? 0) >= 3) {
        sb.write('n');
      }
      final out = sb.toString();
      _descCache[key] = out;
      _descSave();
      return out;
    } catch (_) {
      return '';
    } finally {
      _metaRelease();
    }
  }).whenComplete(() {
    _descPending.remove(key);
  });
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
