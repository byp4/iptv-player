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
    final j = jsonDecode(p.getString('meta_cache_v5') ?? '{}');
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
      await p.setString('meta_cache_v5', jsonEncode({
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

// Kullanıcının şu an açtığı detay sayfasındaki film/dizi. Yalnızca bunun istekleri
// sıra beklemeden hemen çalışır; önceki sayfalardan kalan istekler iptal olur.
String? _focusKey;
// Detay sayfası kapanınca odak bırakılır (afişlerin arka plan istekleri yeniden serbest kalır).
void metaUnfocus(Channel c) {
  if (_isFocus(c)) _focusKey = null;
}

void metaFocus(Channel c) {
  _focusKey = c.kind == Kind.live ? null : _metaKey(c);
}

bool _isFocus(Channel c) => c.kind != Kind.live && _focusKey == _metaKey(c);

// Başka bir filme geçildiyse bu isteğin artık anlamı yok.
bool _isStale(Channel c) => _focusKey != null && !_isFocus(c);

Future<_Meta> _metaOf(Channel c) {
  if (c.kind == Kind.live) return Future.value(const _Meta('', 0, ''));
  final key = _metaKey(c);
  return _metaPending.putIfAbsent(key, () async {
    await _metaLoad();
    final hit = _metaCache[key];
    if (hit != null) return hit;
    final prio = _isFocus(c);
    if (!prio) await _metaSlot();
    try {
      if (!prio && _isStale(c)) return const _Meta('', 0, '', '', true);
      final m = await _metaFetch(c);
      if (!m.failed) {
        _metaCache[key] = m;
        _metaSave();
      }
      return m;
    } catch (e, st) {
      _dbg('meta HATA: $e ${st.toString().split('\n').first}');
      return const _Meta('', 0, '', '', true);
    } finally {
      if (!prio) _metaRelease();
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

// ---- Panel bilgisi (Xtream / Xtream biçimli M3U linki): puan + yaş tek istekte -----
// Detay sayfası puanı buradan alır; afişler de aynı kaynağı kullanır ki ikisi tutarlı olsun.
class _Sem {
  int n = 0;
  final int max;
  final List<Completer<void>> w = [];
  _Sem(this.max);
  // high: kullanıcının açtığı detay sayfası; kuyrukta öne geçer.
  Future<void> acquire({bool high = false}) async {
    if (n < max) {
      n++;
      return;
    }
    final c = Completer<void>();
    if (high) {
      w.insert(0, c);
    } else {
      w.add(c);
    }
    await c.future;
  }

  void release() {
    if (w.isNotEmpty) {
      w.removeAt(0).complete();
    } else {
      n--;
    }
  }
}

final _Sem _panelSem = _Sem(3);
final Map<String, Map<String, dynamic>> _panelCache = {};
final Map<String, Future<Map<String, dynamic>>> _panelPending = {};
final Map<String, double> _panelRate = {};

Future<Map<String, dynamic>> _panelInfo(Channel c,
    {bool high = false, bool Function()? alive}) {
  final a = app.active;
  if (a == null || c.kind == Kind.live) {
    return Future.value(<String, dynamic>{});
  }
  final key = _ageKey(c);
  final hit = _panelCache[key];
  if (hit != null) return Future.value(hit);
  return _panelPending.putIfAbsent(key, () async {
    // Tıklanan film (high) afiş istekleriyle sıra beklemez, hemen çalışır.
    if (!high) await _panelSem.acquire();
    try {
      // Kart bu arada ekrandan çıktıysa (hızlı kaydırma) isteği hiç gönderme.
      if (alive != null && !alive()) throw StateError('iptal');
      var info = <String, dynamic>{};
      if (c.kind == Kind.series) {
        if (a.type == 'xtream' && c.id.isNotEmpty) {
          final j = await XtreamApi(a).seriesInfo(c.id);
          final i = j['info'];
          if (i is Map) info = i.cast<String, dynamic>();
        }
      } else {
        final ref = _xtreamRef(a, c);
        if (ref != null) info = await XtreamApi(ref.acc).vodInfo(ref.id);
      }
      if (_panelCache.length > 1500) _panelCache.remove(_panelCache.keys.first);
      _panelCache[key] = info;
      return info;
    } finally {
      if (!high) _panelSem.release();
    }
  }).whenComplete(() {
    _panelPending.remove(key);
  });
}

double _rateFromInfo(Map<String, dynamic> m) {
  var v = _numOf(_ms(m, ['rating']));
  if (v <= 0) {
    final f = _numOf(_ms(m, ['rating_5based']));
    if (f > 0) v = f * 2;
  }
  return (v > 0 && v < 10) ? v : 0; // 10.0 = panel yer tutucusu
}

// ---- Afiş puanı (yalnızca IMDb puanı; yaş sayfaları istenmez) -------------------
final Map<String, String> _idCache = {}; // _metaKey -> tt kimliği
final Map<String, double> _lightCache = {}; // _metaKey -> IMDb puanı
final Map<String, Future<double>> _lightPending = {};
final _Sem _lightSem = _Sem(4);
bool _lightLoaded = false;
bool _lightDirty = false;

Future<void> _lightLoad() async {
  if (_lightLoaded) return;
  _lightLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('rating_cache_v1') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) {
        final d = double.tryParse('$v') ?? 0;
        if (d > 0) _lightCache.putIfAbsent('$k', () => d);
      });
    }
  } catch (_) {}
}

void _lightSave() {
  if (_lightDirty) return;
  _lightDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _lightDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      var e = _lightCache.entries.toList();
      if (e.length > 8000) e = e.sublist(e.length - 8000);
      await p.setString('rating_cache_v1', jsonEncode({for (final x in e) x.key: x.value}));
    } catch (_) {}
  });
}

