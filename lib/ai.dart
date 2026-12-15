part of 'main.dart';

// Varsayılan model: "-latest" takma adı Google tarafında hep güncel modele işaret eder.
// Model adı bulunamazsa (404) sırayla aşağıdaki yedekler denenir.
// Günlük yapay zeka sorgu hakkı: ücretsiz 5, Premium 15.
int get aiDailyLimit => lic.premium ? 15 : 5;

const String kGeminiModel = 'gemini-flash-latest';
const List<String> kGeminiFallbacks = [
  'gemini-flash-latest',
  'gemini-2.5-flash',
  'gemini-2.0-flash',
  'gemini-flash-lite-latest',
];

/// Kullanıcının kendi girdiği anahtar varsa o (bu durumda Gemini'ye doğrudan gidilir,
/// Worker/lisans sunucusu hiç devreye girmez). Yoksa boş döner: istek mevcut lisans
/// Worker'ı üzerinden (mac ile) gider, APK'ya gömülü sabit bir anahtar artık YOK.
String geminiKey() => app.s('gemini_key').trim();

class _Msg {
  final bool user;
  final String text;
  final List<Channel> results;
  final Map<String, double> ratings; // url -> IMDB puanı (öneri sonuçlarında)
  // Sonuç varsa ilk karta kumanda odağı verebilmek için.
  final FocusNode? firstNode;
  _Msg(this.user, this.text,
      [this.results = const [], this.ratings = const {}])
      : firstNode = results.isEmpty ? null : FocusNode();
}

Future<void> askGeminiKey(BuildContext context) async {
  final ctrl = TextEditingController(text: app.s('gemini_key'));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Gemini API anahtarı'),
      content: TextField(
        controller: ctrl,
        decoration: const InputDecoration(
            hintText: 'Anahtarı yapıştır',
            helperText: 'Yalnızca bu cihazda saklanır'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet')),
      ],
    ),
  );
  if (ok == true) await app.setS('gemini_key', ctrl.text.trim());
}

Future<void> showAiSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.82,
      child: const BlackGlassSurface(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        child: AiSheet(),
      ),
    ),
  );
}

class AiSheet extends StatefulWidget {
  const AiSheet({super.key});
  @override
  State<AiSheet> createState() => _AiSheetState();
}

