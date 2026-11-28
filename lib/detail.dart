part of 'main.dart';

Future<void> openUrl(String url) async {
  try {
    await AndroidIntent(action: 'action_view', data: url).launch();
  } catch (_) {}
}

Future<void> openTrailer(String code, String title) {
  if (code.isEmpty) {
    return openUrl(
        'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('$title fragman')}');
  }
  return openUrl(code.startsWith('http')
      ? code
      : 'https://www.youtube.com/watch?v=$code');
}

String _ms(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v == null) continue;
    final s = v is List ? (v.isEmpty ? '' : '${v.first}') : '$v';
    if (s.trim().isNotEmpty && s != 'null') return s.trim();
  }
  return '';
}

// ---- Tanıtım bilgisi ------------------------------------------------------------
// Açıklama ve tür, panelin verdiği haliyle gösterilir (çeviri / harici servis yok).
// Ekran panel bilgisiyle anında açılır.

// Oyuncu/yönetmen fotoğrafı: Wikipedia özet servisinden (anahtar gerekmez).
// Aynı isim için sonuç önbelleğe alınır. Yalnızca açıklaması bir sinema/müzik
// mesleği içeren sayfalar kabul edilir (yanlış kişi çıkmasın diye).
final Map<String, Future<String?>> _castCache = {};

Future<String?> castPhoto(String name) =>
    _castCache.putIfAbsent(name, () => _castPhotoFetch(name));

Future<String?> _castPhotoFetch(String name) async {
  const roles = [
    'actor', 'actress', 'director', 'filmmaker', 'producer', 'screenwriter',
    'singer', 'comedian', 'musician', 'presenter', 'model', 'voice',
    'oyuncu', 'yönetmen', 'senarist', 'yapımcı', 'şarkıcı', 'sunucu',
    'komedyen', 'müzisyen', 'manken', 'dublaj',
  ];
  final t = name.trim().replaceAll(' ', '_');
  if (t.isEmpty) return null;
  for (final lang in const ['en', 'tr']) {
    try {
      final res = await http.get(
        Uri.parse(
            'https://$lang.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(t)}'),
        headers: {'User-Agent': 'AkincilarIPTV/1.0 (iptv player)'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) continue;
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is! Map || j['type'] == 'disambiguation') continue;
      final desc = '${j['description'] ?? ''}'.toLowerCase();
      if (!roles.any(desc.contains)) continue;
      final th = j['thumbnail'];
      if (th is Map && '${th['source']}'.startsWith('http')) {
        return '${th['source']}';
      }
    } catch (_) {}
  }
  return null;
}

class _CastAvatar extends StatelessWidget {
  final String name;
  const _CastAvatar(this.name);
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: castPhoto(name),
      builder: (context, snap) {
        final u = snap.data;
        return CircleAvatar(
          radius: 40,
          backgroundColor: const Color(0xFF26262E),
          backgroundImage: u == null ? null : NetworkImage(u),
          child: u == null
              ? const Icon(Icons.person_outline, size: 40, color: Colors.white54)
              : null,
        );
      },
    );
  }
}


// ------------------------------------------------------------ ortak parçalar

String _fmtDate(String raw) {
  final t = raw.trim();
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(t);
  if (m == null) return t;
  const tr = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
  const en = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final mo = int.tryParse(m.group(2)!) ?? 0;
  if (mo < 1 || mo > 12) return t;
  return '${int.parse(m.group(3)!)} ${(isEn ? en : tr)[mo - 1]} ${m.group(1)}';
}

String _fmtDur(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  int mins;
  final hms = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(t);
  if (hms != null) {
    mins = int.parse(hms.group(1)!) * 60 + int.parse(hms.group(2)!);
  } else {
    final n = int.tryParse(t);
    if (n == null) return t;
    mins = n;
  }
  if (mins <= 0) return '';
  return mins >= 60 ? '${mins ~/ 60}h ${mins % 60}m' : '${mins}m';
}

String _fmtRate(String raw) {
  final d = double.tryParse(raw.replaceAll(',', '.'));
  if (d == null || d <= 0) return '';
  final s = d.toStringAsFixed(1);
  return isEn ? s : s.replaceAll('.', ',');
}

Widget _heading(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
      child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
    );

// Görsel çözülünce yumuşakça belirir (ani 'pat' diye çıkmaz).
Widget _fadeFrame(BuildContext c, Widget child, int? frame, bool sync) {
  if (sync) return child;
  return AnimatedOpacity(
    opacity: frame == null ? 0 : 1,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOut,
    child: child,
  );
}

// Üst görseli (arka plan, yoksa afiş) ekran açılmadan belleğe alır: görsel hazır
// olunca tek seferde, atlama olmadan gösterilir.
Future<void> _preloadHero(
    BuildContext context, Map<String, dynamic> info, Channel item) async {
  try {
    final bd = _ms(info, ['backdrop_path']);
    final pImg = _ms(info, ['movie_image', 'cover_big', 'cover']);
    final String? poster = pImg.startsWith('http') ? pImg : item.logo;
    final ImageProvider? p = bd.startsWith('http')
        ? ResizeImage(NetworkImage(bd), width: 900)
        : (poster != null && poster.startsWith('http')
            ? ResizeImage(NetworkImage(poster), width: 320)
            : null);
    if (p == null || !context.mounted) return;
    await precacheImage(p, context, onError: (_, __) {})
        .timeout(const Duration(seconds: 3));
  } catch (_) {}
}

// Üstteki geniş görsel (arka plan görseli; yoksa bulanık afiş + afiş), geri tuşu, başlık.
// [ready] false iken sade koyu zemin gösterilir; bilgi gelince görsel bir kez belirir.
class _DHero extends StatelessWidget {
  final Channel item;
  final Map<String, dynamic> info;
  final bool ready;
  const _DHero({required this.item, required this.info, required this.ready});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final land = size.width > size.height;
    final heroH = land ? size.height * 0.5 : size.width * 0.9;
    final top = MediaQuery.of(context).padding.top;
    final bd = _ms(info, ['backdrop_path']);
    final pImg = _ms(info, ['movie_image', 'cover_big', 'cover']);
    final String? poster = pImg.startsWith('http') ? pImg : item.logo;

