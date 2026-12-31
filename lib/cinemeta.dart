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
  final bool turkish; // özgün dili Türkçe (yerli yapım)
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
    this.turkish = false,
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
        turkish: turkish || b.turkish,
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
    turkish: RegExp(r'^\s*(turkey|türkiye)', caseSensitive: false)
        .hasMatch(s(m['country'])),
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
      final enc = await compute(_jsonEncodeIso, {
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
      });
      await p.setString('cinemeta_cache_v1', enc);
    } catch (_) {}
  });
}

// ---- Eşzamanlı (ağ isteği yapmayan) erişim ---------------------------------------
CmMeta? cmCached(Channel c) {
  if (c.kind == Kind.live) return null;
  final k = _metaKey(c);
  return _cmFullCache['$k|${isEn ? 'en' : 'tr'}'] ?? _cmCache[k];
}

bool cmKnown(Channel c) => c.kind == Kind.live || _cmCache.containsKey(_metaKey(c));

String? cmPosterCached(Channel c) {
  final m = cmCached(c);
  return (m != null && m.poster.isNotEmpty) ? m.poster : null;
}

// Büyük JSON yanıtlarını arayüz iş parçacığını tutmadan çözer / yazar (zayıf TV kutuları için).
dynamic _jsonDecodeBytes(List<int> b) => jsonDecode(utf8.decode(b));
String _jsonEncodeIso(Object o) => jsonEncode(o);
Future<dynamic> _decodeBody(List<int> b) async =>
    b.length > 16000 ? await compute(_jsonDecodeBytes, b) : _jsonDecodeBytes(b);

