part of 'main.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  Widget _step(Kind k, IconData icon, Color color, Color bg, int pct) {
    final st = app.stage[k] ?? 'wait';
    final run = st == 'run';
    final done = st == 'done';
    final sub = done
        ? '${kfmt(app.stageCount[k] ?? 0)} öğe'
        : (run ? 'Yükleniyor' : 'Bekliyor');
    final ringVal = done ? 1.0 : (run ? (pct / 100.0).clamp(0.05, 1.0) : 0.0);
    final ringText = done ? '100%' : (run ? '$pct%' : '0%');
    return Opacity(
      opacity: st == 'wait' ? 0.55 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: run ? const Color(0xFF1A1E2E) : const Color(0xFF121216),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: run ? const Color(0xFF3B82F6) : kBorder,
            width: run ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: bg,
                border: Border.all(color: color, width: 1.5),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              kindName(k),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 3),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.white60),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 58,
              height: 58,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: ringVal,
                    strokeWidth: 5,
                    color: const Color(0xFF3B82F6),
                    backgroundColor: const Color(0xFF23283B),
                  ),
                  Text(
                    ringText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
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
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          appLogo(56),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Akıncılar IPTV',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    ProBadge(),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'LİSTEYİ YENİLE',
                                  style: TextStyle(
                                    letterSpacing: 2.5,
                                    fontSize: 12,
                                    color: Colors.white54,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          app.active?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Divider(color: kBorder, height: 1),
                      const SizedBox(height: 14),
                      Expanded(
                        child: Center(
                          child: Row(
                            children: [
                              Expanded(
                                child: _step(
                                  Kind.live,
                                  Icons.sensors,
                                  const Color(0xFF3D8BFF),
                                  const Color(0x223D8BFF),
                                  pct,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _step(
                                  Kind.movie,
                                  Icons.movie_outlined,
                                  const Color(0xFFFF6B6B),
                                  const Color(0x22FF6B6B),
                                  pct,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _step(
                                  Kind.series,
                                  Icons.layers_outlined,
                                  const Color(0xFFA77BFF),
                                  const Color(0x22A77BFF),
                                  pct,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              app.progressLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 52,
                            height: 52,
                            alignment: Alignment.center,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: (pct / 100.0).clamp(0.0, 1.0),
                                  strokeWidth: 4.5,
                                  color: const Color(0xFF3B82F6),
                                  backgroundColor: const Color(0xFF23283B),
                                ),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FocusCard(
                        autofocus: true,
                        radius: 20,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        onTap: app.cancelLoad,
                        child: const Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.arrow_back, color: Colors.white70),
                              SizedBox(width: 8),
                              Text('İptal', style: TextStyle(fontSize: 18)),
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
