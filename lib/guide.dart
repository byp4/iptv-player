part of 'main.dart';

// ---- Canlı TV kanal rehberi (TV ve yatay telefon) ----
// Solda kategoriler, ortada kanal x zaman çizelgesi, sağda küçük ekran ve
// program ayrıntısı. Kanala basınca küçük ekranda oynar; aynı kanala tekrar
// basınca AYNI oynatıcı tam ekrana geçer (ikinci bir bağlantı açılmaz).

const Color _gdBg = Color(0xFF1C140A);
const Color _gdRow = Color(0xFF241A0D);
const Color _gdBlock = Color(0xFF30230F);
const Color _gdAmber = Color(0xFFFFA726);
const Color _gdSel = Color(0xFF7A4A0E);
const int _kGdMinutes = 180; // çizelgede görünen süre

const List<Color> _gdEdges = [
  Color(0xFFB59B3C),
  Color(0xFF5E9EC4),
  Color(0xFF6FB07F),
  Color(0xFFC46F8F),
  Color(0xFF9A7AD0),
  Color(0xFFD08A4A),
];

String _gdHm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

DateTime _gdRoundNow() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, n.hour, n.minute >= 30 ? 30 : 0);
}

String _gdDateLabel(DateTime d) {
  const trDays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  const trMon = [
    'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'
  ];
  const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const enMon = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final days = isEn ? enDays : trDays;
  final mon = isEn ? enMon : trMon;
  return '${days[d.weekday - 1]}, ${d.day} ${mon[d.month - 1]}';
}

Map<String, String>? _gdPreviewHeaders() {
  switch (app.s('ua', 'default')) {
    case 'vlc':
      return {'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20'};
    case 'chrome':
      return {
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36'
      };
    case 'exo':
      return {'User-Agent': 'ExoPlayerLib/2.18.7'};
    default:
      return null;
  }
}

// Aynı anda en fazla 4 EPG isteği; ekrandan çıkan satırların isteği atlanır.
int _gdEpgActive = 0;
final List<Completer<void>> _gdEpgWaiters = [];

Future<List<Programme>> _gdEpgLimited(Channel c, bool Function() alive) async {
  while (_gdEpgActive >= 4) {
    final w = Completer<void>();
    _gdEpgWaiters.add(w);
    await w.future;
  }
  _gdEpgActive++;
  try {
    if (!alive()) return const <Programme>[];
    return await EpgService.forChannel(c);
  } finally {
    _gdEpgActive--;
    if (_gdEpgWaiters.isNotEmpty) _gdEpgWaiters.removeAt(0).complete();
  }
}

class LiveGuideView extends StatefulWidget {
  const LiveGuideView({super.key});
  @override
  State<LiveGuideView> createState() => _LiveGuideViewState();
}

class _LiveGuideViewState extends State<LiveGuideView> {
  String? _group; // null = Tümü, '__fav', '__recent' veya kategori adı
  DateTime _t0 = _gdRoundNow();
  Channel? _shown; // üzerinde durulan kanal (program ayrıntısı)
  Channel? _prev; // küçük ekranda oynayan kanal
  bool _full = false; // tam ekran açıkken küçük ekran çizilmez
  Future<List<Programme>> _panelF = Future.value(const <Programme>[]);
  Player? _pl;
  VideoController? _vc;
  Timer? _tPanel;
  String _ck = '';
  List<Channel> _cl = const [];

  bool get _previewOn => !app.b('guide_noprev');

  @override
  void dispose() {
    _tPanel?.cancel();
    _pl?.dispose();
    super.dispose();
  }

  List<Channel> _channels() {
    final sort = app.s('sort_live', 'default');
    final key =
        '$_group|$sort|${app.rev}|${app.favorites.length}|${app.recent.length}';
    if (key == _ck) return _cl;
    List<Channel> l;
    if (_group == '__fav') {
      l = app.channels
          .where((c) => c.kind == Kind.live && app.isFav(c.url))
          .toList();
    } else if (_group == '__recent') {
      final idx = {
        for (int i = 0; i < app.recent.length; i++) app.recent[i]: i
      };
      l = app.channels
          .where((c) => c.kind == Kind.live && idx.containsKey(c.url))
          .toList();
      l.sort((a, b) => idx[a.url]!.compareTo(idx[b.url]!));
    } else {
      l = sortChannels(app.inGroup(Kind.live, _group), sort);
    }
    _ck = key;
    _cl = l;
    return l;
  }

