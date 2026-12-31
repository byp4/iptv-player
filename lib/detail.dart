part of 'main.dart';

Future<void> openUrl(String url) async {
  try {
    await AndroidIntent(action: 'action_view', data: url).launch();
  } catch (_) {}
}

Future<void> openTrailer(String code, String title) async {
  // YouTube kimliği varsa uygulama içinde aç; olmazsa aşağıdaki yönlendirme.
  final id = RegExp(r'(?:^|v=|youtu\.be/|embed/|shorts/)([A-Za-z0-9_-]{11})(?:$|[?&#/])')
      .firstMatch(code.trim())
      ?.group(1);
  if (id != null) {
    try {
      if (await Media3Player.trailer(id)) return;
    } catch (_) {}
  }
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
          backgroundImage:
              u == null ? null : ResizeImage(DiskImage(u), width: 160),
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
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
    );

// Detay ekranı renkleri temaya göre.
Color get kDetailBase => isBlack
    ? Colors.black
    : isNeon ? kNeonSpace : const Color(0xFF050C22);
Color get kDetailChip => isBlack
    ? const Color(0xCC161616)
    : isNeon ? const Color(0x80362A72) : const Color(0x80344A70);
Color get kDetailSel => isBlack
    ? const Color(0xFF6E6E6E)
    : isNeon ? const Color(0xFF7C6CFF) : const Color(0xFF6F8FB8);

// Tam ekran arka plan: filmin büyük görseli (arka plan; yoksa afiş) tüm ekranı kaplar,
// üstüne okunabilirlik için soldan ve alttan koyu geçiş biner. Sayfa kaysa da sabit kalır.
// Büyük görsel inene kadar listede yüklenmiş afiş geçici arka plan olur.
// Görsel + iki renk geçişi bir kez tek resme işlenir. Böylece her karede tam ekran
// üç katman yerine tek, saydam olmayan resim çizilir (TV kutularında akıcılık).
class _DFullBg extends StatefulWidget {
  final Channel item;
  final Map<String, dynamic> info;
  final bool loading; // panel bilgisi henüz bekleniyor
  const _DFullBg(
      {required this.item, required this.info, required this.loading});
  @override
  State<_DFullBg> createState() => _DFullBgState();
}

class _DFullBgState extends State<_DFullBg> {
  static Color get _base => kDetailBase;
  String? _key; // işlenen (ya da işlenmekte olan) adres + boyut
  ImageStream? _stream;
  ImageStreamListener? _listener;
  RawImage? _baked;
  bool _final = false; // ekrandaki resim asıl görsel mi
  bool _tmpAsked = false;
  ImageStream? _tmpStream;
  ImageStreamListener? _tmpListener;

  // Geçici arka plan: kartın gösterdiği afiş (aynı önbellek anahtarı, yeni indirme yok).
  void _loadTemp(Size screen) {
    final m = cmCached(widget.item);
    final p = m != null && m.poster.isNotEmpty
        ? cmPoster(m.poster, 'medium')
        : widget.item.logo;
    if (p == null || !p.startsWith('http')) return;
    final h = (1280 * screen.height / screen.width).round();
    final stream = ResizeImage(DiskImage(_posterUrl(p, 240)), width: 240)
        .resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((info, _) {
      _stopTemp();
      _bake(info, null, 1280, h);
    }, onError: (_, __) => _stopTemp());
    _tmpStream = stream;
    _tmpListener = listener;
    stream.addListener(listener);
  }