    Widget posterBg() {
      if (poster == null) return const ColoredBox(color: Color(0xFF14141A));
      return Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter:
                ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.clamp),
            child: Image.network(poster,
                fit: BoxFit.cover,
                cacheWidth: 320,
                frameBuilder: _fadeFrame,
                errorBuilder: (_, __, ___) => const SizedBox()),
          ),
          Align(
            alignment: land ? const Alignment(0.7, -0.4) : const Alignment(0, -0.5),
            child: FractionallySizedBox(
              heightFactor: 0.72,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.network(poster,
                        fit: BoxFit.cover,
                        cacheWidth: 320,
                        frameBuilder: _fadeFrame,
                        errorBuilder: (_, __, ___) =>
                            const ColoredBox(color: Color(0xFF1B1B25)))),
              ),
            ),
          ),
        ],
      );
    }

    return SizedBox(
      height: heroH,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              layoutBuilder: (cur, prev) => Stack(
                fit: StackFit.expand,
                children: [...prev, if (cur != null) cur],
              ),
              child: !ready
                  // Bilgi gelene kadar yalnızca sade zemin (bulanık afiş/ikinci görsel yok).
                  ? const ColoredBox(
                      key: ValueKey('wait'), color: Color(0xFF14141A))
                  : bd.startsWith('http')
                      ? Image.network(bd,
                          key: ValueKey('bd$bd'),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          cacheWidth: 900,
                          frameBuilder: _fadeFrame,
                          errorBuilder: (_, __, ___) => posterBg())
                      : KeyedSubtree(
                          key: ValueKey('p${poster ?? ''}'), child: posterBg()),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.45, 1.0],
                colors: [Color(0x55000000), Color(0x00000000), Color(0xFF0B0B10)],
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            child: IconButton(
              style: IconButton.styleFrom(
                  backgroundColor: const Color(0x66000000),
                  minimumSize: const Size(44, 44)),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 12,
            child: Text(item.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: land ? 26 : 30,
                    fontWeight: FontWeight.w800,
                    shadows: const [Shadow(blurRadius: 12, color: Colors.black87)])),
          ),
        ],
      ),
    );
  }
}



// Detay sayfası açılınca yaş bilgisini (panel/Wikidata) arar; bulunca sayfa yenilenir.
extension _AgeKick on State {
  void ageKick(Channel it) {
    // Detay sayfası açılınca (kullanıcı filme tıkladı) yaş + simgeler + puan çekilir.
    void refresh() {
      // ignore: invalid_use_of_protected_member
      if (mounted) setState(() {});
    }

    // Yalnızca kullanıcının tıkladığı film için istek atılır; önceki filmlerden
    // kalan bekleyen istekler bu noktada iptal olur, bunun istekleri sıra beklemez.
    metaFocus(it);

    Future<void> run() => Future.wait(<Future<dynamic>>[
          ageFor(it).then((_) => refresh()),
          descFor(it).then((_) => refresh()),
          if (it.rating <= 0) ratingFor(it).then((_) => refresh()),
        ]);

    run().whenComplete(() async {
      _metaDoneKeys.add(_metaKey(it)); // yükleniyor göstergesi kalkar
      refresh();
      // Geçici ağ hatasında sonuç kaydedilmediği için bir kez sessizce yeniden denenir;
      // "bulunamadı" diye kaydedilenler önbellekten anında döner (ek istek yok).
      if (ageCached(it).isEmpty && mounted) {
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) await run();
      }
    });
  }
}

// Detay sayfası: panel bilgisi > önbellek/ad. Bulunursa önbelleğe de yazar (afişler kullansın).
String _detailAge(Channel it, Map<String, dynamic> info) {
  final a = _ageFromInfo(info);
  if (a.isNotEmpty) {
    if (_ageCache[_ageKey(it)] != a) _ageStore(it, a);
    return a;
  }
  final v = ageCached(it);
  // Tahmin ("Genel" vb.) gösterilmez: bilgi gelene kadar boş, bulunamazsa da boş.
  return v.startsWith('~') ? '' : v;
}

// Yaş bilgisi hâlâ aranıyor mu? (rozet yerinde küçük yükleniyor göstergesi için)
bool _detailAgeLoading(Channel it, String age) =>
    age.isEmpty && !_metaDoneKeys.contains(_metaKey(it));

// ---- Yaş sınırı (PG-13, TV-MA, 16+ ...) ----------------------------------------
// Önce panelin verdiği alan (mpaa_rating / age / certification), yoksa
// ad veya kategori içindeki "18+" gibi işaretler. Sonuç önbelleğe alınır ve
// telefona kaydedilir; afişlerde yalnızca ekrana gelen kartlar için istenir.
final Map<String, String> _ageCache = {}; // anahtar -> yaş ('' = bilgi yok)
final Map<String, Future<String>> _agePending = {};
bool _ageLoaded = false;
bool _ageDirty = false;
int _ageRunning = 0;
final List<Completer<void>> _ageWaiters = [];

// ---- Türkiye sınıflandırması: Genel / 6+ / 10+ / 13+ / 16+ / 18+ ----------------
// ABD (G, PG, PG-13, R, TV-MA ...), FSK ve düz yaş değerleri Türkiye
// işaretlerine çevrilir. Zaten Türkiye biçimindeyse aynen döner (idempotent).
String trAge(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  final low = t.toLowerCase();
  if (low == 'genel' || low == 'genel izleyici') return 'Genel';
  final up = t.toUpperCase();
  switch (up) {
    case 'ALL':
    case 'G':
    case 'TV-G':
    case 'TV-Y':
      return 'Genel';
    case 'TV-Y7':
      return '6+';
    case 'PG':
    case 'TV-PG':
      return '10+';
    case 'PG-13':
      return '13+';
    case 'TV-14':
      return '13+';
    case 'R':
      return '16+';
    case 'NC-17':
    case 'TV-MA':
      return '18+';
  }
  final m = RegExp(r'^\+?(\d{1,2})[A\+]?$').firstMatch(up);
  if (m != null) {
    final n = int.parse(m.group(1)!);
    if (n <= 0) return 'Genel';
    if (n <= 6) return '6+';
    if (n <= 10) return '10+';
    if (n <= 13) return '13+';
    if (n <= 16) return '16+';
    return '18+';
  }
  return '';
}