// ---- Ağ ---------------------------------------------------------------------------
Future<CmMeta?> _cmMetaById(String type, String id) async {
  final r = await http.get(
      Uri.parse('https://v3-cinemeta.strem.io/meta/$type/$id.json'),
      headers: {'User-Agent': _metaUA}).timeout(const Duration(seconds: 10));
  if (r.statusCode == 404) return null;
  if (r.statusCode != 200) throw Exception('cinemeta ${r.statusCode}');
  final j = await _decodeBody(r.bodyBytes);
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
  final j = await _decodeBody(r.bodyBytes);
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
  final title = _noTags(sp[0]);
  final yr = int.tryParse(sp[1]) ?? 0;
  final type = _cmType(c);
  final info = _panelCache[_itemKey(c)] ?? <String, dynamic>{};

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

// ---- TMDB (Türkçe) -----------------------------------------------------------------
// Kaynak sırası (açıklama / oyuncu / yönetmen / afiş / arka plan için):
//   1) TMDB tr-TR  (kullanıcı ücretsiz API anahtarı girdiyse; en iyi Türkçe içerik)
//   2) Panelin (Xtream) kendi bilgisi (çoğu panel zaten TMDB'den doldurur)
//   3) Cinemeta (İngilizce; anahtar gerekmez, yedek)
// Gerçek TMDB anahtarı artık APK'ya hiç gömülmez: mevcut lisans Worker'ı
// (worker/license-worker.js) üzerinden vekil (proxy) kullanılır. Worker, lisans kontrolünde
// zaten gönderilen cihaz kimliğini (mac) devices tablosunda kontrol eder, anahtarı kendi
// Secrets'ından ekleyip TMDB'ye iletir. kLicenseApi ('.../license') ile aynı origin'i kullanır.
Uri _tmdbUri(String path, Map<String, String> q) {
  final base = Uri.parse(kLicenseApi);
  final params = {
    'language': isEn ? 'en-US' : 'tr-TR',
    ...q,
    'mac': lic.mac,
  };
  return base.replace(path: '/tmdb/3/$path', queryParameters: params);
}

Future<Map?> _tmdbGet(String path, Map<String, String> q) async {
  if (lic.mac.isEmpty) return null;
  final uri = _tmdbUri(path, q);
  final r = await http.get(uri, headers: {
    'User-Agent': _metaUA,
  }).timeout(const Duration(seconds: 10));
  if (r.statusCode != 200) return null;
  final j = await _decodeBody(r.bodyBytes);
  return j is Map ? j : null;
}

Future<CmMeta?> _tmdbFind(Channel c, CmMeta? base,
    Map<String, dynamic> panel) async {
  if (lic.mac.isEmpty) return null;
  final isTv = c.kind == Kind.series;
  final kind = isTv ? 'tv' : 'movie';
  final sp = _splitTitle(c.name);
  final yr = int.tryParse(sp[1]) ?? 0;
  final append = {
    'append_to_response': 'credits,videos',
    'include_video_language': isEn ? 'en,null' : 'tr,en,null',
  };
  Map? d;
  // a) panel TMDB kimliği verdiyse doğrudan
  final tid = RegExp(r'^\d+$').firstMatch(_ms(panel, ['tmdb_id', 'tmdb']));
  if (tid != null) d = await _tmdbGet('$kind/${tid.group(0)}', append);
  // b) IMDb kimliği (Cinemeta ya da panel)
  if (d == null) {
    final imdb = (base != null && base.id.startsWith('tt'))
        ? base.id
        : (RegExp(r'tt\d{6,}').firstMatch(_ms(panel, ['imdb_id', 'imdb']))?.group(0) ?? '');
    if (imdb.isNotEmpty) {
      final f = await _tmdbGet('find/$imdb', {'external_source': 'imdb_id'});
      final res = f == null ? null : f[isTv ? 'tv_results' : 'movie_results'];
      if (res is List && res.isNotEmpty && res.first is Map) {
        d = await _tmdbGet('$kind/${(res.first as Map)['id']}', append);
      }
    }
  }
  // c) ad ile arama (Türkçe ad, özgün ad, alt başlıksız ad)
  if (d == null) {
    final names = <String>[];
    void add(String n) {
      final t = n.trim();
      if (t.length >= 2 && !names.any((x) => _normT(x) == _normT(t))) names.add(t);
    }

    add(_ms(panel, ['o_name', 'original_name', 'originalname']));
    add(_noTags(sp[0]));
    add(_noTags(sp[0]).split(RegExp(r'\s*[:–]\s*|\s+-\s+')).first);
    for (final n in names.take(3)) {
      final q = <String, String>{'query': n};
      if (yr > 0) q[isTv ? 'first_air_date_year' : 'year'] = '$yr';
      var f = await _tmdbGet('search/$kind', q);
      var res = f == null ? null : f['results'];
      if ((res is! List || res.isEmpty) && yr > 0) {
        f = await _tmdbGet('search/$kind', {'query': n});
        res = f == null ? null : f['results'];
      }
      if (res is List && res.isNotEmpty && res.first is Map) {
        final m = res.first as Map;
        final rd = '${m[isTv ? 'first_air_date' : 'release_date'] ?? ''}';
        final y = int.tryParse(rd.length >= 4 ? rd.substring(0, 4) : '') ?? 0;
        if (yr > 0 && y > 0 && (y - yr).abs() > 1) continue;
        d = await _tmdbGet('$kind/${m['id']}', append);
        if (d != null) break;
      }
    }
  }
  if (d == null) return null;

  String s(dynamic v) => v == null ? '' : '$v'.trim();
  final credits = d['credits'];
  final cast = <String>[];
  final dirs = <String>[];
  if (credits is Map) {
    final cl = credits['cast'];
    if (cl is List) {
      for (final e in cl.take(12)) {
        if (e is Map && s(e['name']).isNotEmpty) cast.add(s(e['name']));
      }
    }
    final cr = credits['crew'];
    if (cr is List && !isTv) {
      for (final e in cr) {
        if (e is Map && e['job'] == 'Director' && s(e['name']).isNotEmpty) {
          dirs.add(s(e['name']));
        }
      }
    }
  }
  if (isTv) {
    final cb = d['created_by'];
    if (cb is List) {
      for (final e in cb) {
        if (e is Map && s(e['name']).isNotEmpty) dirs.add(s(e['name']));
      }
    }
  }
  var trailer = '';
  final vids = d['videos'];
  final vr = vids is Map ? vids['results'] : null;
  if (vr is List) {
    Map? best;
    for (final v in vr) {
      if (v is! Map || v['site'] != 'YouTube') continue;
      if (v['type'] == 'Trailer') {
        if (best == null || v['iso_639_1'] == (isEn ? 'en' : 'tr')) best = v;
        if (v['iso_639_1'] == (isEn ? 'en' : 'tr')) break;
      }
    }
    best ??= vr.firstWhere((v) => v is Map && v['site'] == 'YouTube',
        orElse: () => null) as Map?;
    if (best != null) trailer = s(best['key']);
  }
  final genres = <String>[];
  final gl = d['genres'];
  if (gl is List) {
    for (final g in gl.take(4)) {
      if (g is Map && s(g['name']).isNotEmpty) genres.add(s(g['name']));
    }
  }
  var rt = '';
  if (!isTv) {
    final r = int.tryParse(s(d['runtime'])) ?? 0;
    if (r > 0) rt = '$r min';
  } else {
    final e = d['episode_run_time'];
    if (e is List && e.isNotEmpty) rt = '${e.first} min';
  }
  final dt = s(d[isTv ? 'first_air_date' : 'release_date']);
  final pp = s(d['poster_path']);
  final bp = s(d['backdrop_path']);
  final va = double.tryParse(s(d['vote_average'])) ?? 0;
  final votes = int.tryParse(s(d['vote_count'])) ?? 0;
  return CmMeta(
    id: base?.id ?? '',
    name: s(d[isTv ? 'name' : 'title']),
    year: dt.length >= 4 ? dt.substring(0, 4) : '',
    poster: pp.isEmpty ? '' : 'https://image.tmdb.org/t/p/w500$pp',
    background: bp.isEmpty ? '' : 'https://image.tmdb.org/t/p/w1280$bp',
    rating: (votes >= 20 && va > 0 && va < 10) ? va : 0,
    desc: s(d['overview']),
    turkish: s(d['original_language']) == 'tr',
    runtime: rt,
    genres: genres,
    cast: cast,
    director: dirs.take(3).toList(),
    trailer: trailer,
    full: true,
  );
}

// Panel (Xtream) bilgisinden CmMeta (Türkçe açıklama genelde buradan gelir).
CmMeta? _panelAsMeta(Map<String, dynamic> p) {
  if (p.isEmpty) return null;
  String bd() {
    final b = p['backdrop_path'];
    final v = b is List ? (b.isEmpty ? '' : '${b.first}') : (b == null ? '' : '$b');
    return v.startsWith('http') ? v : '';
  }

  List<String> split(String v) => [
        for (final e in v.split(RegExp(r'\s*,\s*')))
          if (e.trim().isNotEmpty) e.trim()
      ];
  final rt = _ms(p, ['duration', 'episode_run_time']);
  return CmMeta(
    desc: _ms(p, ['plot', 'description']),
    background: bd(),
    poster: _ms(p, ['movie_image', 'cover_big', 'cover']),
    rating: _rateFromInfo(p),
    runtime: RegExp(r'^\d+$').hasMatch(rt) ? '$rt min' : '',
    genres: split(_ms(p, ['genre'])).take(4).toList(),
    cast: split(_ms(p, ['cast', 'actors'])).take(12).toList(),
    director: split(_ms(p, ['director'])).take(3).toList(),
    trailer: _ms(p, ['youtube_trailer']),
    full: true,
  );
}

// Tam kayıt: oyuncu, yönetmen, fragman, tam açıklama.
// Öncelik: TMDB (tr) > panel > Cinemeta; her alan sırayla boşluk doldurulur.
// Not: Türkçe açıklama için TMDB/panel, afiş-puan-arka plan için Cinemeta güçlüdür;
// bu yüzden açıklama ve kişi listeleri Türkçe kaynaktan, görseller/puan en iyi bulunandan gelir.
// [partial]: tam sonuç beklenirken eldeki Türkçe açıklamayı hemen gösterir (önbelleğe yazılmaz).
Future<CmMeta?> cmFull(Channel c, {void Function(CmMeta)? partial}) async {
  if (c.kind == Kind.live) return null;
  final key = '${_metaKey(c)}|${isEn ? 'en' : 'tr'}';
  final hit = _cmFullCache[key];
  if (hit != null) return hit;
  return _cmFullPending.putIfAbsent(key, () async {
    // Cinemeta ve panel aynı anda istenir (önceden sırayla bekleniyordu).
    final cineF = () async {
      CmMeta? cm;
      try {
        final lite = await cmLite(c, high: true);
        cm = lite;
        if (lite != null && lite.id.isNotEmpty && !lite.full) {
          final f = await _cmMetaById(_cmType(c), lite.id);
          if (f != null) cm = f.fillFrom(lite);
        }
      } catch (_) {}
      return cm;
    }();
    Map<String, dynamic> panel = {};
    try {
      panel = await _panelInfo(c, high: true);
    } catch (_) {}
    final pm = _panelAsMeta(panel);
    if (!isEn && pm != null && pm.desc.isNotEmpty) partial?.call(pm);
    CmMeta? tm;
    // Panel TMDB kimliği verdiyse Cinemeta'yı beklemeden sor.
    if (RegExp(r'^\d+$').hasMatch(_ms(panel, ['tmdb_id', 'tmdb']))) {
      try {
        tm = await _tmdbFind(c, null, panel);
      } catch (_) {}
      final t = tm;
      if (t != null) partial?.call(pm == null ? t : t.fillFrom(pm));
    }
    final cm = await cineF;
    if (tm == null) {
      try {
        tm = await _tmdbFind(c, cm, panel);
      } catch (_) {}
    }
    CmMeta? out;
    // Türkçe: TMDB > panel > Cinemeta. İngilizce: TMDB(en) > Cinemeta(en) > panel.
    for (final x in (isEn ? [tm, cm, pm] : [tm, pm, cm])) {
      if (x == null) continue;
      out = out == null ? x : out.fillFrom(x);
    }
    // Cinemeta IMDb puanı varsa TMDB puanına tercih edilir.
    if (out != null && cm != null && cm.rating > 0) {
      out = CmMeta(
        id: out.id, name: out.name, year: out.year, poster: out.poster,
        background: out.background, rating: cm.rating, desc: out.desc,
        runtime: out.runtime, genres: out.genres, cast: out.cast,
        director: out.director, trailer: out.trailer, full: true,
        turkish: out.turkish,
      );
    }
    if (!isEn && out != null) {
      final d = (tm?.desc.isNotEmpty ?? false) ? tm!.desc : trOnly(pm?.desc ?? '');
      out = CmMeta(
        id: out.id, name: out.name, year: out.year, poster: out.poster,
        background: out.background, rating: out.rating, desc: d,
        runtime: out.runtime, genres: out.genres, cast: out.cast,
        director: out.director, trailer: out.trailer, full: true,
        turkish: out.turkish,
      );
    }
    if (out != null) _cmFullCache[key] = out;
    return out ?? cm;
  }).whenComplete(() {
    _cmFullPending.remove(key);
  });
}

// ---- Açıklama dili ------------------------------------------------------------
// Açıklama TMDB'den (tr-TR) gelir. Arayüz Türkçeyken İngilizce metin gösterilmez.
bool _looksEnglish(String s) {
  int n(String words) =>
      RegExp('\\b($words)\\b', caseSensitive: false).allMatches(s).length;
  final en = n('the|and|of|his|her|their|with|who|is|are|when|from|after|into');
  final tr = n('bir|ve|için|ile|bu|olan|olarak|sonra');
  return en > 0 && en > tr;
}

String trOnly(String s) => !isEn && _looksEnglish(s) ? '' : s;

// Addaki "ALTYZL", "SUB" gibi etiketler aramayı bozar.
String _noTags(String s) => s
    .replaceAll(RegExp(r'\b(ALTYZL|ALTYAZILI|TR[- ]?SUB|SUB|TR[- ]?DUBLAJ|DUBLAJ)\b'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