  void _stopTemp() {
    final l = _tmpListener;
    if (l != null) _tmpStream?.removeListener(l);
    _tmpStream = null;
    _tmpListener = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(_DFullBg old) {
    super.didUpdateWidget(old);
    _load();
  }

  String? _url() {
    final bd = _ms(widget.info, ['backdrop_path']);
    if (bd.startsWith('http')) return bd;
    // Bilgi beklenirken liste afişi asıl görsel sayılmaz (soluk geçici afiş kalır).
    if (widget.loading && widget.info.isEmpty) return null;
    final pImg = _ms(widget.info, ['movie_image', 'cover_big', 'cover']);
    final String? poster = pImg.startsWith('http') ? pImg : widget.item.logo;
    return poster != null && poster.startsWith('http') ? poster : null;
  }

  void _load() {
    final url = _url();
    final screen = MediaQuery.sizeOf(context);
    if (screen.isEmpty) return;
    if (!_tmpAsked) {
      _tmpAsked = true;
      _loadTemp(screen);
    }
    if (url == null) return;
    final w = 1280, h = (1280 * screen.height / screen.width).round();
    final key = '$url|$h';
    if (key == _key) return;
    _key = key;
    _stop();
    final stream = ResizeImage(DiskImage(url), width: 1280)
        .resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((info, _) {
      _stop();
      _bake(info, key, w, h);
    }, onError: (_, __) => _stop());
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  // [key] null: geçici afiş.
  Future<void> _bake(ImageInfo info, String? key, int w, int h) async {
    final rect = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(rect, Paint()..color = _base);
    paintImage(
        canvas: canvas,
        rect: rect,
        image: info.image,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        filterQuality: FilterQuality.medium);
    // Geçici afiş soluk çizilir (dikey görsel büyütülünce bulanık görünür).
    if (key == null) {
      canvas.drawRect(rect, Paint()..color = _base.withAlpha(0x99));
    }
    // Soldan sağa: yazılar okunsun, görsel sağda açık kalsın.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [_base.withAlpha(0xF2), _base.withAlpha(0xB3), _base.withAlpha(0x00)],
            stops: [0.0, 0.35, 0.7],
          ).createShader(rect));
    // Yukarıdan aşağı: alttaki içerikler (oyuncular, bölümler) okunsun.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_base.withAlpha(0x00), _base.withAlpha(0x00), _base.withAlpha(0xCC), _base],
            stops: [0.0, 0.45, 0.72, 1.0],
          ).createShader(rect));
    final picture = rec.endRecording();
    final image = await picture.toImage(w, h);
    picture.dispose();
    info.dispose();
    if (!mounted || (key == null ? _final : key != _key)) {
      image.dispose();
      return;
    }
    final old = _baked?.image;
    if (key != null) _final = true;
    setState(() => _baked =
        RawImage(image: image, fit: BoxFit.cover, alignment: Alignment.topCenter));
    // Eski resim ekrandan kalktıktan sonra bırakılır.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  void _stop() {
    final l = _listener;
    if (l != null) _stream?.removeListener(l);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _stop();
    _stopTemp();
    _baked?.image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _baked ?? ColoredBox(color: _base);
}

// Detay ölçüleri 1526 px genişlikteki tasarıma göre.
double _du(BuildContext context) {
  final s = MediaQuery.of(context).size;
  return s.width > s.height ? (s.width / 1526).clamp(0.5, 1.4).toDouble() : 0.65;
}

double _dSide(BuildContext context) {
  final s = MediaQuery.of(context).size;
  return s.width > s.height ? 62 * _du(context) : 18;
}

// Listedeki "| TR-EGLNCE |" gibi ekleri başlıktan atar.
String _dTitle(String raw) {
  for (final p in raw.split('|')) {
    if (p.trim().length > 3) return p.trim();
  }
  return raw;
}

// Geri tuşu + büyük başlık (görsel _DFullBg'de).
class _DHero extends StatelessWidget {
  final Channel item;
  const _DHero({required this.item});

  @override
  Widget build(BuildContext context) {
    final u = _du(context);
    final side = _dSide(context);
    final s = MediaQuery.of(context).size;
    final land = s.width > s.height;
    final top = MediaQuery.of(context).padding.top;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, top + 38 * u, side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.translate(
            offset: Offset(-20 * u, 0),
            child: IconButton(
              style: IconButton.styleFrom(
                  backgroundColor: kDetailChip,
                  side: const BorderSide(color: Color(0x33FFFFFF)),
                  minimumSize: const Size(40, 40)),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          // Telefonda (dikey) görsel görünsün diye daha fazla boşluk.
          SizedBox(height: land ? 56 * u : s.width * 0.55),
          Text(_dTitle(item.name),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: (50 * u).clamp(28.0, 64.0).toDouble(),
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  shadows: const [Shadow(blurRadius: 8, color: Colors.black87)])),
          SizedBox(height: 14 * u),
        ],
      ),
    );
  }
}

// Düğmelere odak gelince sayfa en başa döner (kumandada başlık kaybolmasın).
class _DTopSnap extends StatelessWidget {
  final Widget child;
  const _DTopSnap({required this.child});
  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (v) {
          if (!v) return;
          Scrollable.maybeOf(context)?.position.animateTo(0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut);
        },
        child: child,
      );
}