String _normAge(String raw) {
  var t = raw.trim();
  if (t.isEmpty) return '';
  final low = t.toLowerCase();
  const none = ['0', 'nr', 'n/a', 'na', 'null', 'unrated', 'not rated', 'none', '-', 'ur'];
  if (none.contains(low)) return '';
  if (t.length > 10) return ''; // cümle gibi bir şey geldiyse gösterme
  return trAge(t);
}

String _ageFromInfo(Map<String, dynamic> m) {
  for (final k in const [
    'mpaa_rating', 'mpaa', 'certification', 'age_rating', 'age',
    'content_rating', 'contentRating', 'parental_rating', 'rated',
  ]) {
    final v = _normAge(_ms(m, [k]));
    if (v.isNotEmpty) return v;
  }
  return '';
}

String _ageFromTitle(Channel c) {
  final re = RegExp(
      r'(?:^|[\s\[\(\|])(?:\+\s?(7|10|12|13|14|15|16|17|18|21)|(7|10|12|13|14|15|16|17|18|21)\s?\+)(?=$|[\s\]\)\|])');
  for (final s in [c.name, c.group]) {
    final m = re.firstMatch(s);
    if (m != null) return trAge('${m.group(1) ?? m.group(2)}');
  }
  return '';
}

String _ageKey(Channel c) => '${app.active?.id ?? ''}|${c.url}';

Future<void> _ageLoad() async {
  if (_ageLoaded) return;
  _ageLoaded = true;
  try {
    final p = await SharedPreferences.getInstance();
    final j = jsonDecode(p.getString('age_cache_v6') ?? '{}');
    if (j is Map) {
      j.forEach((k, v) => _ageCache.putIfAbsent('$k', () => '$v'));
    }
  } catch (_) {}
}

void _ageSave() {
  if (_ageDirty) return;
  _ageDirty = true;
  Timer(const Duration(seconds: 5), () async {
    _ageDirty = false;
    try {
      final p = await SharedPreferences.getInstance();
      var m = _ageCache;
      if (m.length > 6000) {
        m = Map.fromEntries(m.entries.skip(m.length - 6000));
      }
      await p.setString('age_cache_v6', jsonEncode(m));
    } catch (_) {}
  });
}

void _ageStore(Channel c, String age) {
  _ageCache[_ageKey(c)] = age;
  _ageSave();
}

// Önbellekteki / addan çıkarılabilen yaş (ağ isteği yapmaz).
String ageCached(Channel c) {
  final v = _ageCache[_ageKey(c)];
  if (v != null && v.isNotEmpty) return v;
  return _ageFromTitle(c);
}

Future<void> _ageSlot() async {
  if (_ageRunning < 3) {
    _ageRunning++;
    return;
  }
  final w = Completer<void>();
  _ageWaiters.add(w);
  await w.future;
}

void _ageRelease() {
  if (_ageWaiters.isNotEmpty) {
    _ageWaiters.removeAt(0).complete();
  } else {
    _ageRunning--;
  }
}

// Afiş kartları için: yaş sınırını getirir. Sıra: önbellek > addaki işaret >
// panel (Xtream) > Wikidata (anahtarsız, M3U için de çalışır). Bilgi yoksa ''.
Future<String> ageFor(Channel c) {
  if (c.kind == Kind.live) return Future.value('');
  final key = _ageKey(c);
  return _agePending.putIfAbsent(key, () async {
    await _ageLoad();
    final hit = _ageCache[key];
    if (hit != null) return hit.isNotEmpty ? hit : _ageFromTitle(c);
    final t = _ageFromTitle(c);
    if (t.isNotEmpty) return t;
    final a = app.active;
    var age = '';
    var failed = false;
    final prio = _isFocus(c);
    if (!prio) await _ageSlot();
    if (!prio && _isStale(c)) {
      _ageRelease(); // kullanıcı başka filme geçti: istek atma, kaydetme
      return '';
    }
    try {
      // 1) Panelin kendi bilgisi (yalnızca Xtream / Xtream biçimli link)
      if (a != null) {
        try {
          age = _ageFromInfo(await _panelInfo(c, high: true)); // puanla ortak, tek istek
        } catch (_) {
          failed = true;
        }
      }
      // 2) Panelde yoksa: IMDb sayfası (M3U için de çalışır, anahtarsız)
      if (age.isEmpty) {
        final m = await _metaOf(c);
        age = m.age.startsWith('~') ? '' : m.age; // tahmin kullanılmaz
        if (m.failed) failed = true;
      }
      // 3) Hâlâ yoksa: Wikidata (API anahtarı gerekmez)
      if (age.isEmpty) {
        try {
          age = await _wikidataAge(c);
        } catch (_) {
          failed = true;
        }
      }
    } finally {
      if (!prio) _ageRelease();
    }
    // Geçici hata varsa boş sonuç kaydedilmez; bir dahaki sefere tekrar denenir.
    if (!age.startsWith('~') && (age.isNotEmpty || !failed)) _ageStore(c, age);
    return age;
  }).whenComplete(() {
    _agePending.remove(key); // blok gövde: Future döndürmesin (kendini beklemesin)
  });
}

// ---- Wikidata'dan yaş sınırı (anahtarsız) ---------------------------------------
// Film/dizi adı temizlenir, Wikidata'da aranır; adı birebir tutan kayıtlardan
// "MPAA film rating" (P1657) veya "FSK" (P1981) değeri okunur. Eşleşme emin
// değilse hiçbir şey gösterilmez (yanlış yaş yazmaktansa boş bırakır).
final Map<String, String> _wdLabel = {};

