part of 'main.dart';

// Liste yüklenirken görünen ekran: koyu lacivert zemin, yeşil ilerleme göstergeleri.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  static const Color _green = Color(0xFF3DDC6B);
  static const Color _teal = Color(0xFF2DD4C8);

  // Kartlardaki ince ilerleme çubuğu (null = belirsiz/dönen).
  Widget _smallBar(double? value) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 7,
          color: _green,
          backgroundColor: const Color(0x2E3DDC6B),
        ),
      );

  // Genel ilerleme: yeşilden turkuaza geçen ışıltılı çubuk.
  Widget _mainBar(double v) => Container(
        height: 10,
        decoration: BoxDecoration(
          color: const Color(0x2E3DDC6B),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v.clamp(0.0, 1.0).toDouble(),
            heightFactor: 1.0,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                gradient: const LinearGradient(colors: [_green, _teal]),
                boxShadow: const [
                  BoxShadow(color: Color(0x883DDC6B), blurRadius: 14),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _card(Kind k, IconData icon) {
    final st = app.stage[k] ?? 'wait';
    final run = st == 'run';
    final done = st == 'done';
    final sub =
        done ? '${kfmt(app.stageCount[k] ?? 0)} öğe' : (run ? '…' : 'Bekliyor');
    return Opacity(
      opacity: st == 'wait' ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0x22FFFFFF)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x2AFFFFFF), Color(0x0EFFFFFF)],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 62,
                  height: 62,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: const Color(0x333DDC6B), width: 3),
                        ),
                      ),
                      SizedBox(
                        width: 62,
                        height: 62,
                        child: CircularProgressIndicator(
                          value: done ? 1.0 : (run ? null : 0.0),
                          strokeWidth: 3,
                          color: _green,
                          backgroundColor: Colors.transparent,
                        ),
                      ),
                      Icon(icon, color: _green, size: 30),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kindName(k),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, color: Colors.white54)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _smallBar(done ? 1.0 : (run ? null : 0.0)),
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
        final pct = (app.progress * 100).clamp(0, 100).round();
        final cards = <Widget>[
          _card(Kind.live, Icons.sensors),
          _card(Kind.series, Icons.movie_creation_outlined),
          _card(Kind.movie, Icons.theaters_outlined),
        ];
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF050B18), Color(0xFF0A1830)],
            ),
          ),
          child: Stack(
            children: [
              // Alttan yükselen yeşil ışıltı
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, 1.25),
                      radius: 0.9,
                      colors: [Color(0x4022C55E), Color(0x0022C55E)],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                      child: Column(
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, c) {
                                final wide = c.maxWidth >= 560;
                                return ListView(
                                  children: [
                                    const Text('Liste işleniyor…',
                                        style: TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w500)),
                                    const SizedBox(height: 12),
                                    const Divider(color: Color(0x22FFFFFF)),
                                    const SizedBox(height: 12),
                                    if (wide)
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          for (int i = 0;
                                              i < cards.length;
                                              i++) ...[
                                            if (i > 0) const SizedBox(width: 12),
                                            Expanded(child: cards[i]),
                                          ],
                                        ],
                                      )
                                    else
                                      for (final w in cards)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: w,
                                        ),
                                  ],
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          _mainBar(app.progress),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(app.progressLabel,
                                    style: const TextStyle(
                                        fontSize: 16, color: Colors.white54)),
                              ),
                              Text('$pct%',
                                  style: const TextStyle(
                                      fontSize: 16, color: Colors.white54)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          FocusCard(
                            autofocus: true,
                            radius: 40,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            onTap: app.cancelLoad,
                            child: const Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.arrow_back, color: Colors.white70),
                                  SizedBox(width: 10),
                                  Text('İptal', style: TextStyle(fontSize: 20)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
