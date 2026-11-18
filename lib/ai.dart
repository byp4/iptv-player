part of 'main.dart';

// Varsayılan model (eski gemini-2.5-flash yeni hesaplara kapatıldı).
const String kGeminiModel = 'gemini-3.8-flash';

// APK'ya derleme sırasında gömülür: --dart-define=GEMINI_API_KEY=...
// (GitHub Actions'ta 'GEMINI_API_KEY' secret'ından gelir; depoda görünmez.)
const String kBuiltInGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Kullanıcının girdiği anahtar varsa o, yoksa APK'ya gömülü olan.
String geminiKey() {
  final u = app.s('gemini_key').trim();
  return u.isNotEmpty ? u : kBuiltInGeminiKey;
}

class _Msg {
  final bool user;
  final String text;
  final List<Channel> results;
  _Msg(this.user, this.text, [this.results = const []]);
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
    backgroundColor: const Color(0xFF111118),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.94,
      child: const AiSheet(),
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

  static const _chips = <List<Object>>[
    ['Canlı TV', Icons.live_tv_outlined, 'Canlı TV kanallarından öner'],
    ['Bugün spor', Icons.show_chart, 'Bugün spor yayını yapan kanalları göster'],
    ['Aksiyon filmler', Icons.movie_outlined, 'Bir aksiyon filmi göster'],
    ['Türk kanallar', Icons.public, 'Türk kanallarını göster'],
    ['Komedi', Icons.sentiment_satisfied_alt, 'Komedi filmleri öner'],
    ['Bir şey öner', Icons.star_border, 'Bana izlemek için bir şey öner'],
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

  Future<Map<String, dynamic>> _ask(String q) async {
    final key = geminiKey();
    final model = app.s('gemini_model', kGeminiModel).trim();
    final replyLang = isEn ? 'İngilizce' : 'Türkçe';
    final sys =
        'Sen Akıncılar IPTV Player uygulamasının asistanısın. Kullanıcı canlı yayın, film veya dizi arıyor. '
        'Yalnızca JSON döndür: {"reply":"en fazla 2 kısa $replyLang cümle","kind":"live|movie|series|any","keywords":["..."]}. '
        'keywords: kanal, film veya dizi adlarında ya da kategori adlarında geçebilecek 4-10 kısa arama terimi '
        '(Türkçe ve İngilizce, küçük harf). Spor için kanal adları (bein sports, s sport, tivibu spor, trt spor, a spor, lig tv), '
        'film veya dizi önerilerinde bilinen gerçek film ve dizi adlarını kullan.';
    final body = jsonEncode({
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
        'temperature': 0.6,
      },
    });
    final res = await http
        .post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'),
          headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
          body: body,
        )
        .timeout(const Duration(seconds: 45));
    final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    if (res.statusCode != 200) {
      final m = j is Map && j['error'] is Map ? '${j['error']['message']}' : '';
      throw Exception('${res.statusCode} $m');
    }
    var text = '${j['candidates'][0]['content']['parts'][0]['text']}'.trim();
    if (text.startsWith('```')) {
      text = text.replaceAll(RegExp(r'^```\w*\s*|\s*```$'), '');
    }
    final r = jsonDecode(text);
    return r is Map ? r.cast<String, dynamic>() : <String, dynamic>{};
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
    if (s.startsWith('429')) return 'İstek limiti aşıldı, biraz sonra tekrar dene.';
    return s;
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    if (geminiKey().isEmpty) {
      setState(() {
        _msgs.add(_Msg(true, q));
        _msgs.add(_Msg(false,
            'Yapay zeka için Gemini API anahtarı gerekli. Aşağıdaki düğmeyle ekleyebilirsin.'));
        _needKey = true;
        _ctrl.clear();
      });
      _down();
      return;
    }
    if (_used >= 50) {
      setState(() {
        _msgs.add(_Msg(true, q));
        _msgs.add(_Msg(false, 'Bugünkü 50 sorgu hakkın doldu. Yarın tekrar dene.'));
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
      final r = await _ask(q);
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
          margin: const EdgeInsets.only(left: 60, bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF1B6BFF),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(m.text, style: const TextStyle(fontSize: 17)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: Color(0xFF7C6BFF),
            child: Icon(Icons.bolt, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2B3B),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(m.text,
                      style: const TextStyle(fontSize: 17, height: 1.35)),
                ),
                for (int i = 0; i < m.results.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FocusCard(
                      radius: 16,
                      padding: const EdgeInsets.all(10),
                      onTap: () => openItem(context, m.results, i),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            height: 56,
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
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    '${kindName(m.results[i].kind)} • ${groupOf(m.results[i])}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.white54)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white54),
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
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() {
                  _msgs.clear();
                  _needKey = false;
                }),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C5CFF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.bolt, size: 26),
              ),
              const SizedBox(width: 10),
              const Text('Yapay Zeka Arama',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('$_used/50',
                  style: const TextStyle(color: Colors.white54, fontSize: 15)),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: kBorder),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            children: [
              _bubble(_Msg(false,
                  'Merhaba! Ben senin AI asistanınım. Yayınlar, filmler veya diziler hakkında sor – örn. "Futbol nerede yayınlanıyor?" veya "Bir aksiyon filmi göster"')),
              if (_msgs.isEmpty)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final c in _chips)
                      ActionChip(
                        avatar: Icon(c[1] as IconData,
                            size: 18, color: const Color(0xFF8E9BFF)),
                        label: Text(c[0] as String,
                            style: const TextStyle(color: Color(0xFF8E9BFF))),
                        backgroundColor: const Color(0xFF1B1D3A),
                        side: const BorderSide(color: Color(0xFF3A3F8F)),
                        onPressed: () => _send(c[2] as String),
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
                    label: const Text('Anahtar ekle'),
                  ),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(left: 50, top: 4),
                  child: Text('Düşünüyor…',
                      style: TextStyle(color: Colors.white54)),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: kBorder))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: InputDecoration(
                    hintText: 'Yayın, film, dizi sor...',
                    filled: true,
                    fillColor: const Color(0xFF2B2B3B),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: () => _send(_ctrl.text),
                icon: const Icon(Icons.send),
                style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5CFF),
                    minimumSize: const Size(52, 52)),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Text(
            'Gemini tarafından desteklenmektedir · Yapay zeka hata yapabilir. Önemli bilgileri lütfen doğrulayın.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white38),
          ),
        ),
      ],
    );
  }
}