Future<double> _ratingLight(Channel c, bool Function()? alive) {
  final key = _metaKey(c);
  return _lightPending.putIfAbsent(key, () async {
    await _lightLoad();
    final l = _lightCache[key];
    if (l != null && l > 0) return l;
    final full = _metaCache[key];
    if (full != null && full.rating > 0) return full.rating;
    await _lightSem.acquire();
    try {
      // Kart ekrandan çıktıysa ya da bir detay sayfası açıksa arka plan isteği atlanır.
      if ((alive != null && !alive()) || _focusKey != null) return 0.0;
      final m = await _metaFetch(c, light: true);
      if (m.rating > 0) {
        _lightCache[key] = m.rating;
        _lightSave();
      }
      return m.rating;
    } catch (_) {
      return 0.0;
    } finally {
      _lightSem.release();
    }
  }).whenComplete(() {
    _lightPending.remove(key);
  });
}

// Önbellekteki puan (ağ isteği yapmaz). 0 = bilinmiyor.
double ratingCached(Channel c) {
  if (c.rating > 0) return c.rating;
  if (c.kind == Kind.live) return 0;
  final p = _panelRate[_ageKey(c)];
  if (p != null && p > 0) return p;
  final l = _lightCache[_metaKey(c)];
  if (l != null && l > 0) return l;
  return _metaCache[_metaKey(c)]?.rating ?? 0;
}

// Puan: listedeki puan > panel (detay sayfasıyla aynı) > IMDb araması (imdb: true).
// Afişler bg: true ile hafif IMDb puan araması yapar (M3U / Xtream / Stalker, film ve dizi).
// bg: afiş kartından gelen arka plan isteği (öncelik almaz, kart ekrandan çıkarsa iptal olur).
Future<double> ratingFor(Channel c,
    {bool imdb = true, bool bg = false, bool Function()? alive}) async {
  if (c.rating > 0) return c.rating;
  if (c.kind == Kind.live) return 0;
  final k = _ageKey(c);
  final cached = _panelRate[k];
  if (cached != null && cached > 0) return cached;
  // Dizi afişi: panelin ağır "dizi bilgisi" isteğini beklemeden önce hızlı IMDb puanı.
  var lightTried = false;
  if (bg && imdb && c.kind == Kind.series) {
    lightTried = true;
    final l = await _ratingLight(c, alive);
    if (l > 0) return l;
  }
  try {
    final r = _rateFromInfo(await _panelInfo(c, high: imdb && !bg, alive: alive));
    if (r > 0) {
      _panelRate[k] = r;
      return r;
    }
  } catch (_) {}
  if (!imdb) return 0;
  if (alive != null && !alive()) return 0;
  if (bg) {
    if (lightTried) return 0;
    return _ratingLight(c, alive); // afiş: yalnızca puan, hafif istek
  }
  return (await _metaOf(c)).rating;
}

// Detay sayfasında yaş/simge araması bitti mi? (bitince bulunamayanlara tahmin gösterilir)
final Set<String> _metaDoneKeys = {};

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

// Tanılama günlüğü: başarısızlık nedenini görmek için (detayda yaş rozetine uzun bas).
final List<String> _metaLog = [];
void _dbg(String s) {
  final t = DateTime.now().toIso8601String().substring(11, 19);
  _metaLog.add('$t $s');
  if (_metaLog.length > 120) _metaLog.removeAt(0);
}

