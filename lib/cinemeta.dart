part of 'main.dart';

// =============================================================================
// Cinemeta (Stremio)  —  film / dizi için TEK bilgi kaynağı
//   afiş, arka plan, IMDb puanı, tür, süre, açıklama, oyuncu, yönetmen, fragman.
// Anahtar gerekmez. İki kademe:
//   cmLite(c) : katalog araması (afiş + puan + tür + açıklama), kartlar için
//   cmFull(c) : /meta/ isteği (oyuncu, yönetmen, fragman da gelir), hover/tıklama için
// Sonuçlar bellekte tutulur; bulunanlar (hafif alanlarla) telefona da kaydedilir.
// =============================================================================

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

class CmMeta {
  final String id; // IMDb kimliği (tt...)
  final String name;
  final String year;
  final String poster;
  final String background;
  final double rating;
  final String desc;
  final String runtime; // örn. "136 min"
  final List<String> genres;
  final List<String> cast;
  final List<String> director;
  final String trailer; // YouTube kimliği
  final bool full;
  const CmMeta({
    this.id = '',
    this.name = '',
    this.year = '',
    this.poster = '',
    this.background = '',
    this.rating = 0,
    this.desc = '',
    this.runtime = '',
    this.genres = const [],
    this.cast = const [],
    this.director = const [],
    this.trailer = '',
    this.full = false,
  });

  // Süre metninden yalnızca dakika sayısı ("136 min" -> "136").
  String get runtimeMinutes {
    final m = RegExp(r'\d+').firstMatch(runtime);
    return m == null ? '' : m.group(0)!;
  }

  // Bu kaydın boş alanlarını [b]'den doldurur.
  CmMeta fillFrom(CmMeta b) => CmMeta(
        id: id.isNotEmpty ? id : b.id,
        name: name.isNotEmpty ? name : b.name,
        year: year.isNotEmpty ? year : b.year,
        poster: poster.isNotEmpty ? poster : b.poster,
        background: background.isNotEmpty ? background : b.background,
        rating: rating > 0 ? rating : b.rating,
        desc: desc.isNotEmpty ? desc : b.desc,
        runtime: runtime.isNotEmpty ? runtime : b.runtime,
        genres: genres.isNotEmpty ? genres : b.genres,
        cast: cast.isNotEmpty ? cast : b.cast,
        director: director.isNotEmpty ? director : b.director,
        trailer: trailer.isNotEmpty ? trailer : b.trailer,
        full: full || b.full,
      );
}

// Afiş adresindeki boyutu değiştirir (small / medium / large).
String cmPoster(String url, String size) => url.isEmpty
    ? url
    : url.replaceFirst(
        RegExp(r'/poster/(small|medium|large)/'), '/poster/$size/');

String _cmFold(String s) {
  const from = 'çğıöşüÇĞİÖŞÜâîûÂÎÛ';
  const to = 'cgiosuCGIOSUaiuAIU';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString();
}

CmMeta _cmParse(Map m, {required bool full}) {
  String s(dynamic v) => v == null ? '' : '$v'.trim();
  List<String> l(dynamic v) => v is List
      ? [
          for (final e in v)
            if (s(e).isNotEmpty) s(e)
        ]
      : <String>[];
  var trailer = '';
  final ts = m['trailerStreams'];
  if (ts is List) {
    for (final t in ts) {
      if (t is Map && s(t['ytId']).isNotEmpty) {
        trailer = s(t['ytId']);
        break;
      }
    }
  }
  if (trailer.isEmpty) {
    final tr = m['trailers'];
    if (tr is List) {
      for (final t in tr) {
        if (t is Map && s(t['source']).isNotEmpty) {
          trailer = s(t['source']);
          break;
        }
      }
    }
  }
  final ySrc = s(m['year']).isNotEmpty ? s(m['year']) : s(m['releaseInfo']);
  final ym = RegExp(r'((?:19|20)\d{2})').firstMatch(ySrc);
  final rt = double.tryParse(s(m['imdbRating'])) ?? 0;
  return CmMeta(
    id: s(m['imdb_id']).isNotEmpty ? s(m['imdb_id']) : s(m['id']),
    name: s(m['name']),
    year: ym == null ? '' : ym.group(1)!,
    poster: s(m['poster']),
    background: s(m['background']),
    rating: (rt > 0 && rt < 10) ? rt : 0,
    desc: s(m['description']),
    runtime: s(m['runtime']),
    genres: [
      for (final g in l(m['genres']).take(4)) _genreTr[g.toLowerCase()] ?? g
    ],
    cast: l(m['cast']).take(12).toList(),
    director: l(m['director']).take(3).toList(),
    trailer: trailer,
    full: full,
  );
}

