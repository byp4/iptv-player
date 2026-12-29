part of 'main.dart';

// ---- Film / dizi bilgisi: TEK KAYNAK = Cinemeta (cinemeta.dart) ---------------
// Eski IMDb sayfası, Wikidata, TMDB ve Vikipedi kaynakları kaldırıldı.
// Bu dosya yalnızca: (1) panelin (Xtream) kendi bilgisi, (2) puan/açıklama için
// Cinemeta'ya köprü olan eski işlev adlarını içerir (afiş, detay ve yapay zekâ
// ekranları aynı adlarla çağırmaya devam eder).

const String _metaUA =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/120.0 Mobile Safari/537.36';

String _metaKey(Channel c) {
  final sp = _splitTitle(c.name);
  return '${c.kind == Kind.series ? 's' : 'm'}|${_normT(sp[0])}|${sp[1]}';
}

// Kullanıcının şu an açtığı detay sayfasındaki film/dizi.
String? _focusKey;
void metaUnfocus(Channel c) {
  if (_isFocus(c)) _focusKey = null;
}

void metaFocus(Channel c) {
  _focusKey = c.kind == Kind.live ? null : _metaKey(c);
}

bool _isFocus(Channel c) => c.kind != Kind.live && _focusKey == _metaKey(c);

// Detay sayfasında meta araması bitti mi?
final Set<String> _metaDoneKeys = {};

// ---- Panel bilgisi (Xtream / Xtream biçimli M3U linki): puan tek istekte -----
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
  final key = _itemKey(c);
  final hit = _panelCache[key];
  if (hit != null) return Future.value(hit);
  return _panelPending.putIfAbsent(key, () async {
    // Önce disk: aynı film için uygulama yeniden açılınca tekrar istek atılmaz.
    final saved = await _panelDiskRead(key);
    if (saved != null) {
      _panelCache[key] = saved;
      return saved;
    }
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
        } else if (a.type == 'm3u' && c.url.startsWith('mseries://')) {
          info = await _m3uSeriesInfo(a, c);
        }
      } else {
        final ref = _xtreamRef(a, c);
        if (ref != null) info = await XtreamApi(ref.acc).vodInfo(ref.id);
      }
      if (_panelCache.length > 1500) _panelCache.remove(_panelCache.keys.first);
      _panelCache[key] = info;
      if (info.isNotEmpty) _panelDiskWrite(key, info); // beklenmez
      return info;
    } finally {
      if (!high) _panelSem.release();
    }
  }).whenComplete(() {
    _panelPending.remove(key);
  });
}

// ---- Panel bilgisi disk önbelleği (7 gün) ------------------------------------
const Duration _panelTtl = Duration(days: 7);
Future<Directory?>? _panelDirF;
int _panelTmp = 0;

Future<Directory?> _panelDir() => _panelDirF ??= () async {
      try {
        final base = await getApplicationSupportDirectory();
        final d = Directory('${base.path}/panel_info');
        await d.create(recursive: true);
        _panelDiskPrune(d); // beklenmez
        return d;
      } catch (_) {
        return null;
      }
    }();

// Süresi geçen kayıtlar oturumda bir kez silinir.
Future<void> _panelDiskPrune(Directory d) async {
  try {
    final limit = DateTime.now().subtract(_panelTtl);
    await for (final e in d.list()) {
      if (e is File && (await e.lastModified()).isBefore(limit)) {
        await e.delete();
      }
    }
  } catch (_) {}
}

Future<File?> _panelFile(String key) async {
  final d = await _panelDir();
  return d == null ? null : File('${d.path}/${md5.convert(utf8.encode(key))}.json');
}

Future<Map<String, dynamic>?> _panelDiskRead(String key) async {
  try {
    final f = await _panelFile(key);
    if (f == null || !await f.exists()) return null;
    if (DateTime.now().difference(await f.lastModified()) > _panelTtl) return null;
    final j = jsonDecode(await f.readAsString());
    return j is Map && j.isNotEmpty ? j.cast<String, dynamic>() : null;
  } catch (_) {
    return null;
  }
}

Future<void> _panelDiskWrite(String key, Map<String, dynamic> info) async {
  try {
    final f = await _panelFile(key);
    if (f == null) return;
    final tmp = File('${f.path}.${_panelTmp++}.tmp');
    await tmp.writeAsString(jsonEncode(info));
    await tmp.rename(f.path);
  } catch (_) {}
}