Widget metaLogTap(Widget child) => Builder(
      builder: (ctx) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => showDialog(
          context: ctx,
          builder: (_) => AlertDialog(
            title: const Text('Bilgi kaynağı günlüğü'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: SelectableText(
                    _metaLog.isEmpty
                        ? 'Kayıt yok'
                        : _metaLog.reversed.take(40).join('\n'),
                    style: const TextStyle(fontSize: 12)),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))
            ],
          ),
        ),
        child: child,
      ),
    );

Future<http.Response> _imdbGet(String url) => http.get(Uri.parse(url), headers: {
      'User-Agent': _metaUA,
      'Accept-Language': 'en-US,en;q=0.9',
    }).timeout(const Duration(seconds: 12));

final Map<String, Map<String, dynamic>?> _ldCache = {};

// IMDb başlık sayfasındaki JSON-LD (contentRating, description, actor, director...).
Future<Map<String, dynamic>?> _imdbLd(String id) async {
  if (_ldCache.containsKey(id)) return _ldCache[id];
  try {
    final r = await _imdbGet('https://www.imdb.com/title/$id/');
    if (r.statusCode != 200) {
      _dbg('başlık sayfası $id -> HTTP ${r.statusCode}');
      return null;
    }
    final t = utf8.decode(r.bodyBytes, allowMalformed: true);
    final out = <String, dynamic>{};
    // JSON-LD (varsa)
    final m = RegExp(r'<script type="application/ld\+json"[^>]*>([\s\S]*?)</script>')
        .firstMatch(t);
    if (m != null) {
      try {
        final j = jsonDecode(m.group(1)!);
        if (j is Map) out.addAll(j.cast<String, dynamic>());
      } catch (_) {}
    }
    // Ham metin: ilk sürümde çalışan yöntem (JSON-LD bozuk/yoksa da çalışır)
    final cr = RegExp(r'"contentRating"\s*:\s*"([^"]+)"').firstMatch(t);
    if (cr != null) out['contentRating'] = cr.group(1);
    if (out['aggregateRating'] is! Map) {
      final rv = RegExp(r'"aggregateRating"\s*:\s*\{[^}]*?"ratingValue"\s*:\s*"?([0-9.]+)')
          .firstMatch(t);
      if (rv != null) out['aggregateRating'] = {'ratingValue': rv.group(1)};
    }
    final crTxt = '${out['contentRating'] ?? '-'}';
    _dbg('başlık sayfası $id ok: contentRating=$crTxt ld=${m != null}');
    _ldCache[id] = out;
    return out;
  } catch (e) {
    _dbg('başlık sayfası $id hata: $e');
    return null;
  }
}

// imdb.com arama sayfası (Türkçe/İngilizce ad, takma adlar dahil). Adayların başlık
// sayfası doğrulanır: tür (film/dizi) ve yıl (±1) tutmalı. Dönüş: tt kimliği ya da ''.
// Dönüş: tt kimliği, '' = eşleşme yok, null = engellendi / ağ hatası (sonra yeniden denenir).
Future<String?> _imdbFind(String title, int yr, bool isSeries) async {
  final want = _normT(title);
  if (want.length < 3) return '';
  try {
    final q = Uri.encodeComponent(title);
    final r = await _imdbGet(
        'https://www.imdb.com/find/?q=$q&s=tt&ttype=${isSeries ? 'tv' : 'ft'}&ref_=fn_tt_tp');
    if (r.statusCode != 200) {
      _dbg('imdb arama "$title" -> HTTP ${r.statusCode}');
      _imdbCool = DateTime.now().add(const Duration(seconds: 60));
      return null;
    }
    final body = utf8.decode(r.bodyBytes, allowMalformed: true);
    final ids = <String>[];
    for (final m in RegExp(r'/title/(tt\d{6,})/').allMatches(body)) {
      final id = m.group(1)!;
      if (!ids.contains(id)) ids.add(id);
      if (ids.length >= 5) break;
    }
    _dbg('imdb arama "$title": ${ids.length} aday');
    for (final id in ids) {
      final ld = await _imdbLd(id);
      if (ld == null) continue;
      final t = '${ld['@type'] ?? ''}';
      final okType = isSeries
          ? (t == 'TVSeries' || t == 'TVMiniSeries')
          : (t == 'Movie' || t == 'TVMovie');
      if (!okType) continue;
      final dp = RegExp(r'((?:19|20)\d{2})').firstMatch('${ld['datePublished'] ?? ''}');
      final y = dp == null ? 0 : int.parse(dp.group(1)!);
      if (yr > 0 && y > 0) {
        if ((y - yr).abs() <= 1) return id;
        continue;
      }
      // yıl bilinmiyorsa ad (özgün/takma) birebir tutmalı
      final names = [
        _normT('${ld['name'] ?? ''}'),
        _normT('${ld['alternateName'] ?? ''}'),
      ];
      if (names.contains(want)) return id;
    }
  } catch (e) {
    _dbg('imdb arama hata: $e');
    return null;
  }
  return '';
}

