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

Widget _heading(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 12),
      child: Text(t, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
    );

Widget _hero(BuildContext context, Channel item, Map<String, dynamic> info) {
  final img = _ms(info, ['movie_image', 'cover_big', 'cover']);
  final url = img.startsWith('http') ? img : item.logo;
  return SizedBox(
    height: 380,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (url != null)
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Image.network(url,
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, __, ___) => const SizedBox()),
          ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x55000000), Color(0xFF0B0B10)],
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 44, bottom: 10),
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: posterImg(url)),
            ),
          ),
        ),
        Positioned(
          left: 6,
          top: 6,
          child: SafeArea(
            child: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _titleRow(Channel item) {
  return Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(groupOf(item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 17, color: Colors.white70)),
          ],
        ),
      ),
      ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final fav = app.isFav(item.url);
          return IconButton(
            iconSize: 30,
            style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF26262E),
                minimumSize: const Size(60, 60)),
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                color: fav ? Colors.redAccent : Colors.white),
            onPressed: () => app.toggleFav(item.url),
          );
        },
      ),
    ],
  );
}

Widget _btn(String label, IconData icon, VoidCallback onTap,
    {bool primary = false, Color color = Colors.white, bool autofocus = false}) {
  final inner = FocusTile(
    autofocus: autofocus,
    radius: 28,
    gradient: primary
        ? const LinearGradient(
            colors: [Color(0xFF1E88FF), Color(0xFF6B5CE7)])
        : const LinearGradient(colors: [Colors.transparent, Colors.transparent]),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Text(label,
                style: TextStyle(
                    fontSize: 21, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    ),
  );
  if (primary) return inner;
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: color, width: 2),
    ),
    child: inner,
  );
}

Widget _ratingChip(String r) {
  if (r.isEmpty || r == '0') return const SizedBox.shrink();
  return Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E2A33),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text('★ $r',
          style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF22D39B))),
    ),
  );
}

Widget _plot(String plot) {
  if (plot.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Hikâye'),
      Text(plot,
          style: const TextStyle(fontSize: 17, height: 1.5, color: Colors.white70)),
    ],
  );
}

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
          radius: 46,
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
      _heading('Oyuncular & Ekip'),
      SizedBox(
        height: 160,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final n in names)
              SizedBox(
                width: 116,
                child: Column(
                  children: [
                    _CastAvatar(n[0]),
                    const SizedBox(height: 8),
                    Text(n[0],
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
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

Widget _infoBlock(List<List<String>> rows) {
  final r = rows.where((e) => e[1].isNotEmpty).toList();
  if (r.isEmpty) return const SizedBox.shrink();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _heading('Bilgi'),
      for (final e in r)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e[0],
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(e[1],
                  style: const TextStyle(fontSize: 17, color: Colors.white60)),
            ],
          ),
        ),
    ],
  );
}

// ------------------------------------------------------------------- FİLM


Account? _effectiveXtreamAccount(Channel item) {
  final a = app.active;
  if (a != null && a.type == 'xtream') return a;
  if (a != null && a.type == 'm3u' && a.url.isNotEmpty && !a.url.startsWith('file://')) {
    try {
      final uri = Uri.parse(a.url.trim());
      final u = uri.queryParameters['username']?.trim() ?? '';
      final p = uri.queryParameters['password']?.trim() ?? '';
      if (u.isNotEmpty && p.isNotEmpty) {
        final portPart = uri.hasPort ? ':${uri.port}' : '';
        return Account(
          id: a.id,
          name: a.name,
          type: 'xtream',
          server: '${uri.scheme}://${uri.host}$portPart',
          user: u,
          pass: p,
        );
      }
    } catch (_) {}
  }
  return null;
}