final Map<String, CmMeta?> _cmCache = {}; // anahtar -> kayıt (null = bulunamadı)
final Map<String, CmMeta> _cmFullCache = {};
final Map<String, Future<CmMeta?>> _cmPending = {};
final Map<String, Future<CmMeta?>> _cmFullPending = {};
final _Sem _cmSem = _Sem(6);
bool _cmLoaded = false;
bool _cmDirty = false;

String _cmType(Channel c) => c.kind == Kind.series ? 'series' : 'movie';

Future<void> _cmLoad() async {
  if (_cmLoaded) return;
  _cmLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('cinemeta_cache_v1') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) {
        if (v is! Map) return;
        final key = '$k';
        if (_cmCache[key] != null) return;
        _cmCache[key] = CmMeta(
          id: '${v['i'] ?? ''}',
          name: '${v['n'] ?? ''}',
          year: '${v['y'] ?? ''}',
          poster: '${v['p'] ?? ''}',
          background: '${v['b'] ?? ''}',
          rating: double.tryParse('${v['r'] ?? ''}') ?? 0,
          runtime: '${v['t'] ?? ''}',
          genres: [
            for (final g in '${v['g'] ?? ''}'.split('|'))
              if (g.isNotEmpty) g
          ],
        );
      });
    }
  } catch (_) {}
}

void _cmSave() {
  if (_cmDirty) return;
  _cmDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _cmDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      final e = [
        for (final x in _cmCache.entries)
          if (x.value != null) x
      ];
      final tail = e.length > 3000 ? e.sublist(e.length - 3000) : e;
      await p.setString('cinemeta_cache_v1', jsonEncode({
        for (final x in tail)
          x.key: {
            'i': x.value!.id,
            'n': x.value!.name,
            'y': x.value!.year,
            'p': x.value!.poster,
            'b': x.value!.background,
            'r': x.value!.rating,
            't': x.value!.runtime,
            'g': x.value!.genres.join('|'),
          }
      }));
    } catch (_) {}
  });
}

// ---- Eşzamanlı (ağ isteği yapmayan) erişim ---------------------------------------
CmMeta? cmCached(Channel c) {
  if (c.kind == Kind.live) return null;
  final k = _metaKey(c);
  return _cmFullCache[k] ?? _cmCache[k];
}

bool cmKnown(Channel c) => c.kind == Kind.live || _cmCache.containsKey(_metaKey(c));

String? cmPosterCached(Channel c) {
  final m = cmCached(c);
  return (m != null && m.poster.isNotEmpty) ? m.poster : null;
}

// ---- Ağ ---------------------------------------------------------------------------
Future<CmMeta?> _cmMetaById(String type, String id) async {
  final r = await http.get(
      Uri.parse('https://v3-cinemeta.strem.io/meta/$type/$id.json'),
      headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 10));
  if (r.statusCode == 404) return null;
  if (r.statusCode != 200) throw Exception('cinemeta ${r.statusCode}');
  final j = jsonDecode(utf8.decode(r.bodyBytes));
  final m = j is Map ? j['meta'] : null;
  if (m is! Map) return null;
  return _cmParse(m, full: true);
}