List<String> _splitTitle(String raw) {
  var t = raw.split(' • ').first;
  final ym = RegExp(r'(?<!\d)((?:19|20)\d{2})(?!\d)').allMatches(t).toList();
  var year = ym.isEmpty ? '' : ym.last.group(1)!;
  t = t.replaceAll(RegExp(r'\[[^\]]*\]|\([^)]*\)|\{[^}]*\}'), ' ');
  t = t.replaceFirst(RegExp(r'^\s*\|?\s*[A-Z]{2,3}\s*\|?\s*[:\-–]\s+'), '');
  t = t.replaceAll(RegExp(r'\bS\d{1,2}\s?[EB]\d{1,3}\b.*$', caseSensitive: false), ' ');
  t = t.replaceAll(RegExp(r'\b\d{1,2}\.?\s?(sezon|season)\b.*$', caseSensitive: false), ' ');
  t = t.replaceAll(
      RegExp(
          r'\b(4k|uhd|fhd|hd|1080p|720p|2160p|web-?dl|blu-?ray|bdrip|x26[45]|hevc|dublaj\w*|t[üu]rk[çc]e|altyaz[ıi]l[ıi]|dual|multi)\b',
          caseSensitive: false),
      ' ');
  t = t.replaceAll(RegExp(r'[_\.]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final tail = RegExp(r'\s+((?:19|20)\d{2})$').firstMatch(t);
  if (tail != null && t.length > tail.group(0)!.length) {
    year = tail.group(1)!;
    t = t.substring(0, tail.start).trim();
  }
  t = t.replaceFirst(RegExp(r'[\s\-–:|]+$'), '');
  return [t, year];
}

String _normT(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

Future<Map<String, dynamic>> _wdGet(Map<String, String> q) async {
  final u = Uri.https('www.wikidata.org', '/w/api.php',
      {...q, 'format': 'json', 'origin': '*'});
  final r = await http.get(u, headers: {
    'User-Agent': 'AkincilarIPTV/1.0 (iptv player)'
  }).timeout(const Duration(seconds: 10));
  if (r.statusCode != 200) throw Exception('wikidata ${r.statusCode}');
  final j = jsonDecode(utf8.decode(r.bodyBytes));
  return j is Map ? j.cast<String, dynamic>() : <String, dynamic>{};
}

List<String> _wdClaimIds(Map ent, String prop) {
  final claims = ent['claims'];
  if (claims is! Map) return const [];
  final l = claims[prop];
  if (l is! List) return const [];
  final out = <String>[];
  for (final c in l) {
    try {
      final v = c['mainsnak']['datavalue']['value'];
      if (v is Map && v['id'] != null) out.add('${v['id']}');
    } catch (_) {}
  }
  return out;
}

String _ageFromRatingLabel(String label) {
  final up = label.toUpperCase();
  final fsk = RegExp(r'FSK\D*(\d{1,2})').firstMatch(up);
  if (fsk != null) return trAge(fsk.group(1)!);
  final m = RegExp(r'\b(NC-17|TV-MA|TV-14|TV-PG|TV-Y7|TV-Y|TV-G|PG-13|PG|G|R)\b')
      .firstMatch(up);
  return m == null ? '' : trAge(m.group(1)!);
}

Future<String> _wikidataAge(Channel c) async {
  final sp = _splitTitle(c.name);
  final title = sp[0], year = sp[1];
  if (title.length < 2) return '';
  final want = _normT(title);
  if (want.isEmpty) return '';
  final cands = <String, String>{}; // Q-kimliği -> açıklama
  for (final lang in const ['tr', 'en']) {
    final j = await _wdGet({
      'action': 'wbsearchentities',
      'search': title,
      'language': lang,
      'uselang': lang,
      'type': 'item',
      'limit': '8',
    });
    final l = j['search'];
    if (l is! List) continue;
    for (final e in l) {
      if (e is! Map) continue;
      final m = e['match'];
      final names = [
        '${e['label'] ?? ''}',
        if (m is Map) '${m['text'] ?? ''}',
      ];
      if (names.any((n) => _normT(n) == want)) {
        cands.putIfAbsent('${e['id']}', () => '${e['description'] ?? ''}'.toLowerCase());
      }
    }
  }
  if (cands.isEmpty) return '';
  final isSeries = c.kind == Kind.series;
  final ids = cands.keys.toList();
  int score(String id) {
    final d = cands[id] ?? '';
    var sc = 0;
    if (year.isNotEmpty && d.contains(year)) sc += 2;
    final looksSeries = d.contains('series') || d.contains('dizi');
    if (isSeries == looksSeries) sc += 1;
    return sc;
  }

  ids.sort((a, b) => score(b).compareTo(score(a)));
  final ents = await _wdGet({
    'action': 'wbgetentities',
    'ids': ids.take(8).join('|'),
    'props': 'claims',
  });
  final emap = ents['entities'];
  if (emap is! Map) return '';
  for (final id in ids) {
    final ent = emap[id];
    if (ent is! Map) continue;
    final r = [..._wdClaimIds(ent, 'P1657'), ..._wdClaimIds(ent, 'P1981')];
    for (final rid in r) {
      var label = _wdLabel[rid];
      if (label == null) {
        final lj = await _wdGet({
          'action': 'wbgetentities',
          'ids': rid,
          'props': 'labels',
          'languages': 'en',
        });
        try {
          label = '${lj['entities'][rid]['labels']['en']['value']}';
        } catch (_) {
          label = '';
        }
        _wdLabel[rid] = label;
      }
      final age = _ageFromRatingLabel(label);
      if (age.isNotEmpty) return age;
    }
  }
  return '';
}

// Türkiye işaretine benzer yuvarlak yaş rozeti (afiş ve detay için).
Widget ageBadge(String age, {double size = 11, bool dark = true}) {
  final est = age.startsWith('~'); // tahmin: soluk çerçeve
  final raw = est ? age.substring(1) : age;
  final a = raw == '?' ? '?' : trAge(raw);
  if (a.isEmpty) return const SizedBox.shrink();
  final d = size * 2.3;
  final genel = a == 'Genel';
  return Container(
    width: genel ? null : d,
    height: d,
    alignment: Alignment.center,
    padding: genel ? EdgeInsets.symmetric(horizontal: size * 0.6) : null,
    decoration: BoxDecoration(
      color: dark ? const Color(0xE6000000) : const Color(0x33000000),
      shape: genel ? BoxShape.rectangle : BoxShape.circle,
      borderRadius: genel ? BorderRadius.circular(d / 2) : null,
      border: Border.all(color: est ? Colors.white54 : Colors.white, width: 1.6),
    ),
    child: fm.Text(a,
        style: TextStyle(
            fontSize: genel ? size * 0.85 : size,
            fontWeight: FontWeight.w800,
            height: 1.0,
            color: est ? Colors.white70 : Colors.white)),
  );
}

// "Film | 10 Tem 2025 | 1h 35m | [IMDb 5,9]"
Widget _dMeta(String type, String date, String dur, String rating,
    [String age = '', String desc = '', bool ageLoading = false]) {
  final parts = <Widget>[];
  void add(Widget w) {
    if (parts.isNotEmpty) {
      parts.add(const Padding(
        padding: EdgeInsets.symmetric(horizontal: 9),
        child: Text('|', style: TextStyle(color: Colors.white24, fontSize: 16)),
      ));
    }
    parts.add(w);
  }

  const st = TextStyle(fontSize: 15, color: Colors.white70);
  add(Text(type, style: st));
  if (date.isNotEmpty) add(Text(date, style: st));
  if (dur.isNotEmpty) add(Text(dur, style: st));
  if (rating.isNotEmpty) {
    add(Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF5C518),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('IMDb',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black)),
          const SizedBox(width: 5),
          fm.Text(rating,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black)),
        ],
      ),
    ));
  }
  if (age.isEmpty && ageLoading) {
    add(const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white38),
    ));
  }
  if (age.isNotEmpty || desc.isNotEmpty) {
    add(metaLogTap(Row(mainAxisSize: MainAxisSize.min, children: [
      if (age.isNotEmpty)
        Padding(
          padding: EdgeInsets.only(right: desc.isNotEmpty ? 6 : 0),
          child: ageBadge(age, size: 13, dark: false),
        ),
      descBadges(desc, size: 13),
    ])));
  }
  return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: parts);
}