// Detay sayfası açılınca Cinemeta puanını arar; bulunca sayfa yenilenir.
extension _DetailKick on State {
  void detailKick(Channel it) {
    // Detay sayfası açılınca (kullanıcı filme tıkladı) puan çekilir.
    void refresh() {
      // ignore: invalid_use_of_protected_member
      if (mounted) setState(() {});
    }

    // Yalnızca kullanıcının tıkladığı film için istek atılır; önceki filmlerden
    // kalan bekleyen istekler bu noktada iptal olur, bunun istekleri sıra beklemez.
    metaFocus(it);

    // Yalnızca IMDb puanı (listede yoksa).
    if (it.rating <= 0) ratingFor(it).then((_) => refresh());
  }
}

String _itemKey(Channel c) => '${app.active?.id ?? ''}|${c.url}'; // panel/puan önbellek anahtarı

// Sağlayıcı dışı kaynaklar (Wikidata / IMDb) kaldırıldı: tek meta kaynağı Cinemeta (cinemeta.dart).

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

// "Film | 10 Tem 2025 | 1h 35m | [IMDb 5,9]"
// Bilgiler rozet olarak: IMDb puanı, tür (Film/Dizi), tarih, süre ve film türleri.
Widget _dBadge(Widget child, {bool imdb = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: imdb ? const Color(0xFFF5C518) : const Color(0x24FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: imdb ? const Color(0xFFF5C518) : const Color(0x59FFFFFF)),
      ),
      child: child,
    );

Widget _dMeta(String type, String date, String dur, String rating,
    [String genre = '']) {
  const st = TextStyle(
      fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white);
  return Wrap(spacing: 8, runSpacing: 6, children: [
    if (rating.isNotEmpty)
      _dBadge(
          fm.Text('IMDb $rating',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.black)),
          imdb: true),
    for (final v in [
      type,
      date,
      dur,
      ...genre.split(',').map((e) => e.trim()).take(3)
    ])
      if (v.isNotEmpty) _dBadge(Text(v, style: st)),
  ]);
}

// Açıklama: 3 satır, dokununca tamamı açılır.
// Odak bu bölüme gelince sayfa, satırın altı kesilmeyecek kadar kayar.
class _DKeepVisible extends StatelessWidget {
  final Widget child;
  const _DKeepVisible({required this.child});
  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (v) {
          if (!v) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            Scrollable.ensureVisible(context,
                duration: const Duration(milliseconds: 150),
                alignmentPolicy:
                    ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
          });
        },
        // Alttaki boşluk: kart ekran kenarına yapışmasın.
        child: Padding(padding: const EdgeInsets.only(bottom: 20), child: child),
      );
}

// Konu her zaman tam gösterilir. Geniş ekranda satırlar uzun tutulur ki
// düğmeler fazla aşağı itilmesin.
class _DPlot extends StatelessWidget {
  final String raw;
  const _DPlot(this.raw);
  @override
  Widget build(BuildContext context) {
    final text = trOnly(raw); // Türkçe arayüzde İngilizce açıklama gösterilmez
    if (text.isEmpty) return const SizedBox.shrink();
    final u = _du(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: (900 * u).clamp(320.0, 960.0).toDouble()),
      child: Text(text,
          style: const TextStyle(fontSize: 15, height: 1.35, color: Colors.white)),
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
  final FocusNode? focusNode;
  const _DChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.autofocus = false,
    this.iconColor,
    this.focusNode,
  });
  @override
  State<_DChip> createState() => _DChipState();
}