// ---- Odaklanınca önden yükleme ------------------------------------------------
// Büyük görsel yalnızca diske iner (belleğe açılmaz; zayıf kutular için).
void _prefetchHero(String url) {
  if (url.startsWith('http')) DiskImageCache.prefetch(url);
}

Future<void> prefetchDetail(Channel c, {required bool Function() alive}) async {
  if (c.kind == Kind.live || app.active == null) return;
  try {
    final info = await _panelInfo(c, high: true);
    if (!alive()) return;
    final bd = _ms(info, ['backdrop_path']);
    _prefetchHero(bd.startsWith('http')
        ? bd
        : _ms(info, ['movie_image', 'cover_big', 'cover']));
    // TMDB/Cinemeta araması birkaç istek yapar: yalnızca odak bir süre kalırsa.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!alive()) return;
    final m = await cmFull(c);
    if (m != null && alive()) _prefetchHero(m.background);
  } catch (_) {}
}

double _rateFromInfo(Map<String, dynamic> m) {
  var v = _numOf(_ms(m, ['rating']));
  if (v <= 0) {
    final f = _numOf(_ms(m, ['rating_5based']));
    if (f > 0) v = f * 2;
  }
  return (v > 0 && v < 10) ? v : 0; // 10.0 = panel yer tutucusu
}

// ---- Puan (Cinemeta) -------------------------------------------------------------
// Önbellekteki puan (ağ isteği yapmaz). 0 = bilinmiyor.
// Önce Cinemeta'nın IMDb puanı; bulunamazsa listedeki / panelin puanı (10.0 = yer tutucu).
double ratingCached(Channel c) {
  if (c.kind == Kind.live) return 0;
  final m = cmCached(c);
  if (m != null && m.rating > 0) return m.rating;
  if (c.rating > 0 && c.rating < 10) return c.rating;
  final p = _panelRate[_itemKey(c)];
  return (p != null && p > 0) ? p : 0;
}

// bg: afiş kartından gelen arka plan isteği (kart ekrandan çıkarsa iptal olur).
Future<double> ratingFor(Channel c,
    {bool imdb = true, bool bg = false, bool Function()? alive}) async {
  if (c.kind == Kind.live) return 0;
  if (cmCached(c) != null) return ratingCached(c);
  if (!imdb) return ratingCached(c);
  final m = await cmLite(c, alive: alive, high: !bg);
  if (m != null && m.rating > 0) return m.rating;
  return ratingCached(c);
}

Future<double> ratingQuick(Channel c) => ratingFor(c, bg: true);

// Kategoriye girer girmez ilk afişlerin Cinemeta kaydını arka planda önceden ister.
void prefetchRatings(List<Channel> items, {int count = 36}) {
  var n = 0;
  for (final c in items) {
    if (n >= count) break;
    if (c.kind == Kind.live) continue;
    if (cmKnown(c)) continue;
    n++;
    cmLite(c).catchError((_) => null);
  }
}

// ---- Eksik film/dizi bilgisini Cinemeta ile tamamlama -----------------------------
// Afiş, arka plan, puan, tür, oyuncu, yönetmen, süre ve fragman Cinemeta'dan gelir.
// Açıklama cmFull sırasına (TMDB tr > panel > Cinemeta) göre belirlenir; liste ekranıyla aynıdır.
Future<Map<String, dynamic>> withExtraInfo(
    Channel c, Map<String, dynamic> info) async {
  if (c.kind == Kind.live) return info;
  final m = await cmFull(c);
  return m == null ? info : _mergeMeta(info, m);
}

Map<String, dynamic> _mergeMeta(Map<String, dynamic> info, CmMeta m) {
  final out = <String, dynamic>{...info};
  var changed = false;
  void put(String key, String v, {bool force = false}) {
    if (v.isEmpty) return;
    if (!force && _ms(out, [key]).isNotEmpty) return;
    out[key] = v;
    changed = true;
  }

  put('movie_image', cmPoster(m.poster, 'large'), force: true);
  put('cover_big', cmPoster(m.poster, 'large'), force: true);
  put('backdrop_path', m.background, force: true);
  if (m.rating > 0) put('rating', m.rating.toStringAsFixed(1), force: true);
  put('genre', m.genres.join(', '), force: true);
  put('cast', m.cast.join(', '), force: true);
  put('director', m.director.join(', '), force: true);
  // Liste ekranıyla aynı açıklama (TMDB tr > panel > Cinemeta) gösterilsin diye zorla.
  put('plot', m.desc, force: true);
  put('duration', m.runtimeMinutes);
  put('youtube_trailer', m.trailer, force: true);
  return changed ? out : info;
}