// Açıklama: 3 satır, dokununca tamamı açılır.
class _DPlot extends StatefulWidget {
  final String text;
  const _DPlot(this.text);
  @override
  State<_DPlot> createState() => _DPlotState();
}

class _DPlotState extends State<_DPlot> {
  bool _more = false;
  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _more = !_more),
      child: Text(widget.text,
          maxLines: _more ? 40 : 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, height: 1.4, color: Colors.white)),
    );
  }
}

// Aksiyon düğmesi (Oynat / Fragman / İzleme Listesi / Favori ...)
class _DChip extends StatefulWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  final bool autofocus;
  final Color? iconColor;
  const _DChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.autofocus = false,
    this.iconColor,
  });
  @override
  State<_DChip> createState() => _DChipState();
}

class _DChipState extends State<_DChip> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final p = widget.primary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: p ? Colors.white : const Color(0xFF1C1C22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _f ? (p ? const Color(0xFF2B8CFF) : Colors.white) : Colors.transparent,
          width: 2.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          borderRadius: BorderRadius.circular(18),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon,
                    size: 22,
                    color: p ? Colors.black : (widget.iconColor ?? Colors.white)),
                const SizedBox(width: 8),
                Text(widget.label,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p ? Colors.black : Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// "Kaldığın yerden devam et" kaydını siler (bir film ya da bir dizinin tüm bölümleri).
void _clearResume(BuildContext context, {String? url, String? series}) {
  if (url != null) app.clearProgress(url);
  if (series != null) {
    final urls = [
      for (final e in app.watchProgress)
        if (e['k'] == Kind.series.index && e['g'] == series) '${e['u']}'
    ];
    for (final u in urls) {
      app.clearProgress(u);
    }
  }
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Kaldığın yer silindi')));
}

Widget _dChips(List<Widget> chips) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          for (int i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            chips[i],
          ],
        ],
      ),
    );

Widget _favChip(Channel it) => ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final fav = app.isFav(it.url);
        return _DChip(
          label: 'Favori',
          icon: fav ? Icons.favorite : Icons.favorite_border,
          iconColor: fav ? Colors.redAccent : null,
          onTap: () => app.toggleFav(it.url),
        );
      },
    );

Widget _trailerChip(Map<String, dynamic> info, Channel it) => _DChip(
      label: 'Fragman',
      icon: Icons.movie_creation_outlined,
      onTap: () => openTrailer(_ms(info, ['youtube_trailer']), it.name),
    );

Widget _genreLine(String genre) => genre.isEmpty
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(genre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Colors.white54)),
      );

// Oyuncular (fotoğraflar Wikipedia'dan; yoksa kişi simgesi)
Widget _cast(String cast, String director) {
  final names = <List<String>>[
    if (director.isNotEmpty) [director, 'Yönetmen'],
    for (final n in cast.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).take(14))
      [n, ''],
  ];
  if (names.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Oyuncular'),
      SizedBox(
        height: 140,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final n in names)
              SizedBox(
                width: 104,
                child: Column(
                  children: [
                    _CastAvatar(n[0]),
                    const SizedBox(height: 8),
                    Text(n[0],
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w500)),
                    if (n[1].isNotEmpty)
                      Text(n[1],
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white38)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

// Benzer içerikler: aynı kategoriden, bu içeriğe göre sabit sıralı seçim.
Widget _similarSection(BuildContext context, Channel it) {
  final pool = app.inGroup(it.kind, groupOf(it));
  if (pool.length < 2) return const SizedBox.shrink();
  final out = <Channel>[];
  final start = stableHash(it.name) % pool.length;
  for (int k = 0; k < pool.length && out.length < 14; k++) {
    final c = pool[(start + k) % pool.length];
    if (c.url == it.url || c.logo == null) continue;
    out.add(c);
  }
  if (out.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Benzer İçerikler'),
      SizedBox(
        height: 215,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: out.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, i) => SizedBox(
            width: 120,
            child: PosterCard(item: out[i], onTap: () => openItem(context, out, i)),
          ),
        ),
      ),
    ],
  );
}

// ------------------------------------------------------------------- FİLM

class _XRef {
  final Account acc;
  final String id;
  const _XRef(this.acc, this.id);
}