// Türkçe harfleri sadeleştir (IMDb araması için ikinci deneme).
String _asciiTr(String s) {
  const m = {
    'ş': 's', 'Ş': 'S', 'ı': 'i', 'İ': 'I', 'ğ': 'g', 'Ğ': 'G',
    'ü': 'u', 'Ü': 'U', 'ö': 'o', 'Ö': 'O', 'ç': 'c', 'Ç': 'C',
  };
  return s.split('').map((ch) => m[ch] ?? ch).join();
}

// Wikidata'da Türkçe/İngilizce etiketle film/dizi ara -> IMDb kimliği (P345).
// Açıklama (film / dizi) ve yıl doğrulanır; yıl tutmuyorsa yalnızca tek adayda kabul.
Future<String> _wdImdbByName(String title, int yr, bool isSeries) async {
  final want = _normT(title);
  if (want.length < 3) return '';
  try {
    final cands = <String>[]; // yıl tutanlar
    final loose = <String>[]; // yıl tutmayan ama ad birebir
    for (final lang in ['tr', 'en']) {
      final j = await _wdGet({
        'action': 'wbsearchentities',
        'search': title,
        'language': lang,
        'uselang': lang,
        'type': 'item',
        'limit': '8',
      });
      final list = j['search'];
      if (list is! List) continue;
      for (final e in list) {
        if (e is! Map) continue;
        final qid = '${e['id'] ?? ''}';
        if (!qid.startsWith('Q')) continue;
        final desc = '${e['description'] ?? ''}'.toLowerCase();
        final isSer = desc.contains('dizi') || desc.contains('series');
        final isMov = desc.contains('film') && !isSer;
        if (isSeries ? !isSer : !isMov) continue;
        if (_normT('${e['label'] ?? ''}') != want) continue;
        final dy = RegExp(r'((?:19|20)\d{2})').firstMatch(desc);
        final y = dy == null ? 0 : int.parse(dy.group(1)!);
        if (yr > 0 && y > 0 && (y - yr).abs() <= 1) {
          if (!cands.contains(qid)) cands.add(qid);
        } else if (yr <= 0 || y <= 0) {
          if (!cands.contains(qid)) cands.add(qid);
        } else if (!loose.contains(qid)) {
          loose.add(qid);
        }
      }
      if (cands.isNotEmpty) break;
    }
    final pick = cands.isNotEmpty ? cands : (loose.length == 1 ? loose : <String>[]);
    if (pick.isEmpty) return '';
    final ent = await _wdGet({
      'action': 'wbgetentities',
      'ids': pick.take(5).join('|'),
      'props': 'claims',
    });
    final ents = ent['entities'];
    if (ents is! Map) return '';
    for (final q in pick) {
      final en = ents[q];
      if (en is! Map) continue;
      final cl = en['claims'];
      final l = cl is Map ? cl['P345'] : null;
      if (l is! List) continue;
      for (final c in l) {
        try {
          final v = '${c['mainsnak']['datavalue']['value']}';
          if (v.startsWith('tt')) return v;
        } catch (_) {}
      }
    }
  } catch (e) {
    _dbg('wikidata ad araması hata: $e');
  }
  return '';
}

// IMDb öneri servisinde ara. Dönüş: tt kimliği, '' = eşleşme yok, null = ağ hatası.
Future<String?> _imdbSearch(String title, int yr, bool isSeries) async {
  final want = _normT(title);
  if (title.length < 2 || want.isEmpty) return '';
  try {
    final first = title.toLowerCase().substring(0, 1);
    final letter = RegExp(r'[a-z0-9]').hasMatch(first) ? first : 'x';
    final q = Uri.encodeComponent(title.toLowerCase());
    final r = await http.get(
        Uri.parse('https://v3.sg.media-imdb.com/suggestion/$letter/$q.json'),
        headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) {
      _dbg('öneri "$title" -> HTTP ${r.statusCode}');
      return null;
    }
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final d = j is Map ? j['d'] : null;
    var best = -1;
    var id = '';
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
        // Türkçe ad: IMDb özgün adı döndürür; yıl birebir tutuyorsa ilk sonucu kabul et.
        final yearOnly = yr > 0 && ey == yr && id.isEmpty && d.indexOf(e) < 3;
        if (!exact && !near && !yearOnly) continue;
        var sc = exact ? 4 : (near ? 1 : 2);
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
    if (best < 1) _dbg('eşleşme yok: "$title" ($yr)');
    return best < 1 ? '' : id;
  } catch (e) {
    _dbg('öneri "$title" hata: $e');
    return null;
  }
}

