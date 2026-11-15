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