_XRef? _xtreamRef(Account a, Channel it) {
  if (a.type == 'xtream') return it.id.isEmpty ? null : _XRef(a, it.id);
  if (a.type != 'm3u') return null;
  final m = RegExp(
          r'^(https?://[^/]+)/movie/([^/]+)/([^/]+)/(\d+)(?:\.[A-Za-z0-9]+)?(?:\?.*)?$')
      .firstMatch(it.url.trim());
  if (m == null) return null;
  return _XRef(
      Account(
        id: a.id,
        name: a.name,
        type: 'xtream',
        server: m.group(1)!,
        user: Uri.decodeComponent(m.group(2)!),
        pass: Uri.decodeComponent(m.group(3)!),
      ),
      m.group(4)!);
}


class MovieDetailPage extends StatefulWidget {
  final Channel item;
  const MovieDetailPage({super.key, required this.item});
  @override
  State<MovieDetailPage> createState() => _MovieDetailPageState();
}

class _MovieDetailPageState extends State<MovieDetailPage> {
  Map<String, dynamic> _info = {};
  bool _busy = false;
  // Bilgi + üst görsel hazır olana kadar sade zemin; sonra her şey bir kerede belirir.
  bool _ready = false;
  Timer? _readyT;

  void _markReady() {
    if (!mounted || _ready) return;
    setState(() => _ready = true);
  }

  @override
  void initState() {
    super.initState();
    _readyT = Timer(const Duration(seconds: 4), _markReady); // sunucu yavaşsa takılma
    _fetch();
    ageKick(widget.item);
  }

  @override
  void dispose() {
    metaUnfocus(widget.item);
    _readyT?.cancel();
    super.dispose();
  }

  Future<void> _fetch() async {
    final a = app.active;
    // Xtream hesabında kanalın kimliği hazır; M3U linki Xtream biçimindeyse
    // (…/movie/kullanıcı/şifre/ID.mp4) kimlik ve giriş bilgisi linkten alınır.
    final ref = a == null ? null : _xtreamRef(a, widget.item);
    if (ref == null) {
      _markReady();
      _extra();
      return;
    }
    setState(() => _busy = true);
    try {
      // Yaş/puan araması da aynı paneli kullanır: tek ortak istek (ikinci kez atılmaz).
      final i = await _panelInfo(widget.item, high: true);
      if (mounted) setState(() => _info = i);
      if (mounted) await _preloadHero(context, _info, widget.item);

    } catch (_) {}
    if (mounted) setState(() => _busy = false);
    _markReady();
    _extra();
  }

  // Panel açıklama/oyuncu/yönetmen/tür vermediyse IMDb tabanlı kaynaktan tamamla.
  void _extra() {
    withExtraInfo(widget.item, _info).then((m) {
      if (mounted && !identical(m, _info)) setState(() => _info = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    var rating = _ms(_info, ['rating']);
    if ((rating.isEmpty || rating == '0') && ratingCached(it) > 0) {
      rating = ratingCached(it).toStringAsFixed(1);
    }
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _DHero(item: it, info: _info, ready: _ready),
            AnimatedOpacity(
              opacity: _ready ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  // Konu, hemen altında tarih / süre / IMDb satırı, sonra tür.
                  _DPlot(_ms(_info, ['plot', 'description'])),
                  const SizedBox(height: 4),
                  _dMeta(
                    'Film',
                    _fmtDate(_ms(_info, ['releasedate', 'release_date', 'year'])),
                    _fmtDur(_ms(_info, ['duration', 'episode_run_time'])),
                    _fmtRate(rating),
                    _detailAge(it, _info),
                    descCached(it),
                    _detailAgeLoading(it, _detailAge(it, _info)),
                  ),
                  _genreLine(_ms(_info, ['genre'])),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) {
                      final resume = app.resumeOf(it.url) != null;
                      return _dChips([
                        // Kayıt varsa sadece "Devam et" gösterilir (Oynat gereksiz).
                        if (resume)
                          _DChip(
                            label: 'Devam et',
                            icon: Icons.play_circle_outline,
                            primary: true,
                            autofocus: true,
                            onTap: () => openChannel(context, [it], 0),
                          )
                        else
                          _DChip(
                            label: 'Oynat',
                            icon: Icons.play_arrow,
                            primary: true,
                            autofocus: true,
                            onTap: () => openChannel(context, [it], 0),
                          ),
                        _trailerChip(_info, it),
                        _myListBtn(it),
                        _favChip(it),
                        if (resume)
                          _DChip(
                            label: 'Sıfırla',
                            icon: Icons.restart_alt,
                            onTap: () => _clearResume(context, url: it.url),
                          ),
                      ]);
                    },
                  ),
                  _cast(_ms(_info, ['cast', 'actors']), _ms(_info, ['director'])),
                  _similarSection(context, it),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- DİZİ

class _ResumeTarget {
  final List<Channel> list;
  final int index;
  const _ResumeTarget(this.list, this.index);
}

class _EpMeta {
  final String season;
  final String num;
  final String title;
  final String desc;
  final String date;
  final String rating;
  const _EpMeta({
    required this.season,
    required this.num,
    this.title = '',
    this.desc = '',
    this.date = '',
    this.rating = '',
  });
}

class _DSeason extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DSeason(
      {required this.label, required this.selected, required this.onTap});
  @override
  State<_DSeason> createState() => _DSeasonState();
}

class _DSeasonState extends State<_DSeason> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: widget.selected ? const Color(0xFF34343B) : const Color(0xFF1A1A1F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: _f ? Colors.white : Colors.transparent, width: 2.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            child: Text(widget.label,
                style: TextStyle(
                    fontSize: 16,
                    color: widget.selected ? Colors.white : Colors.white54)),
          ),
        ),
      ),
    );
  }
}

Widget _epPill(String t,
    {Color? bg, Color? border, IconData? icon, Color color = Colors.white}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      border: border == null ? null : Border.all(color: border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        fm.Text(t, style: TextStyle(fontSize: 12, color: color)),
      ],
    ),
  );
}

// Bölüm kartı: görsel + S1·E01 / tarih / puan etiketleri + başlık + özet
class _EpCard extends StatefulWidget {
  final Channel ch;
  final _EpMeta meta;
  final double width;
  final VoidCallback onTap;
  const _EpCard(
      {super.key,
      required this.ch,
      required this.meta,
      required this.width,
      required this.onTap});
  @override
  State<_EpCard> createState() => _EpCardState();
}