Future<CmMeta?> _cmSearch(String type, String q, int yr) async {
  final want = _normT(q);
  if (want.length < 2) return null;
  final r = await http.get(
      Uri.parse(
          'https://v3-cinemeta.strem.io/catalog/$type/top/search=${Uri.encodeComponent(q.toLowerCase())}.json'),
      headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 8));
  if (r.statusCode != 200) throw Exception('cinemeta ${r.statusCode}');
  final j = jsonDecode(utf8.decode(r.bodyBytes));
  final ms = j is Map ? j['metas'] : null;
  if (ms is! List) return null;
  for (final m in ms.take(8)) {
    if (m is! Map) continue;
    if (_normT('${m['name'] ?? ''}') != want) continue;
    final cm = _cmParse(m, full: false);
    final y = int.tryParse(cm.year) ?? 0;
    if (yr > 0 && y > 0 && (y - yr).abs() > 1) continue;
    if (cm.id.isEmpty && cm.poster.isEmpty) continue;
    return cm;
  }
  return null;
}

Future<CmMeta?> _cmFind(Channel c) async {
  final sp = _splitTitle(c.name);
  final title = sp[0];
  final yr = int.tryParse(sp[1]) ?? 0;
  final type = _cmType(c);
  final info = _panelCache[_ageKey(c)] ?? <String, dynamic>{};

  // 1) Sağlayıcının kendi IMDb kimliği varsa doğrudan o kayıt.
  final direct =
      RegExp(r'tt\d{6,}').firstMatch(_ms(info, ['imdb_id', 'imdb', 'imdbid']));
  if (direct != null) {
    final m = await _cmMetaById(type, direct.group(0)!);
    if (m != null) return m;
  }

  // 2) Ad ile katalog araması: özgün ad, ad, alt başlıksız ad, Türkçe harfsiz ad.
  final names = <String>[];
  void add(String n) {
    final t = n.trim();
    if (t.length >= 2 && !names.any((x) => _normT(x) == _normT(t))) names.add(t);
  }

  add(_ms(info, ['o_name', 'original_name', 'originalname']));
  add(title);
  add(title.split(RegExp(r'\s*[:–]\s*|\s+-\s+')).first);
  add(_cmFold(title));
  for (final n in names.take(3)) {
    final r = await _cmSearch(type, n, yr);
    if (r != null) return r;
  }
  return null;
}

// Hafif kayıt: afiş + puan + tür + açıklama. high: kullanıcının odaklandığı öğe (kuyrukta öne geçer).
Future<CmMeta?> cmLite(Channel c,
    {bool Function()? alive, bool high = false}) {
  if (c.kind == Kind.live) return Future.value(null);
  final key = _metaKey(c);
  return _cmPending.putIfAbsent(key, () async {
    await _cmLoad();
    if (_cmCache.containsKey(key)) return _cmCache[key];
    await _cmSem.acquire(high: high);
    try {
      if (alive != null && !alive()) return null;
      final m = await _cmFind(c);
      _cmCache[key] = m; // null = gerçekten bulunamadı (ağ hatasında buraya gelinmez)
      if (m != null) _cmSave();
      return m;
    } catch (_) {
      return null; // geçici hata: kaydedilmez, sonra yeniden denenir
    } finally {
      _cmSem.release();
    }
  }).whenComplete(() {
    _cmPending.remove(key);
  });
}

// Tam kayıt: oyuncu, yönetmen, fragman, tam açıklama.
Future<CmMeta?> cmFull(Channel c) async {
  if (c.kind == Kind.live) return null;
  final key = _metaKey(c);
  final hit = _cmFullCache[key];
  if (hit != null) return hit;
  final lite = await cmLite(c, high: true);
  if (lite == null || lite.id.isEmpty) return lite;
  if (lite.full) return lite;
  return _cmFullPending.putIfAbsent(key, () async {
    try {
      final m = await _cmMetaById(_cmType(c), lite.id);
      if (m != null) {
        final merged = m.fillFrom(lite);
        _cmFullCache[key] = merged;
        return merged;
      }
    } catch (_) {}
    return lite;
  }).whenComplete(() {
    _cmFullPending.remove(key);
  });
}