String _extractStreamId(Channel item) {
  if (item.id.isNotEmpty) return item.id;
  final m = RegExp(r'/(?:movie|series|live)/[^/]+/[^/]+/(\d+)(?:\.\w+)?').firstMatch(item.url);
  return m?.group(1) ?? '';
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

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final a = _effectiveXtreamAccount(widget.item);
    final vid = _extractStreamId(widget.item);
    if (a == null || vid.isEmpty) return;
    setState(() => _busy = true);
    try {
      final i = await XtreamApi(a).vodInfo(vid);
      if (mounted) setState(() => _info = i);
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    var rating = _ms(_info, ['rating']);
    if ((rating.isEmpty || rating == '0') && it.rating > 0) {
      rating = it.rating.toStringAsFixed(1);
    }
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context, it, _info),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _titleRow(it),
                  const SizedBox(height: 16),
                  _btn('Şimdi İzle', Icons.play_arrow_outlined,
                      () => openChannel(context, [it], 0),
                      primary: true, autofocus: true),
                  const SizedBox(height: 14),
                  _btn('Fragman İzle', Icons.smart_display_outlined,
                      () => openTrailer(_ms(_info, ['youtube_trailer']), it.name),
                      color: const Color(0xFFFF2D2D)),
                  _ratingChip(rating),
                  if (_busy)
                    const Padding(
                        padding: EdgeInsets.only(top: 20),
                        child: Center(child: CircularProgressIndicator())),
                  _plot(_ms(_info, ['plot', 'description'])),
                  _cast(_ms(_info, ['cast', 'actors']), _ms(_info, ['director'])),
                  _infoBlock([
                    ['Derece', rating],
                    ['Tür', _ms(_info, ['genre'])],
                    ['Çıkış', _ms(_info, ['releasedate', 'release_date', 'year'])],
                    ['Süre', _ms(_info, ['duration'])],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- DİZİ

class SeriesDetailPage extends StatefulWidget {
  final Channel item;
  const SeriesDetailPage({super.key, required this.item});
  @override
  State<SeriesDetailPage> createState() => _SeriesDetailPageState();
}

class _SeriesDetailPageState extends State<SeriesDetailPage> {
  Map<String, dynamic> _info = {};
  final Map<String, List<Channel>> _eps = {};
  String? _season;
  bool _busy = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  // M3U / düz listeden gruplanmış diziler: bölümler bellekte hazır.
  void _loadLocal() {
    final src = app.mSeriesEps[widget.item.url] ?? const <Channel>[];
    final map = <String, List<Channel>>{};
    for (final c in src) {
      final e = parseEpisodeName(c.name);
      final season = '${e?.season ?? 1}';
      final num = e?.episode ?? ((map[season]?.length ?? 0) + 1);
      final title = (e?.title ?? '').isEmpty ? '' : ' • ${e!.title}';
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

  Future<void> _fetch() async {
    if (widget.item.url.startsWith('mseries://')) {
      _loadLocal();
      return;
    }
    final a = _effectiveXtreamAccount(widget.item);
    final sid = _extractStreamId(widget.item);
    if (a == null || sid.isEmpty) return;
    setState(() => _busy = true);
    try {
      final j = await XtreamApi(a).seriesInfo(sid);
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
            l.add(Channel(
              'S$season B${e['episode_num'] ?? l.length + 1} • ${e['title'] ?? ''}',
              '${a.baseUrl}/series/${a.user.trim()}/${a.pass.trim()}/$id.$ext',
              img.startsWith('http') ? img : widget.item.logo,
              widget.item.name,
              Kind.series,
              id: id,
            ));
          }
          if (l.isNotEmpty) map['$season'] = l;
        });
      }
      if (mounted) {
        setState(() {
          if (info is Map) _info = info.cast<String, dynamic>();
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

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    var rating = _ms(_info, ['rating']);
    if ((rating.isEmpty || rating == '0') && it.rating > 0) {
      rating = it.rating.toStringAsFixed(1);
    }
    final seasons = _eps.keys.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    final list = _season == null ? <Channel>[] : (_eps[_season] ?? <Channel>[]);
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _hero(context, it, _info),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _titleRow(it),
                  const SizedBox(height: 16),
                  _btn('Şimdi İzle', Icons.play_arrow_outlined, () {
                    if (list.isNotEmpty) openChannel(context, list, 0);
                  }, primary: true, autofocus: true),
                  const SizedBox(height: 14),
                  _btn('Fragman İzle', Icons.smart_display_outlined,
                      () => openTrailer(_ms(_info, ['youtube_trailer']), it.name),
                      color: const Color(0xFFFF2D2D)),
                  _ratingChip(rating),
                  if (_busy)
                    const Padding(
                        padding: EdgeInsets.only(top: 20),
                        child: Center(child: CircularProgressIndicator())),
                  if (_err != null && !_busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(_err!,
                          style: const TextStyle(color: Colors.redAccent)),
                    ),
                  _plot(_ms(_info, ['plot'])),
                  if (seasons.isNotEmpty) ...[
                    _heading('Bölümler'),
                    SizedBox(
                      height: 56,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final s in seasons)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FocusTile(
                                radius: 24,
                                gradient: s == _season
                                    ? const LinearGradient(colors: [Color(0xFF1E88FF), Color(0xFF6B5CE7)])
                                    : const LinearGradient(colors: [kCard, kCard]),
                                onTap: () => setState(() => _season = s),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                                  child: Text('Sezon $s',
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (int i = 0; i < list.length; i++)
                      ListTile(
                        focusColor: kFocus,
                        leading: SizedBox(
                          width: 90,
                          height: 56,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: posterImg(list[i].logo),
                          ),
                        ),
                        title: Text(list[i].name,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.play_circle_outline),
                        onTap: () => openChannel(context, list, i),
                      ),
                  ],
                  _cast(_ms(_info, ['cast']), _ms(_info, ['director'])),
                  _infoBlock([
                    ['Derece', rating],
                    ['Tür', _ms(_info, ['genre'])],
                    ['Çıkış', _ms(_info, ['releaseDate', 'releasedate'])],
                    ['Süre', _ms(_info, ['episode_run_time'])],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