// TMDB kimliğinden IMDb kimliği (Wikidata, anahtarsız).
Future<String> _imdbFromTmdb(String tmdb, bool isSeries) async {
  try {
    final prop = isSeries ? 'P4983' : 'P4947';
    final q = 'SELECT ?i WHERE { ?f wdt:$prop "$tmdb" . ?f wdt:P345 ?i } LIMIT 1';
    final r = await http.get(
        Uri.parse(
            'https://query.wikidata.org/sparql?format=json&query=${Uri.encodeComponent(q)}'),
        headers: {
          'User-Agent': 'IPTVPlayer/1.0 (personal app)',
          'Accept': 'application/sparql-results+json',
        }).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return '';
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final b = (j['results']?['bindings']) as List?;
    if (b == null || b.isEmpty) return '';
    final v = '${b.first['i']?['value'] ?? ''}';
    return v.startsWith('tt') ? v : '';
  } catch (_) {
    return '';
  }
}

Future<_Meta> _metaFetch(Channel c, {bool light = false}) async {
  final sp = _splitTitle(c.name);
  final title = sp[0];
  var year = sp[1];
  if (title.length < 2 || _normT(title).isEmpty) return const _Meta('', 0, '');
  final isSeries = c.kind == Kind.series;

  // Panel bilgisi: özgün ad, yıl, IMDb/TMDB kimliği (Türkçe adlı filmleri bulmak için)
  var info = <String, dynamic>{};
  var panelFail = false;
  if (light) {
    // Afiş: ağır panel isteği beklenmez; önbellekte varsa kullanılır.
    info = _panelCache[_ageKey(c)] ?? <String, dynamic>{};
  } else {
    try {
      info = await _panelInfo(c, high: true);
    } catch (_) {
      panelFail = true;
    }
  }
  var blocked = false; // IMDb engelledi / ağ hatası: "bulunamadı" diye kaydetme
  if (year.isEmpty) {
    final ym = RegExp(r'((?:19|20)\d{2})')
        .firstMatch(_ms(info, ['releasedate', 'releaseDate', 'release_date', 'year']));
    if (ym != null) year = ym.group(1)!;
  }
  final yr = int.tryParse(year) ?? 0;

  var id = _idCache[_metaKey(c)] ?? ''; // afişte bulunan kimlik tekrar aranmaz
  final direct = RegExp(r'tt\d{6,}').firstMatch(_ms(info, ['imdb_id', 'imdb', 'imdbid']));
  if (direct != null) id = direct.group(0)!;

  // TMDB kimliği (panel verdiyse) en kesin yoldur.
  if (id.isEmpty) {
    final tm = RegExp(r'\d+').firstMatch(_ms(info, ['tmdb_id', 'tmdb']));
    if (tm != null && !light) id = await _imdbFromTmdb(tm.group(0)!, isSeries);
  }

  // Ad: özgün ad, Türkçe/İngilizce ad, alt başlıksız ad, Türkçe harfsiz ad
  if (id.isEmpty) {
    final names = <String>[];
    void addName(String n) {
      final t = n.trim();
      if (t.length >= 3 && !names.any((x) => _normT(x) == _normT(t))) names.add(t);
    }

    addName(_ms(info, ['o_name', 'original_name', 'originalname']));
    addName(title);
    addName(title.split(RegExp(r'\s*[:–]\s*|\s+-\s+')).first);
    addName(_asciiTr(title));
    for (final n in names) {
      final r = await _imdbSearch(n, yr, isSeries);
      if (r == null) return const _Meta('', 0, '', '', true);
      if (r.isNotEmpty) {
        id = r;
        break;
      }
    }
    // Öneri servisi bulamadıysa imdb.com arama sayfası (Türkçe adlar için daha iyi).
    // Afişler için yapılmaz: yüzlerce istek IMDb'nin engellemesine yol açıyordu.
    if (id.isEmpty && !light) {
      for (final n in names.take(2)) {
        final f = await _imdbFind(n, yr, isSeries);
        if (f == null) {
          blocked = true;
          break;
        }
        id = f;
        if (id.isNotEmpty) {
          _dbg('imdb arama ile bulundu: "$n" -> $id');
          break;
        }
      }
    }
    // Hâlâ yok: Wikidata'da Türkçe/İngilizce etiketle ara.
    if (id.isEmpty && !light) {
      for (final n in names.take(2)) {
        id = await _wdImdbByName(n, yr, isSeries);
        if (id.isNotEmpty) {
          _dbg('wikidata ile bulundu: "$n" -> $id');
          break;
        }
      }
    }
  }
  if (id.isEmpty) {
    // Panel isteği başarısızsa "bulunamadı" diye kaydetme; sonra yeniden denensin.
    return (panelFail || blocked || light)
        ? const _Meta('', 0, '', '', true)
        : const _Meta('', 0, '');
  }

  _idCache[_metaKey(c)] = id;

  // 2) Puan (Cinemeta) ve 3) IMDb Parents Guide sayfası AYNI ANDA istenir (daha hızlı).
  //    Parents Guide: sınıflandırmalar + şiddet düzeyleri. Engellenirse başlık
  //    sayfasındaki \"contentRating\" denenir.
  Future<double> cinemeta() async {
    try {
      final r = await http.get(
          Uri.parse(
              'https://v3-cinemeta.strem.io/meta/${isSeries ? 'series' : 'movie'}/$id.json'),
          headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        final m = j is Map ? j['meta'] : null;
        if (m is Map) return double.tryParse('${m['imdbRating'] ?? ''}') ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<String> parentsGuide() async {
    if (!DateTime.now().isAfter(_imdbCool)) return '';
    try {
      final r = await _imdbGet('https://www.imdb.com/title/$id/parentalguide/');
      if (r.statusCode == 200) {
        return utf8.decode(r.bodyBytes, allowMalformed: true);
      }
      _imdbCool = DateTime.now().add(const Duration(seconds: 60));
      _dbg('parentalguide $id -> HTTP ${r.statusCode}');
    } catch (e) {
      _dbg('parentalguide $id hata: $e');
    }
    return '';
  }

  // Afiş için hafif mod: yalnızca puan (Parents Guide / yaş sayfaları istenmez).
  if (light) return _Meta(id, await cinemeta(), '', '', true);

  final both = await Future.wait<Object>([cinemeta(), parentsGuide()]);
  var rating = both[0] as double;
  final body = both[1] as String;

  final sev = <String, int>{};
  var age = '';
  if (body.isNotEmpty) {
    for (final x in RegExp(
            r'"(?:id|categoryId)"\s*:\s*"(NUDITY|VIOLENCE|PROFANITY|ALCOHOL|FRIGHTENING)"[\s\S]{0,900}?"severity(?:Summary)?"\s*:\s*(?:\{[\s\S]{0,200}?"(?:id|text|value)"\s*:\s*)?"(None|Mild|Moderate|Severe)"',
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
    if (sev.isEmpty) {
      // Görünür metin yedeği: "Sex & Nudity ... Moderate" gibi
      const labels = {
        'NUDITY': r'Sex\s*(?:&amp;|&)\s*Nudity',
        'VIOLENCE': r'Violence\s*(?:&amp;|&)\s*Gore',
        'PROFANITY': r'Profanity',
        'ALCOHOL': r'Alcohol,\s*Drugs\s*(?:&amp;|&)\s*Smoking',
        'FRIGHTENING': r'Frightening\s*(?:&amp;|&)\s*Intense\s*Scenes',
      };
      labels.forEach((k, v) {
        final m = RegExp('(?:$v)[^A-Za-z]{0,300}?>\\s*(None|Mild|Moderate|Severe)\\s*<',
                caseSensitive: false)
            .firstMatch(body);
        if (m != null) sev[k] = _sevLevel(m.group(1)!);
      });
    }
    // Yaş: Türkiye > ABD
    age = trAge(_certFrom(body, 'TR', 'Turkey'));
    if (age.isEmpty) {
      age = _ageFromRatingLabel(_certFrom(body, 'US', 'United States'));
    }
    final sevTxt = sev.isEmpty ? '-' : sev.toString();
    final ageTxt = age.isEmpty ? '-' : age;
    _dbg('parentalguide $id ok: ${body.length} bayt, düzeyler=$sevTxt yaş=$ageTxt');
  }

  // Başlık sayfası (JSON-LD): contentRating + puan yedeği
  if (age.isEmpty) {
    final ld = await _imdbLd(id);
    if (ld != null) {
      age = _ageFromRatingLabel('${ld['contentRating'] ?? ''}');
      if (rating <= 0) {
        final ag = ld['aggregateRating'];
        if (ag is Map) rating = double.tryParse('${ag['ratingValue'] ?? ''}') ?? 0;
      }
    }
  }
  // Tahmini yaş (~) gösterilmez: yalnızca gerçek sınıflandırma yazılır.

  // İçerik simgeleri: "Orta" ve üstü
  final sb = StringBuffer();
  if ((sev['VIOLENCE'] ?? 0) >= 2 || (sev['FRIGHTENING'] ?? 0) >= 2) sb.write('v');
  if ((sev['NUDITY'] ?? 0) >= 2) sb.write('s');
  if ((sev['ALCOHOL'] ?? 0) >= 2 || (sev['PROFANITY'] ?? 0) >= 3) sb.write('n');

  final ageTxt2 = age.isEmpty ? '-' : age;
  _dbg('$title ($year) -> $id yaş=$ageTxt2 puan=$rating');
  // Hiçbir şey okunamadıysa kaydetme: sonra yeniden denensin.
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

// ---- Eksik film/dizi bilgisini tamamlama (açıklama, oyuncular, yönetmen, tür) ----
// Panel bu alanları boş döndürürse IMDb kimliği üzerinden Cinemeta'dan alınır.
// Açıklama için önce Türkçe Vikipedi özeti (Wikidata'daki IMDb bağlantısıyla), yoksa
// Cinemeta'nın (İngilizce) açıklaması kullanılır. Sonuç telefona kaydedilir.

final Map<String, Map<String, String>> _extraCache = {};
bool _extraLoaded = false;
bool _extraDirty = false;

const Map<String, String> _genreTr = {
  'action': 'Aksiyon',
  'adventure': 'Macera',
  'animation': 'Animasyon',
  'biography': 'Biyografi',
  'comedy': 'Komedi',
  'crime': 'Suç',
  'documentary': 'Belgesel',
  'drama': 'Dram',
  'family': 'Aile',
  'fantasy': 'Fantastik',
  'history': 'Tarih',
  'horror': 'Korku',
  'music': 'Müzik',
  'musical': 'Müzikal',
  'mystery': 'Gizem',
  'romance': 'Romantik',
  'science fiction': 'Bilim Kurgu',
  'sci-fi': 'Bilim Kurgu',
  'sport': 'Spor',
  'thriller': 'Gerilim',
  'war': 'Savaş',
  'western': 'Vestern',
  'reality-tv': 'Gerçeklik',
  'talk-show': 'Sohbet',
  'news': 'Haber',
  'film-noir': 'Kara Film',
};

Future<void> _extraLoad() async {
  if (_extraLoaded) return;
  _extraLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('extra_cache_v1') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) {
        if (v is Map) {
          _extraCache.putIfAbsent(
              '$k', () => v.map((a, b) => MapEntry('$a', '$b')));
        }
      });
    }
  } catch (_) {}
}

void _extraSave() {
  if (_extraDirty) return;
  _extraDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _extraDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      var e = _extraCache.entries.toList();
      if (e.length > 300) e = e.sublist(e.length - 300);
      await p.setString(
          'extra_cache_v1', jsonEncode({for (final x in e) x.key: x.value}));
    } catch (_) {}
  });
}