  // Kanalın üzerinde gezerken sağ panel (program bilgisi) gecikmeli güncellenir.
  void _onRowFocus(Channel c) {
    _tPanel?.cancel();
    _tPanel = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _shown = c;
        _panelF = EpgService.forChannel(c);
      });
    });
  }

  Future<void> _startPreview(Channel c) async {
    try {
      _pl ??= Player(
        configuration: const PlayerConfiguration(bufferSize: 64 * 1024 * 1024),
      );
      _vc ??= VideoController(_pl!);
      if (mounted) setState(() => _prev = c);
      await _pl!.open(Media(c.url, httpHeaders: _gdPreviewHeaders()), play: true);
    } catch (_) {}
  }

  // 1. basış: küçük ekranda oynat. Oynayan kanala 2. basış: tam ekran.
  Future<void> _select(List<Channel> list, int i) async {
    final c = list[i];
    if (app.s('ext_player', 'internal') != 'internal') {
      await openChannel(context, list, i);
      return;
    }
    if (!await checkChannelPin(context, c)) return;
    if (!mounted) return;
    if (!_previewOn || _prev?.url == c.url) {
      await _goFull(list, i);
    } else {
      await _startPreview(c);
    }
  }

  Future<void> _goFull(List<Channel> list, int i) async {
    final c = list[i];
    if (_previewOn && _pl != null && _prev?.url == c.url) {
      setState(() => _full = true);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerPage(
            channels: list,
            index: i,
            sharedPlayer: _pl,
            sharedController: _vc,
            alreadyPlaying: true,
          ),
        ),
      );
      if (!mounted) return;
      _syncFromPlayer();
      setState(() => _full = false);
    } else {
      // Önizleme kapalıyken ya da başka kanalken: eski yol, ayrı oynatıcı.
      try {
        await _pl?.stop();
      } catch (_) {}
      if (mounted) setState(() => _prev = null);
      if (!mounted) return;
      await openChannel(context, list, i);
    }
  }

  // Tam ekranda kanal değiştirildiyse küçük ekran da onu göstersin.
  void _syncFromPlayer() {
    final pl = _pl;
    if (pl == null) return;
    final st = pl.state.playlist;
    if (st.medias.isEmpty) return;
    final uri = st.medias[st.index].uri;
    for (final c in app.channels) {
      if (c.url == uri) {
        _prev = c;
        _shown = c;
        _panelF = EpgService.forChannel(c);
        return;
      }
    }
  }

  void _shift(int hours) =>
      setState(() => _t0 = _t0.add(Duration(hours: hours)));

  // ------------------------------------------------------------- sol: kategoriler

  Widget _cats(double w) {
    final cats = app.categories(Kind.live);
    return SizedBox(
      width: w,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
        itemCount: cats.length + 3,
        itemBuilder: (context, i) {
          String? key;
          String label;
          int? count;
          CatInfo? cat;
          if (i == 0) {
            key = '__fav';
            label = 'Favoriler';
          } else if (i == 1) {
            key = '__recent';
            label = 'Son İzlenenler';
          } else if (i == 2) {
            key = null;
            label = 'Tümü';
            count = app.count(Kind.live);
          } else {
            cat = cats[i - 3];
            key = cat.name;
            label = cat.name;
            count = cat.count;
          }
          final sel = _group == key;
          final CatInfo? c2 = cat;
          return Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: LongSelect(
              onTap: () => setState(() => _group = key),
              onLong: c2 == null
                  ? null
                  : () => CategoriesView(kind: Kind.live)._menu(context, c2),
              child: _GCat(
                label: label,
                count: count,
                selected: sel,
                onTap: () => setState(() => _group = key),
              ),
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------- orta: çizelge

  Widget _timeAxis(double tlW) {
    final ppm = tlW / _kGdMinutes;
    final step = ppm * 30 >= 56 ? 30 : 60;
    return SizedBox(
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int m = 0; m < _kGdMinutes; m += step)
            Positioned(
              left: m * ppm,
              top: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_gdHm(_t0.add(Duration(minutes: m))),
                      style: const TextStyle(
                          fontSize: 12, color: Colors.white60)),
                  Container(width: 1, height: 6, color: Colors.white24),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: _gdBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kanal Rehberi',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text(_gdDateLabel(_t0),
                    style:
                        const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
          _GPill('<< 3 Saat', () => _shift(-3)),
          const SizedBox(width: 6),
          _GPill('Şimdi', () => setState(() => _t0 = _gdRoundNow())),
          const SizedBox(width: 6),
          _GPill('3 Saat >>', () => _shift(3)),
        ],
      ),
    );
  }

  Widget _grid(List<Channel> l, double colW) {
    return LayoutBuilder(builder: (context, box) {
      final tlW = box.maxWidth - colW - 4;
      final now = DateTime.now();
      final nowMin = now.difference(_t0).inSeconds / 60.0;
      final lineX = colW + 2 + nowMin * (tlW / _kGdMinutes);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              _header(),
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(width: colW + 2),
                  Expanded(child: _timeAxis(tlW)),
                ],
              ),
              Expanded(
                child: l.isEmpty
                    ? const Center(
                        child: Text('İçerik bulunamadı',
                            style: TextStyle(color: Colors.white54)))
                    : ListView.builder(
                        itemExtent: 66,
                        itemCount: l.length,
                        itemBuilder: (context, i) => _GuideRow(
                          key: ValueKey(l[i].url),
                          channel: l[i],
                          number: i + 1,
                          t0: _t0,
                          colW: colW,
                          playing: _prev?.url == l[i].url,
                          autofocus: i == 0,
                          onFocus: _onRowFocus,
                          onOpen: () => _select(l, i),
                        ),
                      ),
              ),
            ],
          ),
          if (nowMin >= 0 && nowMin <= _kGdMinutes) ...[
            Positioned(
              left: lineX - 1,
              top: 78,
              bottom: 0,
              width: 2,
              child: const IgnorePointer(child: ColoredBox(color: _gdAmber)),
            ),
            Positioned(
              left: lineX - 22,
              top: 56,
              child: IgnorePointer(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _gdAmber,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_gdHm(now),
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.black)),
                ),
              ),
            ),
          ],
        ],
      );
    });
  }

  // ------------------------------------------------------------- sağ: panel

  Widget _tech() {
    final pl = _pl;
    if (pl == null || _prev == null) return const SizedBox.shrink();
    return StreamBuilder(
      stream: pl.stream.height,
      builder: (context, _) {
        final w = pl.state.width ?? 0;
        final h = pl.state.height ?? 0;
        if (h == 0) return const SizedBox.shrink();
        final q = h >= 2160 ? '4K' : (h >= 1080 ? 'FHD' : (h >= 720 ? 'HD' : 'SD'));
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('$q  $w×$h',
              style: const TextStyle(fontSize: 12, color: Colors.white54)),
        );
      },
    );
  }

  Widget _screen() {
    final pl = _pl;
    final playing = pl != null && _vc != null && _prev != null && !_full;
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.black,
          child: playing
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    Video(controller: _vc!, controls: NoVideoControls),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: StreamBuilder<bool>(
                            stream: pl!.stream.buffering,
                            initialData: pl.state.buffering,
                            builder: (context, s) => (s.data ?? false)
                                ? const SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5))
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC000000)],
                          ),
                        ),
                        child: Text(_prev!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: _shown == null
                      ? const Icon(Icons.live_tv,
                          size: 36, color: Colors.white24)
                      : logoBox(_shown!.logo, 56),
                ),
        ),
      ),
    );
  }

  Widget _programme() {
    return FutureBuilder<List<Programme>>(
      key: ValueKey(_shown?.url ?? ''),
      future: _panelF,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final now = DateTime.now();
        Programme? cur;
        for (final p in s.data ?? const <Programme>[]) {
          if (!p.start.isAfter(now) && p.stop.isAfter(now)) cur = p;
        }
        if (cur == null) {
          return const Align(
            alignment: Alignment.topLeft,
            child: Text('Program bilgisi yok',
                style: TextStyle(color: Colors.white54)),
          );
        }
        final total = cur.stop.difference(cur.start).inSeconds;
        final done = now.difference(cur.start).inSeconds;
        final left = cur.stop.difference(now).inMinutes;
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cur.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('${_gdHm(cur.start)} – ${_gdHm(cur.stop)}',
                  style: const TextStyle(fontSize: 14, color: Colors.white70)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: total > 0
                      ? (done / total).clamp(0.0, 1.0).toDouble()
                      : 0.0,
                  minHeight: 4,
                  color: _gdAmber,
                  backgroundColor: Colors.white12,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('$left Dk Kaldı',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white54)),
                ),
              ),
              if (cur.desc.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(cur.desc,
                    maxLines: 7,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, color: Colors.white70, height: 1.3)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _panel(double w) {
    final c = _shown;
    return SizedBox(
      width: w,
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _gdBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _screen(),
            _tech(),
            if (c != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  logoBox(c.logo, 26),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(child: _programme()),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Önizleme için Tamam, tam ekran için tekrar Tamam',
                    style: TextStyle(fontSize: 12, color: Colors.white38)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final l = _channels();
        return LayoutBuilder(builder: (context, box) {
          final narrow = box.maxWidth < 900;
          final catW = math.min(narrow ? 150.0 : 210.0, box.maxWidth * 0.2);
          final panW = math.min(320.0, box.maxWidth * 0.3);
          final colW = narrow ? 128.0 : 170.0;
          return Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
            child: Row(
              children: [
                _cats(catW),
                Expanded(child: _grid(l, colW)),
                _panel(panW),
              ],
            ),
          );
        });
      },
    );
  }
}