class _DChipState extends State<_DChip> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final p = widget.primary;
    return Container(
      decoration: BoxDecoration(
        color: p
            ? (isBlack ? Colors.white : const Color(0xFFE4E8E0))
            : kDetailChip,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _f
              ? (p ? kAccentOnLight : Colors.white)
              : (p ? Colors.transparent : const Color(0x33FFFFFF)),
          width: 2.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          autofocus: widget.autofocus,
          focusNode: widget.focusNode,
          borderRadius: BorderRadius.circular(14),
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

// Kumandada sol/sağ yalnızca düğme sırasının içinde gezer: odak afişlere kaçmaz.
Widget _chipKeys(Widget row) => Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, e) {
        final right = e.logicalKey == LogicalKeyboardKey.arrowRight;
        final left = e.logicalKey == LogicalKeyboardKey.arrowLeft;
        if ((!right && !left) || e is KeyUpEvent) return KeyEventResult.ignored;
        final chips = node.descendants
            .where((n) => n.canRequestFocus && !n.skipTraversal)
            .toList()
          ..sort((a, b) => a.rect.left.compareTo(b.rect.left));
        final i = chips.indexWhere((n) => n.hasPrimaryFocus);
        if (i < 0) return KeyEventResult.ignored;
        final j = i + (right ? 1 : -1);
        if (j >= 0 && j < chips.length) chips[j].requestFocus();
        return KeyEventResult.handled;
      },
      child: row,
    );

Widget _dRow(List<Widget> chips) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < chips.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          chips[i],
        ],
      ],
    );

Widget _dChips(List<Widget> chips) => RepaintBoundary(
        child: SingleChildScrollView(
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
    ));

Widget _trailerChip(Map<String, dynamic> info, Channel it) => _TrailerWarm(
      child: _DChip(
        label: 'Fragman',
        icon: Icons.movie_creation_outlined,
        onTap: () => openTrailer(_ms(info, ['youtube_trailer']), it.name),
      ),
    );

// Fragman düğmesi ekrana gelince oynatıcı arkada hazırlanır.
class _TrailerWarm extends StatefulWidget {
  final Widget child;
  const _TrailerWarm({required this.child});
  @override
  State<_TrailerWarm> createState() => _TrailerWarmState();
}