class _AiSheetState extends State<AiSheet> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _busy = false;
  bool _needKey = false;
  final List<FocusNode> _nodes = [];

  @override
  void dispose() {
    for (final m in _msgs) {
      final n = m.firstNode;
      if (n != null && !_nodes.contains(n)) _nodes.add(n);
    }
    for (final n in _nodes) {
      n.dispose();
    }
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Sonuçlar gelince odağı ilk sonuç kartına taşır: kumandada aşağı basınca
  // yazı alanı yerine filmler seçilir.
  void _focusResults() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (int i = _msgs.length - 1; i >= 0; i--) {
        final n = _msgs[i].firstNode;
        if (n != null) {
          if (!_nodes.contains(n)) _nodes.add(n);
          n.requestFocus();
          break;
        }
      }
    });
  }

  static const _chips = <List<Object>>[
    ['Korku filmleri', Icons.movie_outlined, 'Korku filmleri öner'],
    ['Aksiyon', Icons.local_fire_department_outlined, 'Aksiyon filmleri öner'],
    ['Komedi', Icons.sentiment_satisfied_alt, 'Komedi filmleri öner'],
    ['Bilim kurgu', Icons.rocket_launch_outlined, 'Bilim kurgu filmleri öner'],
    ['Dizi öner', Icons.tv_outlined, 'Dizi öner'],
    ['Bugün spor', Icons.show_chart, 'Bugün spor yayını yapan kanalları göster'],
  ];

  String _today() {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  int get _used =>
      app.s('ai_day') == _today() ? (int.tryParse(app.s('ai_count')) ?? 0) : 0;

  Future<void> _bump() async {
    final u = _used + 1;
    await app.setS('ai_day', _today());
    await app.setS('ai_count', '$u');
  }

  void _down() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 200,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  // Gemini'ye tek istek atar. Model bulunamazsa (404) yedek modelleri dener.
  Future<Map<String, dynamic>> _gen(String sys, String q,
      {double temp = 0.6}) async {
    final key = geminiKey();
    final first = app.s('gemini_model', kGeminiModel).trim();
    final models = <String>[
      if (first.isNotEmpty) first,
      ...kGeminiFallbacks.where((m) => m != first),
    ];
    // "Düşünme" kapalı: bu basit işlerde yanıtı onlarca saniye geciktiriyordu.
    String mkBody(bool think) => jsonEncode({
          'system_instruction': {
            'parts': [
              {'text': sys}
            ]
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': q}
              ]
            }
          ],
          'generationConfig': {
            'responseMimeType': 'application/json',
            'temperature': temp,
            if (think) 'thinkingConfig': {'thinkingBudget': 0},
          },
        });
    // Kullanıcı kendi anahtarını girdiyse (key doluysa) doğrudan Gemini'ye gidilir. Yoksa
    // (çoğunluk) istek mevcut lisans Worker'ı üzerinden gider: gerçek anahtar APK'ya hiç
    // gömülmez, Worker zaten /license'ta gönderilen cihaz kimliğini (mac) kontrol eder.
    final base = Uri.parse(kLicenseApi); // .../license
    Future<http.Response> send(String model, bool think) => http
        .post(
          key.isNotEmpty
              ? Uri.parse(
                  'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent')
              : base.replace(
                  path: '/gemini/v1beta/models/$model:generateContent',
                  queryParameters: {'mac': lic.mac}),
          headers: {
            'Content-Type': 'application/json',
            if (key.isNotEmpty) 'x-goog-api-key': key,
          },
          body: mkBody(think),
        )
        .timeout(const Duration(seconds: 12));
    Object? lastErr;
    for (final model in models) {
      http.Response? res0;
      // Geçici sunucu hatalarında (503 vb.) aynı modeli 1 kez daha dene.
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          res0 = await send(model, true);
          // Model "thinkingConfig" desteklemiyorsa (400) onsuz tekrar dene.
          if (res0.statusCode == 400 &&
              utf8
                  .decode(res0.bodyBytes, allowMalformed: true)
                  .toLowerCase()
                  .contains('think')) {
            res0 = await send(model, false);
          }
        } on TimeoutException {
          // Bu model yanıt vermedi: sıradaki modeli dene.
          lastErr = Exception('Zaman aşımı (model: $model)');
          res0 = null;
          break;
        } on SocketException catch (e) {
          throw Exception(
              'Gemini sunucusuna bağlanılamadı. İnternet bağlantını, VPN/DNS ayarını kontrol et. (${e.message})');
        }
        if (attempt == 0 && _transient(res0!.statusCode)) {
          await Future.delayed(const Duration(milliseconds: 1500));
          continue;
        }
        break;
      }
      if (res0 == null) continue;
      final res = res0;
      final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (res.statusCode != 200) {
        final m = j is Map && j['error'] is Map ? '${j['error']['message']}' : '';
        lastErr = Exception('${res.statusCode} $m (model: $model)');
        // Yoğunluk / geçici sunucu hatası: sıradaki yedek modeli dene.
        if (_transient(res.statusCode)) continue;
        // Yalnızca "model yok / desteklenmiyor" durumunda sıradaki modele geç.
        if (res.statusCode == 404 ||
            (res.statusCode == 400 &&
                m.toLowerCase().contains('model') &&
                !m.toLowerCase().contains('api key'))) {
          continue;
        }
        throw lastErr;
      }
      final parts = (j is Map && j['candidates'] is List && (j['candidates'] as List).isNotEmpty)
          ? (j['candidates'][0]['content']?['parts'] as List?)
          : null;
      if (parts == null || parts.isEmpty) {
        throw Exception('Yapay zekâdan boş yanıt geldi, tekrar dene.');
      }
      var text = parts
          .where((p) => p is Map && p['thought'] != true)
          .map((p) => '${p['text'] ?? ''}')
          .join()
          .trim();
      if (text.startsWith('```')) {
        text = text.replaceAll(RegExp(r'^```\w*\s*|\s*```$'), '');
      }
      // Çalışan yedek model bulunduysa bir dahaki sefere onu kullan.
      if (model != first) await app.setS('gemini_model', model);
      final i0 = text.indexOf('{');
      final i1 = text.lastIndexOf('}');
      if (i0 >= 0 && i1 > i0) text = text.substring(i0, i1 + 1);
      final r = jsonDecode(text);
      return r is Map ? r.cast<String, dynamic>() : <String, dynamic>{};
    }
    final t = '$lastErr';
    if (t.contains('Zaman aşımı')) {
      throw Exception(
          'Gemini yanıt vermedi (zaman aşımı). İnternet bağlantını ve VPN/DNS ayarını kontrol edip tekrar dene.');
    }
    throw lastErr ?? Exception('Gemini modeline ulaşılamadı');
  }

  bool _transient(int c) => c == 429 || c == 500 || c == 502 || c == 503 || c == 504;

  // Sık sorgular ("korku filmleri öner", "dizi öner", "bir daha öner", spor) Gemini'ye
  // sorulmadan yerelde çözülür: ilk bekleme tamamen kalkar. Anlaşılmazsa null döner.
  // Bilim kurgu ve fantastik tek kategori sayılır.
  static const _sciFi = <String>[
    'bilim kurgu', 'bilimkurgu', 'fantastik', 'fantezi',
    'sci-fi', 'scifi', 'sci fi', 'science fiction', 'fantasy',
  ];

  // Ayraçları (-, _, &, /, . vb.) boşluğa çevirir: "Bilim-Kurgu" == "bilim kurgu".
  static String _norm(String s) => foldTr(s)
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  // Terim; ayraçlı/ayraçsız ("bilimkurgu", "sci fi", "scifi") yazımların hepsini yakalar.
  static bool _hasTerm(String normText, String term) {
    final t = _norm(term);
    if (t.isEmpty) return false;
    if (normText.contains(t)) return true;
    final compactT = t.replaceAll(' ', '');
    return compactT.length >= 5 && normText.replaceAll(' ', '').contains(compactT);
  }

  Map<String, dynamic>? _localIntent(String q) {
    final f = foldTr(q);
    const again = ['tekrar', 'bir daha', 'baska', 'devam', 'daha fazla', 'yine', 'diger', 'sonraki', 'again', 'another', 'more', 'next', 'continue'];
    const recW = ['oner', 'tavsiye', 'izlemelik', 'oneri', 'recommend', 'suggest'];
    const genreMap = <String, List<String>>{
      'korku': ['korku', 'horror', 'gerilim', 'thriller'],
      'horror': ['korku', 'horror', 'gerilim', 'thriller'],
      'thriller': ['korku', 'horror', 'gerilim', 'thriller'],
      'action': ['aksiyon', 'action', 'macera', 'adventure'],
      'comedy': ['komedi', 'comedy'],
      'drama': ['dram', 'drama'],
      'romance': ['romantik', 'romance'],
      'animation': ['animasyon', 'animation', 'cocuk', 'family'],
      'documentary': ['belgesel', 'documentary'],
      'crime': ['suc', 'crime'],
      'mystery': ['gizem', 'mystery'],
      'aksiyon': ['aksiyon', 'action', 'macera', 'adventure'],
      'komedi': ['komedi', 'comedy'],
      'bilim kurgu': _sciFi,
      'dram': ['dram', 'drama'],
      'romantik': ['romantik', 'romance'],
      'animasyon': ['animasyon', 'animation', 'cocuk', 'family'],
      'belgesel': ['belgesel', 'documentary'],
      'fantastik': _sciFi,
      'bilimkurgu': _sciFi,
      'scifi': _sciFi,
      'sci-fi': _sciFi,
      'fantezi': _sciFi,
      'fantasy': _sciFi,
      'savas': ['savas', 'war'],
      'suc': ['suc', 'crime'],
      'gizem': ['gizem', 'mystery'],
      'western': ['western', 'vahsi bati'],
    };
    final hasRec = recW.any(f.contains);
    final isSeries = f.contains('dizi') || f.contains('series') || f.contains('tv show');
    final isMovie = f.contains('film') || f.contains('movie');
    final genres = <String>[];
    genreMap.forEach((k, v) {
      if (f.contains(foldTr(k))) genres.addAll(v);
    });
    // "bir daha öner", "başka", "devam": önceki türe devam
    if (_lastRecKey.isNotEmpty && genres.isEmpty && !isSeries && !isMovie && again.any(f.contains)) {
      return {'intent': 'recommend', 'again': true, 'genres': <String>[], 'kind': 'movie', 'reply': ''};
    }
    if (f.contains('spor') && !hasRec) {
      return {
        'intent': 'search',
        'kind': 'live',
        'keywords': ['bein sports', 's sport', 'tivibu spor', 'trt spor', 'a spor', 'lig tv', 'spor'],
        'reply': 'İşte spor kanalları:',
      };
    }
    if (hasRec && (isSeries || isMovie || genres.isNotEmpty)) {
      return {
        'intent': 'recommend',
        'again': false,
        'kind': isSeries ? 'series' : 'movie',
        'genres': genres,
        'reply': '',
      };
    }
    return null;
  }

  Future<Map<String, dynamic>> _ask(String q) {
    final replyLang = isEn ? 'İngilizce' : 'Türkçe';
    final sys =
        'Sen Akıncılar IPTV Player uygulamasının asistanısın. Kullanıcı canlı yayın, film veya dizi arıyor ya da öneri istiyor. '
        'Yalnızca JSON döndür: {"reply":"en fazla 2 kısa $replyLang cümle","kind":"live|movie|series|any",'
        '"intent":"search|recommend","again":false,"genres":["..."],"keywords":["..."]}. '
        'intent=recommend: kullanıcı bir tür/kategoriden film veya dizi ÖNERİSİ istiyor (ör. "korku filmleri öner", "komedi dizisi öner", "bir şey öner"). '
        'Bilim kurgu ve fantastik AYNI kategoridir: biri istenirse genres [\"bilim kurgu\",\"fantastik\",\"sci-fi\",\"fantasy\",\"science fiction\"] olsun. '
        'Bu durumda kind movie veya series olur, genres alanına o türün 2-6 adet kısa kategori adını yaz (Türkçe ve İngilizce, küçük harf; '
        'ör. korku için ["korku","horror","gerilim","thriller"]). Tür belirtmediyse genres boş liste olsun. '
        'again=true: kullanıcı yeni bir tür söylemeden sadece "bir daha öner", "başka", "devam", "daha fazla" gibi bir şey diyorsa. '
        'intent=search: belirli bir kanal, film adı veya canlı yayın arıyorsa; keywords alanına kanal, film veya dizi adlarında ya da kategori '
        'adlarında geçebilecek 4-10 kısa arama terimi yaz (Türkçe ve İngilizce, küçük harf). Spor için kanal adları (bein sports, s sport, '
        'tivibu spor, trt spor, a spor, lig tv) kullan. reply alanında puan veya film adı uydurma; sadece kısa bir giriş cümlesi yaz.';
    return _gen(sys, q);
  }

  // Aday film adları için IMDB puanlarını Gemini'den ister: dizin -> puan.
  Future<Map<int, double>> _imdbRatings(List<Channel> items) async {
    final sb = StringBuffer();
    for (int i = 0; i < items.length; i++) {
      sb.writeln('$i: ${items[i].name}');
    }
    const sys =
        'Sen bir film veritabanı yardımcısısın. Numaralı film/dizi adlarının IMDB puanını (0-10, bir ondalık) ver. '
        'Ad sonundaki yıl, kalite, dil ve kategori etiketlerini (HD, 4K, TR, DUBLAJ vb.) yok say. '
        'Emin değilsen puanı 0 yaz, uydurma. Yalnızca JSON döndür: {"r":[{"i":0,"imdb":7.8}]}';
    final r = await _gen(sys, sb.toString(), temp: 0.0);
    final out = <int, double>{};
    final l = r['r'];
    if (l is List) {
      for (final e in l) {
        if (e is! Map) continue;
        final i = int.tryParse('${e['i']}');
        final v = double.tryParse('${e['imdb']}');
        if (i != null && v != null && v > 0 && v <= 10) out[i] = v;
      }
    }
    return out;
  }

  // ---- Öneri oturumu: tür başına sıralı liste ve kaldığı yer
  final Map<String, List<Channel>> _recPool = {};
  final Map<String, Map<String, double>> _recRate = {};
  final Map<String, int> _recPos = {};
  String _lastRecKey = '';
  // Bu oturumda zaten önerilen filmler: aynı film bir daha önerilmez.
  final Set<String> _shownRec = {};

  Future<void> _recommend(Map<String, dynamic> r) async {
    final kind = '${r['kind']}' == 'series' ? Kind.series : Kind.movie;
    final genres = [
      for (final g in (r['genres'] is List ? r['genres'] as List : const []))
        foldTr('$g'.trim())
    ].where((g) => g.length >= 2).toSet().toList()
      ..sort();
    final again = r['again'] == true;
    final String key = (genres.isEmpty && again && _lastRecKey.isNotEmpty)
        ? _lastRecKey
        : '${kind.name}|${genres.join(',')}';
    _lastRecKey = key;

    if (!_recPool.containsKey(key)) {
      // "Düşünüyor…" yazısı çizilsin diye arayüze bir nefes ver.
      await Future.delayed(const Duration(milliseconds: 40));
      final kk = key.split('|');
      final k = kk[0] == 'series' ? Kind.series : Kind.movie;
      final gs = kk.length > 1 && kk[1].isNotEmpty ? kk[1].split(',') : <String>[];
      final byGroup = <Channel>[];
      final byName = <Channel>[];
      final seen = <String>{};
      // Ağır işi kanal başına değil, benzersiz kategori adı başına yap:
      // yüzbinlerce satırda regex/normalize arayüzü saniyelerce donduruyordu.
      final gmatch = <String, bool>{};
      final gTerms = [for (final t in gs) foldTr(t)];
      final hidden = <String, bool>{};
      bool groupOk(Channel c) {
        final g = groupOf(c);
        return gmatch.putIfAbsent(g, () => gs.any((t) => _hasTerm(_norm(g), t)));
      }

      for (final c in app.channels) {
        if (c.kind != k) continue;
        if (gs.isEmpty) {
          if (app.groupHidden(c)) continue;
          if (seen.add(foldedName(c))) byGroup.add(c);
          continue;
        }
        if (groupOk(c)) {
          final hg = hidden.putIfAbsent(groupOf(c), () => app.groupHidden(c));
          if (hg) continue;
          if (seen.add(foldedName(c))) byGroup.add(c);
        }
      }
      // Kategori adından bulunamadıysa film adından ara (nadir; yalnızca o zaman).
      if (byGroup.isEmpty && gs.isNotEmpty) {
        for (final c in app.channels) {
          if (c.kind != k || app.groupHidden(c)) continue;
          final n = foldedName(c);
          if (gTerms.any((t) => t.length >= 3 && n.contains(t))) {
            if (seen.add(n)) byName.add(c);
          }
        }
      }
      var cand = byGroup.isNotEmpty ? byGroup : byName;
      // Aday havuzu: sağlayıcı/önbellek puanı yüksek olanlar, eşitse yeni eklenenler (en çok 36).
      cand.sort((a, b) {
        final d = ratingCached(b).compareTo(ratingCached(a));
        return d != 0 ? d : b.added.compareTo(a.added);
      });
      cand = cand.take(36).toList();
      final rate = <String, double>{};
      if (cand.isNotEmpty) {
        for (final c in cand) {
          final v = ratingCached(c);
          if (v > 0 && v < 10) rate[c.url] = v;
        }
        // Puanı olmayanlardan yalnızca ilk 15'i için hızlı IMDb isteği; en çok 3 sn beklenir.
        final need = [
          for (final c in cand)
            if (!rate.containsKey(c.url)) c
        ].take(15).toList();
        if (need.isNotEmpty) {
          final fs = <Future<void>>[
            for (final c in need)
              ratingQuick(c).then((v) {
                if (v > 0 && v < 10) rate[c.url] = v;
              }).catchError((_) {}),
          ];
          await Future.wait(fs)
              .timeout(const Duration(seconds: 3), onTimeout: () => <void>[]);
        }
        cand.sort((a, b) => (rate[b.url] ?? 0).compareTo(rate[a.url] ?? 0));
      }
      _recPool[key] = cand;
      _recRate[key] = rate;
      _recPos[key] = 0;
    }

    final pool = _recPool[key]!;
    final rate = _recRate[key]!;
    final label = kind == Kind.series ? 'dizi' : 'film';
    if (pool.isEmpty) {
      if (mounted) {
        setState(() => _msgs.add(_Msg(false,
            'Seçili listede bu türe uygun $label bulamadım. Başka bir tür dene.')));
      }
      return;
    }
    // Daha önce gösterilenleri atla (tür anahtarı değişse bile tekrar etmez).
    final fresh = pool.where((c) => !_shownRec.contains(c.url)).toList();
    final pos = pool.length - fresh.length; // bu listeden gösterilen sayısı
    final page = fresh.take(3).toList();
    if (page.isEmpty) {
      for (final c in pool) {
        _shownRec.remove(c.url);
      }
      _recPos[key] = 0;
      if (mounted) {
        setState(() => _msgs.add(_Msg(false,
            'Bu türdeki tüm önerileri gösterdim. Tekrar "öner" dersen en yüksek puanlıdan yeniden başlarım.')));
      }
      return;
    }
    for (final c in page) {
      _shownRec.add(c.url);
    }
    _recPos[key] = pos + page.length;
    final head = '${r['reply'] ?? ''}'.trim();
    final intro = pos == 0
        ? '${head.isEmpty ? 'İşte bu listeden önerilerim' : head}\n(IMDB puanına göre yüksekten düşüğe)'
        : 'Sıradaki 3 öneri (IMDB puanına göre):';
    if (mounted) {
      setState(() => _msgs.add(_Msg(false, intro, page, {
            for (final c in page)
              if (rate[c.url] != null) c.url: rate[c.url]!
          })));
    }
  }

  List<Channel> _search(String kind, List<String> kw) {
    final ks = [for (final k in kw) foldTr(k)].where((k) => k.length >= 2).toList();
    if (ks.isEmpty) return [];
    final Kind? want = kind == 'live'
        ? Kind.live
        : (kind == 'movie' ? Kind.movie : (kind == 'series' ? Kind.series : null));
    final scored = <MapEntry<Channel, int>>[];
    for (final c in app.channels) {
      if (want != null && c.kind != want) continue;
      if (app.groupHidden(c)) continue;
      final n = foldedName(c);
      var s = 0;
      for (final k in ks) {
        if (n.contains(k)) {
          s += 3;
        } else if (foldedGroup(c).contains(k)) {
          s += 1;
        }
      }
      if (s > 0) scored.add(MapEntry(c, s));
    }
    scored.sort((a, b) {
      final d = b.value.compareTo(a.value);
      return d != 0 ? d : b.key.rating.compareTo(a.key.rating);
    });
    return scored.take(10).map((e) => e.key).toList();
  }

  String _nice(Object e) {
    final s = e.toString().replaceFirst('Exception: ', '');
    if (s.startsWith('400') || s.startsWith('403')) {
      return 'API anahtarı geçersiz veya yetkisiz olabilir. ($s)';
    }
    if (s.startsWith('404')) {
      return 'Yapay zeka modeline şu an ulaşılamıyor, biraz sonra tekrar dene. ($s)';
    }
    if (s.startsWith('429')) return 'İstek limiti aşıldı, biraz sonra tekrar dene.';
    if (s.startsWith('503') || s.startsWith('500') || s.startsWith('502') || s.startsWith('504')) {
      return 'Gemini şu an yoğun, tüm modeller denendi. Birkaç saniye sonra tekrar dene.';
    }
    return s;
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    if (geminiKey().isEmpty && lic.mac.isEmpty) {
      setState(() {
        _msgs.add(_Msg(true, q));
        _msgs.add(_Msg(false,
            'Yapay zeka şu an kullanılamıyor (uygulamada anahtar tanımlı değil).'));
        _ctrl.clear();
      });
      _down();
      return;
    }
    if (_used >= aiDailyLimit) {
      setState(() {
        _msgs.add(_Msg(true, q));
        _msgs.add(_Msg(false, lic.premium
            ? 'Bugünkü $aiDailyLimit sorgu hakkın doldu. Yarın tekrar dene.'
            : 'Bugünkü $aiDailyLimit ücretsiz sorgu hakkın doldu. Premium ile günde 15 sorgu hakkı kazan ya da yarın tekrar dene.'));
        _ctrl.clear();
      });
      return;
    }
    setState(() {
      _msgs.add(_Msg(true, q));
      _busy = true;
      _needKey = false;
      _ctrl.clear();
    });
    _down();
    try {
      final r = _localIntent(q) ?? await _ask(q);
      // "tekrar öner", "başka", "devam" gibi ifadelerde önceki türe devam et.
      final fq = foldTr(q);
      const repeatWords = [
        'tekrar', 'bir daha', 'baska', 'devam', 'daha fazla', 'yine',
        'diger', 'sonraki', 'again', 'another', 'more', 'next', 'continue'
      ];
      final noGenres = !(r['genres'] is List) || (r['genres'] as List).isEmpty;
      if (_lastRecKey.isNotEmpty &&
          noGenres &&
          repeatWords.any(fq.contains)) {
        r['intent'] = 'recommend';
        r['again'] = true;
      }
      if ('${r['intent']}' == 'recommend') {
        await _recommend(r);
        await _bump();
        if (mounted) setState(() => _busy = false);
        _focusResults();
        return;
      }
      final kw = [
        for (final k in (r['keywords'] is List ? r['keywords'] as List : const []))
          '$k'.trim()
      ].where((e) => e.isNotEmpty).toList();
      final res = _search('${r['kind'] ?? 'any'}', kw);
      await _bump();
      final reply = '${r['reply'] ?? ''}'.trim();
      if (mounted) {
        setState(() => _msgs.add(_Msg(false,
            reply.isEmpty ? 'İşte bulduklarım:' : reply, res)));
        _focusResults();
      }
    } catch (e) {
      if (mounted) setState(() => _msgs.add(_Msg(false, 'Hata: ${_nice(e)}')));
    }
    if (mounted) setState(() => _busy = false);
    _down();
  }

  Widget _bubble(_Msg m) {
    if (m.user) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(left: 40, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFE5484D),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(m.text,
              style: const TextStyle(fontSize: 13, color: Colors.white)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 14,
            backgroundColor: Colors.white,
            child: Icon(Icons.bolt, size: 16, color: Colors.black),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A1A),
                    border: Border.all(color: Colors.white12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(m.text,
                      style: const TextStyle(
                          fontSize: 13, height: 1.3, color: Colors.white)),
                ),
                for (int i = 0; i < m.results.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FocusCard(
                      radius: 12,
                      padding: const EdgeInsets.all(7),
                      focusNode: i == 0 ? m.firstNode : null,
                      onTap: () => openItem(context, m.results, i),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            height: 42,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: posterImg(m.results[i].logo),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.results[i].name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    '${m.ratings[m.results[i].url] != null ? '⭐ ${m.ratings[m.results[i].url]!.toStringAsFixed(1)} IMDB • ' : ''}${kindName(m.results[i].kind)} • ${groupOf(m.results[i])}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 10.5, color: Colors.white54)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, size: 18, color: Colors.white54),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(
            children: [
              IconButton(
                iconSize: 20,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: () => setState(() {
                  _msgs.clear();
                  _shownRec.clear();
                  _recPos.clear();
                  _needKey = false;
                }),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.bolt, size: 18, color: Colors.black),
              ),
              const SizedBox(width: 8),
              const Text('Yapay Zeka Arama',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
              const Spacer(),
              Text('$_used/$aiDailyLimit',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              IconButton(
                iconSize: 20,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white12),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(10),
            children: [
              _bubble(_Msg(false,
                  'Merhaba! Ben senin AI asistanınım. "Korku filmleri öner" yaz; seçili listendeki o türün en yüksek IMDB puanlı 3 filmini getireyim. Her "öner" dediğinde sıradaki 3 filmi veririm.')),
              if (_msgs.isEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in _chips)
                      Material(
                        color: const Color(0xFFE5484D),
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          focusColor: Colors.white24,
                          onTap: () => _send(tr(c[2] as String)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(c[1] as IconData,
                                    size: 15, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(c[0] as String,
                                    style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              for (final m in _msgs) _bubble(m),
              if (_needKey)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await askGeminiKey(context);
                      if (mounted) setState(() => _needKey = false);
                    },
                    icon: const Icon(Icons.key),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE5484D),
                        foregroundColor: Colors.white),
                    label: const Text('Anahtar ekle'),
                  ),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(left: 50, top: 4),
                  child: Text('Düşünüyor…',
                      style: TextStyle(color: Colors.white70)),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.white12))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Örn: korku filmleri öner',
                    hintStyle:
                        const TextStyle(fontSize: 13, color: Colors.white38),
                    filled: true,
                    fillColor: const Color(0x33FFFFFF),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: () => _send(_ctrl.text),
                iconSize: 18,
                icon: const Icon(Icons.send),
                style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFE5484D),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(38, 38)),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 2, 12, 6),
          child: Text(
            'Gemini tarafından desteklenmektedir · Yapay zeka hata yapabilir.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9.5, color: Colors.white38),
          ),
        ),
      ],
    );
  }
}
