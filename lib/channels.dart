part of 'main.dart';

class ChannelsPage extends StatelessWidget {
  final String title;
  final Kind? kind;
  final String special;
  const ChannelsPage(
      {super.key, required this.title, this.kind, this.special = ''});
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: transparentBar(title),
        body: ChannelsView(
            title: title, kind: kind, special: special, showTitle: false),
      ),
    );
  }
}

class ChannelsView extends StatefulWidget {
  final String title;
  final Kind? kind;
  final String special; // '', 'fav', 'recent'
  final bool showTitle;
  const ChannelsView({
    super.key,
    required this.title,
    this.kind,
    this.special = '',
    this.showTitle = true,
  });
  @override
  State<ChannelsView> createState() => _ChannelsViewState();
}

class _ChannelsViewState extends State<ChannelsView> {
  String _q = '';
  String? _group;

  List<Channel> _base() {
    if (widget.special == 'fav') {
      return app.channels.where((c) => app.isFav(c.url)).toList();
    }
    if (widget.special == 'recent') {
      final idx = {
        for (int i = 0; i < app.recent.length; i++) app.recent[i]: i
      };
      final l = app.channels.where((c) => idx.containsKey(c.url)).toList();
      l.sort((a, b) => idx[a.url]!.compareTo(idx[b.url]!));
      return l;
    }
    return app.channels
        .where((c) => c.kind == widget.kind && !app.groupHidden(c))
        .toList();
  }

  Widget _groupList(List<String> groups, {bool pop = false}) {
    final items = ['Tümü', ...groups];
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final sel = (i == 0 && _group == null) || (i > 0 && items[i] == _group);
        final lock =
            i > 0 && app.pin.isNotEmpty && app.locked.contains(items[i]);
        return ListTile(
          selected: sel,
          selectedColor: Colors.white,
          selectedTileColor: const Color(0x556C63FF),
          focusColor: kFocus,
          title: Text(items[i], maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: lock ? const Icon(Icons.lock, size: 16) : null,
          onTap: () {
            setState(() => _group = i == 0 ? null : items[i]);
            if (pop) Navigator.pop(context);
          },
        );
      },
    );
  }

  void _pickGroup(List<String> groups) {
    showModalBottomSheet(
      context: context,
      builder: (_) =>
          SizedBox(height: 420, child: _groupList(groups, pop: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final isKind = widget.special.isEmpty;
        final base = _base();
        var groups = <String>[];
        if (isKind) {
          final seen = <String>{};
          for (final c in base) {
            if (seen.add(groupOf(c))) groups.add(groupOf(c));
          }
          groups = sortStrings(
              groups, app.s('cat_sort_${widget.kind!.name}', 'default'));
          if (_group != null && !seen.contains(_group)) _group = null;
        }
        final q = _q.toLowerCase();
        var list = base.where((c) {
          if (_group != null && groupOf(c) != _group) return false;
          return q.isEmpty || c.name.toLowerCase().contains(q);
        }).toList();
        if (widget.special == 'fav') {
          list = sortChannels(list, app.s('fav_sort', 'default'));
        } else if (widget.kind == Kind.live) {
          list = sortChannels(list, app.s('chan_sort', 'default'));
        }

        return LayoutBuilder(builder: (context, box) {
          final wide = isWide(box.maxWidth) && isKind;
          final right = Column(
            children: [
              if (widget.showTitle)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(widget.title,
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.bold)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (v) => setState(() => _q = v),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Ara',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    if (!wide && isKind)
                      IconButton(
                        icon: const Icon(Icons.filter_list),
                        tooltip: 'Kategori',
                        onPressed: () => _pickGroup(groups),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          widget.special == 'fav'
                              ? 'Henüz favori yok'
                              : (widget.special == 'recent'
                                  ? 'Henüz izlenen yok'
                                  : 'İçerik bulunamadı'),
                          style: const TextStyle(color: Colors.white60),
                        ),
                      )
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, i) =>
                            channelTile(context, list, i),
                      ),
              ),
            ],
          );
          if (wide) {
            return Row(
              children: [
                SizedBox(width: 280, child: _groupList(groups)),
                Expanded(child: right),
              ],
            );
          }
          return right;
        });
      },
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            decoration: const InputDecoration(
              hintText: 'Kanal, film veya dizi ara',
              border: InputBorder.none,
            ),
          ),
        ),
        body: ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            if (_q.length < 2) {
              return const Center(
                  child: Text('En az 2 harf yaz',
                      style: TextStyle(color: Colors.white60)));
            }
            final list = app.channels
                .where((c) => c.name.toLowerCase().contains(_q))
                .take(300)
                .toList();
            if (list.isEmpty) {
              return const Center(
                  child:
                      Text('Sonuç yok', style: TextStyle(color: Colors.white60)));
            }
            return ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) => channelTile(context, list, i),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- OYNATICI

