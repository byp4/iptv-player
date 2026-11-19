part of 'main.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  Widget _step(Kind k, IconData icon, Color color, Color bg) {
    final st = app.stage[k] ?? 'wait';
    final run = st == 'run';
    final done = st == 'done';
    final sub = done ? '${kfmt(app.stageCount[k] ?? 0)} öğe' : (run ? '…' : 'Bekliyor');
    return Opacity(
      opacity: st == 'wait' ? 0.45 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: run ? const Color(0xFF1A1A20) : const Color(0xFF121216),
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bg,
                border: Border.all(color: color, width: 1.5),
              ),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kindName(k),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 15, color: Colors.white54)),
                ],
              ),
            ),
            if (run)
              SizedBox(
                width: 52,
                height: 52,
                child: CircularProgressIndicator(strokeWidth: 5, color: color),
              )
            else if (done)
              Icon(Icons.check_circle, color: color, size: 46)
            else
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white12, width: 4),
                ),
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
        final pct = (app.progress * 100).clamp(0, 100).round();
        return Container(
          color: const Color(0xFF0B0B0F),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          children: [
                            Row(
                              children: [
                                appLogo(72),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Row(
                                        children: [
                                          Flexible(
                                            child: Text('Akıncılar IPTV',
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 26,
                                                    fontWeight:
                                                        FontWeight.bold)),
                                          ),
                                          SizedBox(width: 10),
                                          ProBadge(),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      const Text('LİSTEYİ YENİLE',
                                          style: TextStyle(
                                              letterSpacing: 3,
                                              color: Colors.white38,
                                              fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            Text(app.active?.name ?? '',
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 14),
                            const Divider(color: kBorder),
                            const SizedBox(height: 14),
                            _step(Kind.live, Icons.sensors,
                                const Color(0xFF3D8BFF), const Color(0x223D8BFF)),
                            _step(Kind.movie, Icons.movie_outlined,
                                const Color(0xFFFF6B6B), const Color(0x22FF6B6B)),
                            _step(Kind.series, Icons.layers_outlined,
                                const Color(0xFFA77BFF), const Color(0x22A77BFF)),
                          ],
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: app.progress.clamp(0.0, 1.0),
                          minHeight: 8,
                          color: const Color(0xFF8B6BFF),
                          backgroundColor: const Color(0xFF2A2A30),
                        ),
                      ),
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
                      const SizedBox(height: 18),
                      FocusCard(
                        autofocus: true,
                        radius: 22,
                        padding: const EdgeInsets.symmetric(vertical: 18),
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
        );
      },
    );
  }
}