String _joinList(dynamic v, [int max = 12]) {
  if (v is List) {
    return v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).take(max).join(', ');
  }
  return v == null ? '' : '$v'.trim();
}

// Türkçe Vikipedi özeti: IMDb kimliği -> Wikidata -> trwiki sayfası -> özet.
Future<String> _trWikiPlot(String imdbId) async {
  try {
    final q =
        'SELECT ?a WHERE { ?f wdt:P345 "$imdbId" . ?a schema:about ?f ; schema:isPartOf <https://tr.wikipedia.org/> } LIMIT 1';
    final r = await http.get(
        Uri.parse(
            'https://query.wikidata.org/sparql?format=json&query=${Uri.encodeComponent(q)}'),
        headers: {
          'User-Agent': 'IPTVPlayer/1.0 (personal app)',
          'Accept': 'application/sparql-results+json',
        }).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) return '';
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final b = (j['results']?['bindings']) as List?;
    if (b == null || b.isEmpty) return '';
    final url = '${b.first['a']?['value'] ?? ''}';
    final i = url.indexOf('/wiki/');
    if (i < 0) return '';
    final title = url.substring(i + 6); // zaten yüzde-kodlu
    final s = await http.get(
        Uri.parse('https://tr.wikipedia.org/api/rest_v1/page/summary/$title'),
        headers: {'User-Agent': 'IPTVPlayer/1.0 (personal app)'}).timeout(const Duration(seconds: 10));
    if (s.statusCode != 200) return '';
    final sj = jsonDecode(utf8.decode(s.bodyBytes));
    return '${sj['extract'] ?? ''}'.trim();
  } catch (_) {
    return '';
  }
}

