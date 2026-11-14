import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const IptvApp());
}

class Channel {
  final String name;
  final String url;
  final String? logo;
  final String group;
  Channel(this.name, this.url, this.logo, this.group);
}

String? _attr(String line, String key) {
  final m = RegExp('$key="([^"]*)"').firstMatch(line);
  final v = m?.group(1);
  return (v == null || v.isEmpty) ? null : v;
}

List<Channel> parseM3u(String text) {
  final result = <Channel>[];
  String? name;
  String? logo;
  String group = '';
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final q = line.lastIndexOf('"');
      final comma = line.indexOf(',', q < 0 ? 0 : q);
      name = comma >= 0 ? line.substring(comma + 1).trim() : 'Kanal';
      if (name.isEmpty) name = 'Kanal';
      logo = _attr(line, 'tvg-logo');
      group = _attr(line, 'group-title') ?? '';
    } else if (!line.startsWith('#')) {
      if (name != null) {
        result.add(Channel(name, line, logo, group));
        name = null;
        logo = null;
        group = '';
      }
    }
  }
  return result;
}

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IPTV Player',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _urlCtrl = TextEditingController();
  List<Channel> _channels = [];
  String _query = '';
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('playlist_url');
    if (url != null && url.isNotEmpty) {
      _urlCtrl.text = url;
      await _load(url);
    }
  }

  Future<void> _load(String url) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await http
          .get(Uri.parse(url), headers: {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(seconds: 90));
      if (res.statusCode != 200) {
        throw Exception('Sunucu hatası: ${res.statusCode}');
      }
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      final list = parseM3u(text);
      if (list.isEmpty) throw Exception('Listede kanal bulunamadı');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('playlist_url', url);
      if (!mounted) return;
      setState(() {
        _channels = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _open(List<Channel> list, int i) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerPage(channels: list, index: i),
      ),
    );
  }

  Widget _logo(Channel c, double size) {
    return SizedBox(
      width: size,
      height: size,
      child: c.logo == null
          ? const Icon(Icons.tv)
          : Image.network(
              c.logo!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.tv),
            ),
    );
  }

  Widget _addView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.live_tv, size: 64),
              const SizedBox(height: 16),
              TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'M3U liste adresi (URL)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const CircularProgressIndicator()
              else
                FilledButton(
                  onPressed: () {
                    final url = _urlCtrl.text.trim();
                    if (url.isNotEmpty) _load(url);
                  },
                  child: const Text('Yükle'),
                ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(List<Channel> list, int i) {
    final c = list[i];
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        focusColor: Colors.white30,
        onTap: () => _open(list, i),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              _logo(c, 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16)),
                    if (c.group.isNotEmpty)
                      Text(c.group,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white54)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _listView() {
    final q = _query.toLowerCase();
    final list = q.isEmpty
        ? _channels
        : _channels
            .where((c) =>
                c.name.toLowerCase().contains(q) ||
                c.group.toLowerCase().contains(q))
            .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Kanal ara',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 700) {
                return ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final c = list[i];
                    return ListTile(
                      focusColor: Colors.white30,
                      leading: _logo(c, 48),
                      title: Text(c.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: c.group.isEmpty ? null : Text(c.group),
                      onTap: () => _open(list, i),
                    );
                  },
                );
              }
              int cols = (box.maxWidth / 280).floor();
              if (cols < 2) cols = 2;
              if (cols > 6) cols = 6;
              return GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 2.6,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => _card(list, i),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasList = _channels.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(hasList ? 'Kanallar (${_channels.length})' : 'IPTV Player'),
        actions: [
          if (hasList)
            IconButton(
              icon: const Icon(Icons.playlist_add),
              tooltip: 'Liste değiştir',
              onPressed: () => setState(() {
                _channels = [];
                _query = '';
              }),
            ),
        ],
      ),
      body: hasList ? _listView() : _addView(),
    );
  }
}

class PlayerPage extends StatefulWidget {
  final List<Channel> channels;
  final int index;
  const PlayerPage({super.key, required this.channels, required this.index});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final Player player = Player();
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

  @override
  void initState() {
    super.initState();
    player.open(Media(widget.channels[_index].url));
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
    player.open(Media(widget.channels[_index].url));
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Positioned.fill(child: Video(controller: controller)),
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
                      if (_showName)
                        Expanded(
                          child: Text(
                            widget.channels[_index].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              color: Colors.white,
                              shadows: [Shadow(blurRadius: 4)],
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