// ---------------------------------------------------------------- parçalar

class _GCat extends StatefulWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;
  const _GCat({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  @override
  State<_GCat> createState() => _GCatState();
}

class _GCatState extends State<_GCat> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: sel ? _gdSel : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: _f ? _gdAmber : Colors.transparent, width: _f ? 2.5 : 0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 20,
                  color: sel ? _gdAmber : Colors.transparent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold)),
                ),
                if (widget.count != null)
                  Text(kfmt(widget.count!),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GPill extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _GPill(this.label, this.onTap);
  @override
  State<_GPill> createState() => _GPillState();
}

class _GPillState extends State<_GPill> {
  bool _f = false;
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1F10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: _f ? _gdAmber : Colors.transparent, width: _f ? 2.5 : 0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onFocusChange: (v) => setState(() => _f = v),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(widget.label, style: const TextStyle(fontSize: 12)),
          ),
        ),
      ),
    );
  }
}

class _GuideRow extends StatefulWidget {
  final Channel channel;
  final int number;
  final DateTime t0;
  final double colW;
  final bool playing;
  final bool autofocus;
  final ValueChanged<Channel> onFocus;
  final VoidCallback onOpen;
  const _GuideRow({
    super.key,
    required this.channel,
    required this.number,
    required this.t0,
    required this.colW,
    required this.playing,
    required this.autofocus,
    required this.onFocus,
    required this.onOpen,
  });
  @override
  State<_GuideRow> createState() => _GuideRowState();
}