class _EpCardState extends State<_EpCard> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final m = widget.meta;
    final logo = widget.ch.logo;
    final num = m.num.padLeft(2, '0');
    final date = _fmtDate(m.date);
    final rate = _fmtRate(m.rating);
    final title = m.title.isNotEmpty ? m.title : 'Bölüm ${m.num}';
    return SizedBox(
      width: widget.width,
      height: widget.width * 0.56,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: _f ? Colors.white : Colors.transparent, width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xFF1B1B25)),
              if (logo != null)
                Image.network(logo,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.3, 1.0],
                    colors: [Color(0x00000000), Color(0xEE000000)],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                top: 10,
                child: Row(
                  children: [
                    _epPill('S${m.season} · E$num',
                        border: Colors.white38, color: Colors.white70),
                    if (date.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Flexible(
                          child: _epPill(date,
                              bg: const Color(0x66000000),
                              color: Colors.white70)),
                    ],
                    const Spacer(),
                    if (rate.isNotEmpty)
                      _epPill(rate,
                          bg: const Color(0xFF5B3FA0),
                          icon: Icons.star,
                          color: Colors.white),
                  ],
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    if (m.desc.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(m.desc,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.3,
                                color: Colors.white70)),
                      ),
                  ],
                ),
              ),
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onFocusChange: (v) => setState(() => _f = v),
                    onTap: widget.onTap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// M3U dizileri için panelin dizi listesi (bir kez indirilir, ad eşleştirmede kullanılır).
final Map<String, Future<List<dynamic>>> _xSeriesCache = {};

String _normTitle(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'\(\d{4}\)'), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

class SeriesDetailPage extends StatefulWidget {
  final Channel item;
  const SeriesDetailPage({super.key, required this.item});
  @override
  State<SeriesDetailPage> createState() => _SeriesDetailPageState();
}

class _SeriesDetailPageState extends State<SeriesDetailPage> {
  Map<String, dynamic> _info = {};
  final Map<String, List<Channel>> _eps = {};
  final Map<String, _EpMeta> _meta = {}; // bölüm adresi -> ayrıntılar
  String? _season;
  bool _busy = false;
  String? _err;
  bool _ready = false;
  Timer? _readyT;

  void _markReady() {
    if (!mounted || _ready) return;
    setState(() => _ready = true);
  }

  @override
  void initState() {
    super.initState();
    _readyT = Timer(const Duration(seconds: 4), _markReady);
    _fetch();
    ageKick(widget.item);
  }

  @override
  void dispose() {
    metaUnfocus(widget.item);
    _readyT?.cancel();
    super.dispose();
  }

  // M3U / düz listeden gruplanmış diziler: bölümler bellekte hazır.
  void _loadLocal() {
    final src = app.mSeriesEps[widget.item.url] ?? const <Channel>[];
    final map = <String, List<Channel>>{};
    for (final c in src) {
      final e = parseEpisodeName(c.name);
      final season = '${e?.season ?? 1}';
      final num = e?.episode ?? ((map[season]?.length ?? 0) + 1);
      final etitle = e?.title ?? '';
      final title = etitle.isEmpty ? '' : ' • $etitle';
      _meta[c.url] = _EpMeta(season: season, num: '$num', title: etitle);
      (map[season] ??= <Channel>[]).add(Channel(
        'S$season B$num$title',
        c.url,
        c.logo ?? widget.item.logo,
        widget.item.name,
        Kind.series,
        id: c.id,
      ));
    }
    final keys = map.keys.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    setState(() {
      _eps
        ..clear()
        ..addAll(map);
      _season = keys.isEmpty ? null : keys.first;
      if (keys.isEmpty) _err = 'Bölüm bulunamadı';
    });
  }