class _TrailerWarmState extends State<_TrailerWarm> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 800), () async {
      try {
        await Media3Player.warmTrailer();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// Oyuncular (fotoğraflar Wikipedia'dan; yoksa kişi simgesi)
Widget _cast(String cast, String director) {
  final names = <List<String>>[
    if (director.isNotEmpty) [director, 'Yönetmen'],
    for (final n in cast.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).take(14))
      [n, ''],
  ];
  if (names.isEmpty) return const SizedBox.shrink();
  return RepaintBoundary(
      child: Column(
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
  ));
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
  return RepaintBoundary(
      child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Benzer İçerikler'),
      SizedBox(
        height: 215,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          addAutomaticKeepAlives: false,
          itemCount: out.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, i) => SizedBox(
            width: 120,
            child: PosterCard(
                item: out[i],
                fetchMeta: false, // her öneri için ayrı Cinemeta araması yapma (kasmayı artırır)
                onTap: () => openItem(context, out, i)),
          ),
        ),
      ),
    ],
  ));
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
  // Önden yüklenmiş bilgi varsa ilk karede gösterilir.
  void _seed() {
    final c = widget.item;
    var m = _panelCache[_itemKey(c)] ?? <String, dynamic>{};
    final full = _cmFullCache['${_metaKey(c)}|${isEn ? 'en' : 'tr'}'];
    if (full != null) m = _mergeMeta(m, full);
    _info = m;
  }

  @override
  void initState() {
    super.initState();
    _seed();
    _fetch();
    detailKick(widget.item);
  }

  @override
  void dispose() {
    metaUnfocus(widget.item);
    super.dispose();
  }

  Future<void> _fetch() async {
    final a = app.active;
    // Xtream hesabında kanalın kimliği hazır; M3U linki Xtream biçimindeyse
    // (…/movie/kullanıcı/şifre/ID.mp4) kimlik ve giriş bilgisi linkten alınır.
    final ref = a == null ? null : _xtreamRef(a, widget.item);
    if (ref == null) {
      _extra();
      return;
    }
    setState(() => _busy = true);
    try {
      // Puan araması da aynı paneli kullanır: tek ortak istek (ikinci kez atılmaz).
      final i = await _panelInfo(widget.item, high: true);
      // Dolu bilgiyi boş yanıtla ezme.
      if (mounted && i.isNotEmpty) setState(() => _info = {..._info, ...i});
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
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
    return Scaffold(
        backgroundColor: kDetailBase,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
                // Görsel + geçişler kaydırma/odak değişiminde yeniden çizilmesin.
                child: RepaintBoundary(
                    child: _DFullBg(item: it, info: _info, loading: _busy))),
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _DHero(item: it),
            Padding(
              padding: EdgeInsets.fromLTRB(_dSide(context), 0, _dSide(context), 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Konu, hemen altında tarih / süre / IMDb satırı, sonra tür.
                  // Açıklama gelene kadar yeri ayrılır: düğmeler zıplamasın.
                  if (_busy && _ms(_info, ['plot', 'description']).isEmpty)
                    SizedBox(height: 80 * _du(context))
                  else
                    _DPlot(_ms(_info, ['plot', 'description'])),
                  const SizedBox(height: 4),
                  _dMeta(
                    'Film',
                    _fmtDate(_ms(_info, ['releasedate', 'release_date', 'year'])),
                    _fmtDur(_ms(_info, ['duration', 'episode_run_time'])),
                    _fmtRate(rating),
                    _ms(_info, ['genre']),
                  ),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) {
                      final resume = app.resumeOf(it.url) != null;
                      return _DTopSnap(child: _dChips([
                        // Kayıt varsa sadece "Devam et" gösterilir (Oynat gereksiz).
                        if (resume)
                          _DChip(
                            label: 'Devam et',
                            icon: Icons.play_circle_outline,
                            primary: true,
                            autofocus: true,
                            onTap: () {
                              stashPlayMeta(it, _info);
                              openChannel(context, [it], 0);
                            },
                          )
                        else
                          _DChip(
                            label: 'Oynat',
                            icon: Icons.play_arrow,
                            primary: true,
                            autofocus: true,
                            onTap: () {
                              stashPlayMeta(it, _info);
                              openChannel(context, [it], 0);
                            },
                          ),
                        _trailerChip(_info, it),
                        _myListBtn(it),
                        if (resume)
                          _DChip(
                            label: 'Sıfırla',
                            icon: Icons.restart_alt,
                            onTap: () => _clearResume(context, url: it.url),
                          ),
                      ]));
                    },
                  ),
                  _cast(_ms(_info, ['cast', 'actors']), _ms(_info, ['director'])),
                  _similarSection(context, it),
                ],
              ),
            ),
          ],
        )),
          ],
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
        color: widget.selected ? kDetailSel : kDetailChip,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: _f ? Colors.white : Colors.transparent, width: 2.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Text(widget.label,
                style: TextStyle(
                    fontSize: 14,
                    color: widget.selected ? Colors.white : Colors.white70)),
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
    final title = 'Bölüm ${m.num}';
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
                Image(
                    image: ResizeImage(DiskImage(logo), width: 480),
                    fit: BoxFit.cover,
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
                top: 8,
                child: _epPill('S${m.season} · E$num',
                    bg: const Color(0x66000000), border: Colors.white38),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 10,
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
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

// M3U'da dizinin numarası yok: link Xtream biçimindeyse (…/series/kullanıcı/şifre/…)
// panelin dizi listesinde ad eşleştirip konu, oyuncu, puan bilgisini alır.
// Detay sayfası ve giriş ekranı (hero) aynı fonksiyonu kullanır.
Future<Map<String, dynamic>> _m3uSeriesInfo(Account a, Channel item) async {
  final eps = app.mSeriesEps[item.url];
  if (eps == null || eps.isEmpty) return <String, dynamic>{};
  final m = RegExp(r'^(https?://[^/]+)/series/([^/]+)/([^/]+)/\d+')
      .firstMatch(eps.first.url.trim());
  if (m == null) return <String, dynamic>{};
  final acc = Account(
    id: a.id,
    name: a.name,
    type: 'xtream',
    server: m.group(1)!,
    user: Uri.decodeComponent(m.group(2)!),
    pass: Uri.decodeComponent(m.group(3)!),
  );
  final key = '${acc.baseUrl}|${acc.user}';
  try {
    final list = await (_xSeriesCache[key] ??= XtreamApi(acc)
        .json('get_series')
        .then((j) => j is List ? j : <dynamic>[]));
    final target = _normTitle(item.name);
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
      if (info is Map) return info.cast<String, dynamic>();
    }
  } catch (_) {
    _xSeriesCache.remove(key);
    rethrow;
  }
  return <String, dynamic>{};
}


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
  // Önden yüklenmiş bilgi varsa ilk karede gösterilir.
  void _seed() {
    final c = widget.item;
    var m = _panelCache[_itemKey(c)] ?? <String, dynamic>{};
    final full = _cmFullCache['${_metaKey(c)}|${isEn ? 'en' : 'tr'}'];
    if (full != null) m = _mergeMeta(m, full);
    _info = m;
  }

  @override
  void initState() {
    super.initState();
    _seed();
    _fetch();
    detailKick(widget.item);
  }

  @override
  void dispose() {
    metaUnfocus(widget.item);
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

  Future<void> _loadLocalInfo() async {
    final a = app.active;
    if (a == null || a.type != 'm3u') return;
    if (mounted) setState(() => _busy = true);
    try {
      final info = await _m3uSeriesInfo(a, widget.item);
      if (mounted && info.isNotEmpty) setState(() => _info = info);
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _fetch() async {
    try {
      await _fetchInner();
    } catch (_) {}
    if (!mounted) return;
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
    // Yatayda yan yana beş bölüm.
    final cardW = size.width > size.height
        ? (size.width - 2 * _dSide(context) - 4 * 23 * _du(context)) / 5
        : size.width * 0.46;
    final firstNum = list.isEmpty ? '1' : (_meta[list.first.url]?.num ?? '1');
    return Scaffold(
        backgroundColor: kDetailBase,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
                // Görsel + geçişler kaydırma/odak değişiminde yeniden çizilmesin.
                child: RepaintBoundary(
                    child: _DFullBg(item: it, info: _info, loading: _busy))),
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _DHero(item: it),
            Padding(
              padding: EdgeInsets.fromLTRB(_dSide(context), 0, _dSide(context), 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Konu, hemen altında tarih / süre / IMDb satırı, sonra tür.
                  // Açıklama gelene kadar yeri ayrılır: düğmeler zıplamasın.
                  if (_busy && _ms(_info, ['plot', 'description']).isEmpty)
                    SizedBox(height: 80 * _du(context))
                  else
                    _DPlot(_ms(_info, ['plot', 'description'])),
                  const SizedBox(height: 4),
                  _dMeta(
                    'Dizi',
                    _fmtDate(_ms(_info, ['releaseDate', 'releasedate', 'release_date'])),
                    _fmtDur(_ms(_info, ['episode_run_time', 'duration'])),
                    _fmtRate(rating),
                    _ms(_info, ['genre']),
                  ),
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: app,
                    builder: (context, _) {
                      final target = _resumeTarget();
                      return _DTopSnap(child: _dChips([
                        // Kayıt varsa sadece "Devam et" gösterilir (Başla gereksiz).
                        if (target != null)
                          _DChip(
                            label:
                                'Devam et ${(target.list[target.index].name.split(' • ').first).replaceAll(' ', '')}',
                            icon: Icons.play_circle_outline,
                            primary: true,
                            autofocus: true,
                            onTap: () {
                              stashPlayMeta(it, _info);
                              openChannel(context, target.list, target.index);
                            },
                          )
                        else
                          _DChip(
                            label: 'Başla S${_season ?? '1'}B$firstNum',
                            icon: Icons.play_arrow,
                            primary: true,
                            autofocus: true,
                            onTap: () {
                              if (list.isNotEmpty) {
                                stashPlayMeta(it, _info);
                                openChannel(context, list, 0);
                              }
                            },
                          ),
                        _trailerChip(_info, it),
                        _myListBtn(it),
                        if (target != null)
                          _DChip(
                            label: 'Sıfırla',
                            icon: Icons.restart_alt,
                            onTap: () => _clearResume(context, series: it.name),
                          ),
                      ]));
                    },
                  ),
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
                    const SizedBox(height: 10),
                    _DKeepVisible(
                      child: SizedBox(
                      height: cardW * 0.56 + 8,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => SizedBox(width: 23 * _du(context)),
                        itemBuilder: (context, i) => _EpCard(
                          key: ValueKey(list[i].url),
                          ch: list[i],
                          meta: _meta[list[i].url] ??
                              _EpMeta(season: _season ?? '1', num: '${i + 1}'),
                          width: cardW,
                          onTap: () {
                            stashPlayMeta(it, _info);
                            openChannel(context, list, i);
                          },
                        ),
                      ),
                    )),
                  ],
                  _cast(_ms(_info, ['cast']), _ms(_info, ['director'])),
                  _similarSection(context, it),
                ],
              ),
            ),
          ],
        )),
          ],
        ),
    );
  }
}
