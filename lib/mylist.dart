part of 'main.dart';

// ----------------------------------------------------------------- LİSTEM
// Film ve dizi detay sayfalarındaki "Listeme Ekle" düğmesi: film ise
// Listem > Filmler'e, dizi ise Listem > Diziler'e eklenir.

Widget _myListBtn(Channel it) {
  return ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final added = app.inMyList(it);
      return _btn(
        added ? 'Listemden Çıkar' : 'Listeme Ekle',
        added ? Icons.check_circle_outline : Icons.add_circle_outline,
        () {
          app.toggleMyList(it);
          final msg = added
              ? 'Listemden çıkarıldı'
              : (it.kind == Kind.series
                  ? 'Listem > Diziler\'e eklendi'
                  : 'Listem > Filmler\'e eklendi');
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
                content: Text(msg), duration: const Duration(seconds: 2)));
        },
        color: const Color(0xFF22D39B),
      );
    },
  );
}

class MyListView extends StatefulWidget {
  const MyListView({super.key});
  @override
  State<MyListView> createState() => _MyListViewState();
}

class _MyListViewState extends State<MyListView> {
  Kind _k = Kind.movie;

  Widget _pill(Kind k, int n) {
    final sel = _k == k;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [Text(kindName(k)), fm.Text('  $n')],
    );
    const pad = EdgeInsets.symmetric(horizontal: 22, vertical: 12);
    if (sel) {
      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF1B7BFF),
          foregroundColor: Colors.white,
          padding: pad,
          shape: const StadiumBorder(),
        ),
        onPressed: () => setState(() => _k = k),
        child: child,
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white70,
        padding: pad,
        shape: const StadiumBorder(),
        side: const BorderSide(color: Color(0x44FFFFFF)),
      ),
      onPressed: () => setState(() => _k = k),
      child: child,
    );
  }

  // Liste değişince (✕ ile çıkarma dahil) ekran kendi kendine yenilenir.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => _content(context),
      );

  Widget _content(BuildContext context) {
    final movies = app.myListItems(Kind.movie);
    final series = app.myListItems(Kind.series);
    final list = _k == Kind.movie ? movies : series;
    return LayoutBuilder(builder: (context, box) {
      final u = homeScale(box.maxWidth);
      final cols = math.max(3, (box.maxWidth / (150 * u)).floor());
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                _pill(Kind.movie, movies.length),
                const SizedBox(width: 10),
                _pill(Kind.series, series.length),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bookmarks_outlined,
                            size: 56, color: Colors.white24),
                        const SizedBox(height: 12),
                        Text(
                            _k == Kind.movie
                                ? 'Listende henüz film yok'
                                : 'Listende henüz dizi yok',
                            style: const TextStyle(
                                fontSize: 18, color: Colors.white70)),
                        const SizedBox(height: 6),
                        const Text(
                            'Film veya dizi sayfasındaki "Listeme Ekle" düğmesini kullan.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(fontSize: 14, color: Colors.white38)),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      childAspectRatio: 0.56,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return Stack(
                        key: ValueKey(c.url),
                        children: [
                          Positioned.fill(
                            child: PosterCard(
                              item: c,
                              onTap: () => openItem(context, list, i),
                            ),
                          ),
                          Positioned(
                            right: 4,
                            top: 4,
                            child: IconButton(
                              iconSize: 18,
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xB3000000),
                                minimumSize: const Size(32, 32),
                                padding: EdgeInsets.zero,
                              ),
                              icon: const Icon(Icons.close),
                              onPressed: () => app.toggleMyList(c),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      );
    });
  }
}