  // M3U'da dizinin numarası yok: link Xtream biçimindeyse (…/series/kullanıcı/şifre/…)
  // panelin dizi listesinde ad eşleştirip konu, oyuncu, puan bilgisini alır.
  Future<void> _loadLocalInfo() async {
    final a = app.active;
    if (a == null || a.type != 'm3u') return;
    final eps = app.mSeriesEps[widget.item.url];
    if (eps == null || eps.isEmpty) return;
    final m = RegExp(r'^(https?://[^/]+)/series/([^/]+)/([^/]+)/\d+')
        .firstMatch(eps.first.url.trim());
    if (m == null) return;
    final acc = Account(
      id: a.id,
      name: a.name,
      type: 'xtream',
      server: m.group(1)!,
      user: Uri.decodeComponent(m.group(2)!),
      pass: Uri.decodeComponent(m.group(3)!),
    );
    if (mounted) setState(() => _busy = true);
    final key = '${acc.baseUrl}|${acc.user}';
    try {
      final list = await (_xSeriesCache[key] ??= XtreamApi(acc)
          .json('get_series')
          .then((j) => j is List ? j : <dynamic>[]));
      final target = _normTitle(widget.item.name);
      String? sid;
      var best = 1 << 30;
      if (target.isNotEmpty) {
        for (final e in list) {
          if (e is! Map) continue;
          final n = _normTitle('${e['name'] ?? ''}');
          if (n.isEmpty) continue;
          int score;
          if (n == target) {
            score = 0;
          } else if (n.length >= 5 &&
              target.length >= 5 &&
              (n.contains(target) || target.contains(n))) {
            score = (n.length - target.length).abs() + 1;
          } else {
            continue;
          }
          if (score < best) {
            best = score;
            sid = '${e['series_id']}';
          }
        }
      }
      if (sid != null) {
        final j = await XtreamApi(acc).seriesInfo(sid);
        final info = j['info'];
        if (mounted && info is Map) {
          final li = info.cast<String, dynamic>();
          if (mounted) setState(() => _info = li);

        }
      }
    } catch (_) {
      _xSeriesCache.remove(key);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _fetch() async {
    try {
      await _fetchInner();
      if (mounted) await _preloadHero(context, _info, widget.item);
    } catch (_) {}
    _markReady();
    withExtraInfo(widget.item, _info).then((m) {
      if (mounted && !identical(m, _info)) setState(() => _info = m);
    });
  }

  Future<void> _fetchInner() async {
    if (widget.item.url.startsWith('mseries://')) {
      _loadLocal();
      await _loadLocalInfo();
      return;
    }
    final a = app.active;
    if (a == null || a.type != 'xtream') return;
    setState(() => _busy = true);
    try {
      final j = await XtreamApi(a).seriesInfo(widget.item.id);
      final info = j['info'];
      final eps = j['episodes'];
      final map = <String, List<Channel>>{};
      if (eps is Map) {
        eps.forEach((season, list) {
          if (list is! List) return;
          final l = <Channel>[];
          for (final e in list) {
            if (e is! Map) continue;
            final id = '${e['id']}';
            final ext = '${e['container_extension'] ?? 'mp4'}';
            final ei = e['info'] is Map ? (e['info'] as Map).cast<String, dynamic>() : <String, dynamic>{};
            final img = _ms(ei, ['movie_image']);
            final url = '${a.baseUrl}/series/${a.user.trim()}/${a.pass.trim()}/$id.$ext';
            final num = '${e['episode_num'] ?? l.length + 1}';
            final etitle = '${e['title'] ?? ''}';
            _meta[url] = _EpMeta(
              season: '$season',
              num: num,
              title: etitle,
              desc: _ms(ei, ['plot']),
              date: _ms(ei, ['releasedate', 'release_date', 'air_date']),
              rating: _ms(ei, ['rating']),
            );
            l.add(Channel(
              'S$season B$num • $etitle',
              url,
              img.startsWith('http') ? img : widget.item.logo,
              widget.item.name,
              Kind.series,
              id: id,
            ));
          }
          if (l.isNotEmpty) map['$season'] = l;
        });
      }
      Map<String, dynamic>? locInfo;
      if (info is Map) {
        locInfo = info.cast<String, dynamic>();

      }
      if (mounted) {
        setState(() {
          if (locInfo != null) _info = locInfo;
          _eps
            ..clear()
            ..addAll(map);
          final keys = _eps.keys.toList()
            ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
          _season = keys.isEmpty ? null : keys.first;
          if (keys.isEmpty) _err = 'Bölüm bulunamadı';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  // En son yarım bırakılan bölüm (sezon listesi + sırası); yoksa null.
  _ResumeTarget? _resumeTarget() {
    for (final e in app.watchProgress) {
      if (e['k'] != Kind.series.index) continue;
      final u = '${e['u']}';
      if (app.resumeOf(u) == null) continue;
      for (final l in _eps.values) {
        final i = l.indexWhere((c) => c.url == u);
        if (i >= 0) return _ResumeTarget(l, i);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    var rating = _ms(_info, ['rating']);
    if ((rating.isEmpty || rating == '0') && ratingCached(it) > 0) {
      rating = ratingCached(it).toStringAsFixed(1);
    }
    final seasons = _eps.keys.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    final list = _season == null ? <Channel>[] : (_eps[_season] ?? <Channel>[]);
    final size = MediaQuery.of(context).size;
    final cardW = size.width > size.height
        ? (size.width * 0.36).clamp(260.0, 420.0).toDouble()
        : size.width * 0.78;
    final firstNum = list.isEmpty ? '1' : (_meta[list.first.url]?.num ?? '1');
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _DHero(item: it, info: _info, ready: _ready),
            AnimatedOpacity(
              opacity: _ready ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  // Konu, hemen altında tarih / süre / IMDb satırı, sonra tür.
                  _DPlot(_ms(_info, ['plot', 'description'])),
                  const SizedBox(height: 4),
                  _dMeta(
                    'Dizi',
                    _fmtDate(_ms(_info, ['releaseDate', 'releasedate', 'release_date'])),
                    _fmtDur(_ms(_info, ['episode_run_time', 'duration'])),
                    _fmtRate(rating),
                    _detailAge(it, _info),
                    descCached(it),
                    _detailAgeLoading(it, _detailAge(it, _info)),
                  ),
                  _genreLine(_ms(_info, ['genre'])),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) {
                      final target = _resumeTarget();
                      return _dChips([
                        // Kayıt varsa sadece "Devam et" gösterilir (Başla gereksiz).
                        if (target != null)
                          _DChip(
                            label:
                                'Devam et ${(target.list[target.index].name.split(' • ').first).replaceAll(' ', '')}',
                            icon: Icons.play_circle_outline,
                            primary: true,
                            autofocus: true,
                            onTap: () =>
                                openChannel(context, target.list, target.index),
                          )
                        else
                          _DChip(
                            label: 'Başla S${_season ?? '1'}B$firstNum',
                            icon: Icons.play_arrow,
                            primary: true,
                            autofocus: true,
                            onTap: () {
                              if (list.isNotEmpty) openChannel(context, list, 0);
                            },
                          ),
                        _trailerChip(_info, it),
                        _myListBtn(it),
                        _favChip(it),
                        if (target != null)
                          _DChip(
                            label: 'Sıfırla',
                            icon: Icons.restart_alt,
                            onTap: () => _clearResume(context, series: it.name),
                          ),
                      ]);
                    },
                  ),
                  _cast(_ms(_info, ['cast']), _ms(_info, ['director'])),
                  if (_err != null && !_busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(_err!,
                          style: const TextStyle(color: Colors.redAccent)),
                    ),
                  if (seasons.isNotEmpty) ...[
                    _heading('Sezonlar'),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          for (final s in seasons)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: _DSeason(
                                label: 'Sezon $s',
                                selected: s == _season,
                                onTap: () => setState(() => _season = s),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _heading('Bölümler'),
                    SizedBox(
                      height: cardW * 0.56 + 8,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, i) => _EpCard(
                          key: ValueKey(list[i].url),
                          ch: list[i],
                          meta: _meta[list[i].url] ??
                              _EpMeta(season: _season ?? '1', num: '${i + 1}'),
                          width: cardW,
                          onTap: () => openChannel(context, list, i),
                        ),
                      ),
                    ),
                  ],
                  _similarSection(context, it),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}