SubtitleViewConfiguration subCfg() {
  final size = {
        'small': 28.0,
        'medium': 40.0,
        'large': 56.0,
        'xlarge': 72.0
      }[app.s('sub_size', 'medium')] ??
      40.0;
  final colors = <String, Color>{
    'white': Colors.white,
    'yellow': Colors.yellow,
    'green': Colors.lightGreenAccent,
    'cyan': Colors.cyanAccent,
  };
  final color = colors[app.s('sub_color', 'white')] ?? Colors.white;
  final style = app.s('sub_style', 'box');
  final outline = app.s('sub_outline', 'on') == 'on';
  return SubtitleViewConfiguration(
    style: TextStyle(
      height: 1.4,
      fontSize: size,
      color: color,
      fontWeight: style == 'bold' ? FontWeight.bold : FontWeight.normal,
      backgroundColor: style == 'box' ? const Color(0xAA000000) : null,
      shadows: outline
          ? const [Shadow(blurRadius: 4, color: Colors.black, offset: Offset(1, 1))]
          : null,
    ),
    padding: EdgeInsets.fromLTRB(
        16, 16, 16, app.s('sub_pos', 'low') == 'high' ? 90 : 24),
  );
}

class PlayerPage extends StatefulWidget {
  final List<Channel> channels;
  final int index;
  const PlayerPage({super.key, required this.channels, required this.index});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final Player player = Player(
    configuration: PlayerConfiguration(
      bufferSize: (int.tryParse(app.s('buffer', '32')) ?? 32) * 1024 * 1024,
    ),
  );
  late final VideoController controller = VideoController(player);
  late int _index = widget.index;
  bool _showName = true;
  Timer? _timer;

  void _show() {
    _showName = true;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showName = false);
    });
  }

  Map<String, String>? _hdr() {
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

  Future<void> _applyProps() async {
    try {
      final p = player.platform as dynamic;
      final al = app.s('alang');
      if (al.isNotEmpty) await p.setProperty('alang', al);
      final sl = app.s('slang');
      if (sl.isNotEmpty) await p.setProperty('slang', sl);
      if (app.s('hwdec', 'auto') == 'no') await p.setProperty('hwdec', 'no');
    } catch (_) {}
  }

  Future<void> _open(Channel c) async {
    await _applyProps();
    if (!mounted) return;
    player.open(Media(c.url, httpHeaders: _hdr()));
  }

  @override
  void initState() {
    super.initState();
    final c = widget.channels[_index];
    _open(c);
    app.addRecent(c.url);
    _show();
  }

  @override
  void dispose() {
    _timer?.cancel();
    player.dispose();
    super.dispose();
  }

  void _step(int d) {
    final n = widget.channels.length;
    setState(() {
      _index = (_index + d + n) % n;
      _show();
    });
    final c = widget.channels[_index];
    _open(c);
    app.addRecent(c.url);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.channelDown) {
      _step(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.channelUp) {
      _step(1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.mediaPlayPause) {
      player.playOrPause();
      setState(_show);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.channels[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Positioned.fill(
              child: Video(
                controller: controller,
                subtitleViewConfiguration: subCfg(),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: [
                      ExcludeFocus(
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          color: Colors.white,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Expanded(
                        child: _showName
                            ? Text(
                                ch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  color: Colors.white,
                                  shadows: [Shadow(blurRadius: 4)],
                                ),
                              )
                            : const SizedBox(),
                      ),
                      ExcludeFocus(
                        child: ListenableBuilder(
                          listenable: app,
                          builder: (context, _) => IconButton(
                            icon: Icon(
                              app.isFav(ch.url)
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: app.isFav(ch.url)
                                  ? Colors.redAccent
                                  : Colors.white,
                            ),
                            onPressed: () => app.toggleFav(ch.url),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
