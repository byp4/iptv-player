part of 'main.dart';

// Ana ekran kartlarının sabit arka plan görseli (assets/gen/ içinde).
// İnternetten indirme yok; küçük boyutta çözülür ve tek katman olarak çizilir.
class StaticArt extends StatelessWidget {
  final String asset;
  const StaticArt(this.asset, {super.key});
  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.expand(
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          cacheWidth: 900,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) =>
              const ColoredBox(color: Color(0xFF0B1220)),
        ),
      ),
    );
  }
}
