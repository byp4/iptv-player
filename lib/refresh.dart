part of 'main.dart';

// Liste yüklenirken görünen ekran: koyu mor zemin, cam kartlar, türe göre renkli ilerleme.
// Geri tuşu ve İptal düğmesi yüklemeyi iptal eder.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  static const Color _teal = Color(0xFF2DD4C8);
  static Color get _purple =>
      isBlack ? Colors.white : const Color(0xFFA855F7);
  static const Color _sky = Color(0xFF60A5FA);

  static Color _colorOf(Kind k) => k == Kind.live
      ? _teal
      : (k == Kind.series ? _purple : _sky);

  static String _unitOf(Kind k) =>
      k == Kind.live ? 'Kanal' : (k == Kind.series ? 'Dizi' : 'Film');

  static IconData _iconOf(Kind k) => k == Kind.live
      ? Icons.sensors
      : (k == Kind.series
          ? Icons.movie_creation_outlined
          : Icons.theaters_outlined);

  static String _typeLabel(Account a) => a.type == 'xtream'
      ? 'Xtream API'
      : (a.type == 'stalker' ? 'Stalker Portal' : 'M3U');

  // Kartlardaki ince ilerleme çubuğu (null = belirsiz/dönen).
  Widget _smallBar(double? value, Color c) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 5,
          color: c,
          backgroundColor: const Color(0x22FFFFFF),
        ),
      );

  // Genel ilerleme: turkuazdan mora geçen ışıltılı çubuk.
  Widget _mainBar(double v) => Container(
        height: 8,
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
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
                gradient: LinearGradient(colors: [isBlack ? Colors.white54 : _teal, _purple]),
                boxShadow: [
                  BoxShadow(
                      color: Color(isBlack ? 0x66FFFFFF : 0x66A855F7),
                      blurRadius: 14),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _card(Kind k, {bool compact = false}) {
    final st = app.stage[k] ?? 'wait';
    final run = st == 'run';
    final done = st == 'done';
    final wait = st == 'wait';
    final c = wait ? Colors.white38 : _colorOf(k);
    final frac = app.stageFrac[k];

    // Durum satırı: Başarılı / Yükleniyor (%75) / Bekliyor
    final String status;
    if (done) {
      status = 'Başarılı';
    } else if (run) {
      status = frac != null && frac > 0
          ? 'Yükleniyor (%${(frac * 100).round()})'
          : 'Yükleniyor…';
    } else {
      status = 'Bekliyor';
    }

    // Alt sayı satırı: kesin sayı (bitti) ya da önceki açılıştan tahmin (~).
    final cnt = app.stageCount[k] ?? 0;
    final prev = app.prevCount[k] ?? 0;
    final String countText;
    if (done) {
      countText = '${kfmt(cnt)} ${_unitOf(k)}';
    } else if (prev > 0) {
      countText = '~${kfmt(prev)} ${_unitOf(k)}';
    } else {
      countText = '—';
    }

    final double? barValue = done ? 1.0 : (run ? frac : 0.0);

    return Container(
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
          : const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 14 : 22),
        border: Border.all(
            color: run ? c.withOpacity(0.55) : const Color(0x22FFFFFF)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x26FFFFFF), Color(0x0AFFFFFF)],
        ),
        boxShadow: done
            ? [BoxShadow(color: c.withOpacity(0.18), blurRadius: 22)]
            : null,
      ),
      child: compact
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(_iconOf(k), color: c, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(kindName(k),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ]),
                const SizedBox(height: 4),
                // Bitince durum yerine sayı gösterilir.
                Text(done ? '✓ $countText' : status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13, color: wait ? Colors.white38 : c)),
                const SizedBox(height: 8),
                _smallBar(barValue, c),
              ],
            )
          : Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(_iconOf(k), color: c, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kindName(k),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (done) ...[
                          Icon(Icons.check, color: c, size: 16),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: wait ? Colors.white38 : c)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _smallBar(barValue, c),
          const SizedBox(height: 8),
          Text(countText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.white70)),
        ],
      ),
    );
  }

  // Yatay telefon: her şey kaydırmadan tek ekranda.
  Widget _phoneLandscape(int pct, String chipText) => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  const Expanded(
                    child: Text('Oynatma listesi ekleniyor…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 18,
                            color: Color(0xFFD4D0F5),
                            fontWeight: FontWeight.w500)),
                  ),
                  if (chipText.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Container(
                        margin: const EdgeInsets.only(left: 12),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        child: Text(chipText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: Colors.white70)),
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _card(Kind.live, compact: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _card(Kind.series, compact: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _card(Kind.movie, compact: true)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: Text(tr(app.progressLabel),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white54)),
                  ),
                  Text('$pct%',
                      style: const TextStyle(
                          fontSize: 13, color: Colors.white54)),
                ]),
                const SizedBox(height: 6),
                _mainBar(app.progress),
                const SizedBox(height: 16),
                Row(children: [
                  const Expanded(
                    child: Text(
                        'Program rehberi (EPG) hazırlanıyor, birkaç dakika sürebilir. En fazla 8 dakika beklenir.',
                        style: TextStyle(
                            fontSize: 12, height: 1.4, color: Colors.white38)),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 140,
                    child: FocusCard(
                      autofocus: true,
                      radius: 30,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      onTap: app.cancelLoad,
                      child: const Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_back,
                                size: 20, color: Colors.white70),
                            SizedBox(width: 8),
                            Text('İptal', style: TextStyle(fontSize: 16)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, app.progressTick]),
      builder: (context, _) {
        final pct = (app.progress * 100).clamp(0, 100).round();
        final acc = app.active;
        final chipText =
            acc == null ? '' : '${acc.name} - ${_typeLabel(acc)}';
        final cards = <Widget>[
          _card(Kind.live),
          _card(Kind.series),
          _card(Kind.movie),
        ];
        return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isBlack
                    ? const [Colors.black, Colors.black]
                    : const [Color(0xFF05060F), Color(0xFF0A0716)],
              ),
            ),
            child: Stack(
              children: [
                // Sağ üstten mor ışıltı
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0.9, -1.1),
                        radius: 1.0,
                        colors: [
                          Color(isBlack ? 0x22FFFFFF : 0x40A855F7),
                          const Color(0x00FFFFFF)
                        ],
                      ),
                    ),
                  ),
                ),
                // TV'nin kısa kenarı 540 civarı; 500 altı yatay ekran = telefon.
                if (MediaQuery.sizeOf(context).shortestSide < 500 &&
                    MediaQuery.sizeOf(context).width >
                        MediaQuery.sizeOf(context).height)
                  _phoneLandscape(pct, chipText)
                else
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                        child: Column(
                          children: [
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, c) {
                                  final wide = c.maxWidth >= 560;
                                  return ListView(
                                    children: [
                                      Row(
                                        children: [
                                          const Expanded(
                                            child: Text(
                                                'Oynatma listesi ekleniyor…',
                                                maxLines: 1,
                                                overflow:
                                                    TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 20,
                                                    color: Color(0xFFD4D0F5),
                                                    fontWeight:
                                                        FontWeight.w500)),
                                          ),
                                          if (chipText.isNotEmpty)
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(maxWidth: 280),
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                    left: 12),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 8),
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16),
                                                  border: Border.all(
                                                      color: const Color(
                                                          0x33FFFFFF)),
                                                  color:
                                                      const Color(0x14FFFFFF),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.language,
                                                        size: 18,
                                                        color: _sky),
                                                    const SizedBox(width: 8),
                                                    Flexible(
                                                      child: Text(chipText,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style:
                                                              const TextStyle(
                                                                  fontSize: 14,
                                                                  color: Colors
                                                                      .white70)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 22),
                                      if (wide)
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            for (int i = 0;
                                                i < cards.length;
                                                i++) ...[
                                              if (i > 0)
                                                const SizedBox(width: 14),
                                              Expanded(child: cards[i]),
                                            ],
                                          ],
                                        )
                                      else
                                        for (final w in cards)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 12),
                                            child: w,
                                          ),
                                      const SizedBox(height: 36),
                                      Text('${tr('Anlık işlem')}: ${tr(app.progressLabel)}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                              fontSize: 15,
                                              color: Colors.white38)),
                                      const SizedBox(height: 14),
                                      const Text(
                                          'Program rehberi (EPG) hazırlanıyor, birkaç dakika sürebilir. En fazla 8 dakika beklenir; sonrasında rehber arka planda işlenmeye devam edebilir.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: Colors.white38)),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text('İlerleme durumu',
                                      style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.white54)),
                                ),
                                Text('$pct%',
                                    style: const TextStyle(
                                        fontSize: 14, color: Colors.white54)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _mainBar(app.progress),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: 190,
                              child: FocusCard(
                                autofocus: true,
                                radius: 40,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                onTap: app.cancelLoad,
                                child: const Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.arrow_back,
                                          color: Colors.white70),
                                      SizedBox(width: 10),
                                      Text('İptal',
                                          style: TextStyle(fontSize: 18)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                                'Kumanda ile yönet: [Geri] İptal',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13, color: Colors.white38)),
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