Future<Map<String, String>> _extraInfo(Channel c) async {
  final m = await _metaOf(c);
  if (m.id.isEmpty) {
    _dbg('açıklama: IMDb kimliği yok (${c.name})');
    return {};
  }
  await _extraLoad();
  final hit = _extraCache[m.id];
  if (hit != null) return hit;
  final out = <String, String>{};
  // 1) Cinemeta
  try {
    final r = await http.get(
        Uri.parse(
            'https://v3-cinemeta.strem.io/meta/${c.kind == Kind.series ? 'series' : 'movie'}/${m.id}.json'),
        headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) {
      _dbg('cinemeta ${m.id} -> HTTP ${r.statusCode}');
    } else {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final meta = j is Map ? j['meta'] : null;
      if (meta is Map) {
        final desc = '${meta['description'] ?? ''}'.trim();
        if (desc.isNotEmpty) out['plot'] = desc;
        final cast = _joinList(meta['cast']);
        if (cast.isNotEmpty) out['cast'] = cast;
        final dir = _joinList(meta['director']);
        if (dir.isNotEmpty) out['director'] = dir;
        final g = meta['genres'];
        if (g is List && g.isNotEmpty) {
          out['genre'] = g
              .map((e) => _genreTr['$e'.toLowerCase().trim()] ?? '$e')
              .take(4)
              .join(', ');
        }
        final rt = '${meta['imdbRating'] ?? ''}';
        if (double.tryParse(rt) != null) out['rating'] = rt;
      }
    }
  } catch (e) {
    _dbg('cinemeta ${m.id} hata: $e');
  }
  // 2) Eksik kalanlar için IMDb başlık sayfası (JSON-LD)
  if (out['plot'] == null || out['cast'] == null || out['genre'] == null || out['director'] == null) {
    final ld = await _imdbLd(m.id);
    if (ld != null) {
      String names(dynamic v) {
        if (v is List) {
          return v.map((e) => e is Map ? '${e['name'] ?? ''}' : '$e').where((e) => e.trim().isNotEmpty).take(12).join(', ');
        }
        if (v is Map) return '${v['name'] ?? ''}';
        return v == null ? '' : '$v';
      }
      final d = '${ld['description'] ?? ''}'.trim();
      if (out['plot'] == null && d.isNotEmpty) out['plot'] = d;
      final ac = names(ld['actor']);
      if (out['cast'] == null && ac.isNotEmpty) out['cast'] = ac;
      final di = names(ld['director']);
      if (out['director'] == null && di.isNotEmpty) out['director'] = di;
      final ge = ld['genre'];
      if (out['genre'] == null && ge != null) {
        final l = ge is List ? ge : ['$ge'];
        out['genre'] = l.map((e) => _genreTr['$e'.toLowerCase().trim()] ?? '$e').take(4).join(', ');
      }
    }
  }
  final tr = await _trWikiPlot(m.id);
  if (tr.isNotEmpty) out['plot'] = tr; // Türkçe varsa onu tercih et
  if (out.isEmpty) return out; // hiçbir şey alınamadı: kaydetme, sonra yeniden dene
  _dbg('açıklama ${m.id}: ${out.keys.join(',')}');
  _extraCache[m.id] = out;
  _extraSave();
  return out;
}

// Panelin verdiği bilgide eksik alanları doldurur; eksik yoksa aynı nesneyi döndürür.
Future<Map<String, dynamic>> withExtraInfo(
    Channel c, Map<String, dynamic> info) async {
  if (c.kind == Kind.live) return info;
  bool missing(List<String> k) => _ms(info, k).isEmpty;
  if (!missing(['plot', 'description']) &&
      !missing(['cast', 'actors']) &&
      !missing(['genre']) &&
      !missing(['director'])) {
    return info;
  }
  final x = await _extraInfo(c);
  if (x.isEmpty) return info;
  final out = <String, dynamic>{...info};
  if (missing(['plot', 'description']) && x['plot'] != null) out['plot'] = x['plot'];
  if (missing(['cast', 'actors']) && x['cast'] != null) out['cast'] = x['cast'];
  if (missing(['director']) && x['director'] != null) out['director'] = x['director'];
  if (missing(['genre']) && x['genre'] != null) out['genre'] = x['genre'];
  if (missing(['rating']) && x['rating'] != null) out['rating'] = x['rating'];
  return out;
}