class _GuideRowState extends State<_GuideRow> {
  bool _f = false;
  bool _dead = false;
  List<Programme>? _eps; // null = yükleniyor

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 250), _load);
  }

  Future<void> _load() async {
    if (_dead) return;
    final l = await _gdEpgLimited(widget.channel, () => !_dead);
    if (!_dead && mounted) setState(() => _eps = l);
  }

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }

  Widget _blocks() {
    final eps = _eps;
    if (eps == null) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final ppm = w / _kGdMinutes;
      final t0 = widget.t0;
      final t1 = t0.add(const Duration(minutes: _kGdMinutes));
      final now = DateTime.now();
      final kids = <Widget>[];
      for (final p in eps) {
        if (!p.stop.isAfter(t0) || !p.start.isBefore(t1)) continue;
        final s = p.start.isBefore(t0)
            ? 0.0
            : p.start.difference(t0).inSeconds / 60.0 * ppm;
        final e = p.stop.isAfter(t1)
            ? w
            : p.stop.difference(t0).inSeconds / 60.0 * ppm;
        final bw = e - s - 2;
        if (bw < 6) continue;
        final cur = !p.start.isAfter(now) && p.stop.isAfter(now);
        final total = p.stop.difference(p.start).inSeconds;
        final double prog = cur && total > 0
            ? (now.difference(p.start).inSeconds / total).clamp(0.0, 1.0).toDouble()
            : 0.0;
        final edge = _gdEdges[stableHash(p.title) % _gdEdges.length];
        kids.add(Positioned(
          left: s,
          width: bw,
          top: 7,
          bottom: 7,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: cur ? _gdAmber : _gdBlock),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(color: cur ? Colors.black26 : edge),
                ),
                if (bw >= 40)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 3, 5, 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: cur ? Colors.black : Colors.white)),
                          if (bw > 70)
                            Text('${_gdHm(p.start)} - ${_gdHm(p.stop)}',
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: 9.5,
                                    color:
                                        cur ? Colors.black87 : Colors.white54)),
                        ],
                      ),
                    ),
                  ),
                if (cur)
                  Positioned(
                    left: 0,
                    bottom: 0,
                    width: bw * prog,
                    height: 3,
                    child: const ColoredBox(color: Colors.black87),
                  ),
              ],
            ),
          ),
        ));
      }
      if (kids.isEmpty) {
        return const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 8),
            child: Text('Bilgi Yok',
                style: TextStyle(fontSize: 12, color: Colors.white38)),
          ),
        );
      }
      return Stack(children: kids);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.channel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: _gdRow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _f ? _gdAmber : (widget.playing ? _gdSel : Colors.transparent),
            width: _f ? 2.5 : (widget.playing ? 1.5 : 0),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            autofocus: widget.autofocus,
            borderRadius: BorderRadius.circular(14),
            onFocusChange: (v) {
              setState(() => _f = v);
              if (v) widget.onFocus(c);
            },
            onTap: widget.onOpen,
            child: Row(
              children: [
                SizedBox(
                  width: widget.colW,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 26,
                          child: Text(
                              widget.number.toString().padLeft(3, '0'),
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.white38)),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFF14100A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: logoBox(c.logo, 28),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(c.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: widget.playing
                                      ? _gdAmber
                                      : Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: _blocks()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
