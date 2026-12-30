part of 'main.dart';


class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  // Yazarken sayfa yeniden kurulmaz; yalnızca sonuç listesi 280 ms debounce ile güncellenir.
  final ValueNotifier<String> _qn = ValueNotifier<String>('');
  Timer? _deb;

  @override
  void initState() {
    super.initState();
    Media3Player.suspendVideo(); // arama açıkken video decoder'i durur (ses sürer)
  }

  @override
  void dispose() {
    _deb?.cancel();
    _qn.dispose();
    Media3Player.resumeVideo();
    super.dispose();
  }

  void _onQ(String v) {
    _deb?.cancel();
    final q = foldTr(v.trim());
    if (q.length < 2) {
      _qn.value = '';
      return;
    }
    _deb = Timer(const Duration(milliseconds: 280), () {
      if (mounted) _qn.value = q;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Bg(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: TextField(
            autofocus: true,
            onChanged: _onQ,
            decoration: const InputDecoration(
              hintText: 'Kanal, film veya dizi ara',
              border: InputBorder.none,
            ),
          ),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([app, _qn]),
          builder: (context, _) {
            final _q = _qn.value;
            if (_q.length < 2) {
              return const Center(
                  child: Text('En az 2 harf yaz',
                      style: TextStyle(color: Colors.white54)));
            }
            final l = app.channels
                .where((c) => !app.groupHidden(c) && foldedName(c).contains(_q))
                .take(300)
                .toList();
            if (l.isEmpty) {
              return const Center(
                  child:
                      Text('Sonuç yok', style: TextStyle(color: Colors.white54)));
            }
            return ListView.builder(
              itemCount: l.length,
              itemBuilder: (context, i) => itemTile(context, l, i),
            );
          },
        ),
      ),
    );
  }
}
