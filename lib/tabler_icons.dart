import 'package:flutter/material.dart';

/// Tabler Icons (MIT, tabler.io/icons) — outline seti. Ek paket gerektirmez:
/// ikonlar SVG yollarından üretilmiş Path olarak çizilir (24x24, çizgi 2).
class TablerGlyph {
  final Path path;
  const TablerGlyph(this.path);
}

class TablerGlyphs {
  TablerGlyphs._();
  static final broadcast = TablerGlyph(Path()
      ..moveTo(18.364, 19.364)
      ..cubicTo(21.879, 15.849, 21.879, 10.151, 18.364, 6.636)
      ..cubicTo(14.849, 3.121, 9.151, 3.121, 5.636, 6.636)
      ..cubicTo(2.121, 10.151, 2.121, 15.849, 5.636, 19.364)
      ..moveTo(15.536, 16.536)
      ..cubicTo(17.488, 14.583, 17.488, 11.418, 15.535, 9.465)
      ..cubicTo(13.583, 7.513, 10.417, 7.513, 8.465, 9.465)
      ..cubicTo(6.512, 11.418, 6.512, 14.583, 8.464, 16.536)
      ..moveTo(11, 13)
      ..cubicTo(11, 13.552, 11.448, 14, 12, 14)
      ..cubicTo(12.552, 14, 13, 13.552, 13, 13)
      ..cubicTo(13, 12.448, 12.552, 12, 12, 12)
      ..cubicTo(11.448, 12, 11, 12.448, 11, 13)
      ..close());

  static final badgeHd = TablerGlyph(Path()
      ..moveTo(3, 7)
      ..cubicTo(3, 5.895, 3.895, 5, 5, 5)
      ..lineTo(19, 5)
      ..cubicTo(20.105, 5, 21, 5.895, 21, 7)
      ..lineTo(21, 17)
      ..cubicTo(21, 18.105, 20.105, 19, 19, 19)
      ..lineTo(5, 19)
      ..cubicTo(3.895, 19, 3, 18.105, 3, 17)
      ..lineTo(3, 7)
      ..close()
      ..moveTo(14, 9)
      ..lineTo(14, 15)
      ..lineTo(15, 15)
      ..cubicTo(16.105, 15, 17, 14.105, 17, 13)
      ..lineTo(17, 11)
      ..cubicTo(17, 9.895, 16.105, 9, 15, 9)
      ..lineTo(14, 9)
      ..close()
      ..moveTo(7, 15)
      ..lineTo(7, 9)
      ..moveTo(10, 15)
      ..lineTo(10, 9)
      ..moveTo(7, 12)
      ..lineTo(10, 12));

  static final badge4k = TablerGlyph(Path()
      ..moveTo(3, 7)
      ..cubicTo(3, 5.895, 3.895, 5, 5, 5)
      ..lineTo(19, 5)
      ..cubicTo(20.105, 5, 21, 5.895, 21, 7)
      ..lineTo(21, 17)
      ..cubicTo(21, 18.105, 20.105, 19, 19, 19)
      ..lineTo(5, 19)
      ..cubicTo(3.895, 19, 3, 18.105, 3, 17)
      ..lineTo(3, 7)
      ..close()
      ..moveTo(7, 9)
      ..lineTo(7, 11)
      ..cubicTo(7, 11.552, 7.448, 12, 8, 12)
      ..lineTo(9, 12)
      ..moveTo(10, 9)
      ..lineTo(10, 15)
      ..moveTo(14, 9)
      ..lineTo(14, 15)
      ..moveTo(17, 9)
      ..lineTo(15, 12)
      ..lineTo(17, 15)
      ..moveTo(15, 12)
      ..lineTo(14, 12));

  static final badgeSd = TablerGlyph(Path()
      ..moveTo(3, 7)
      ..cubicTo(3, 5.895, 3.895, 5, 5, 5)
      ..lineTo(19, 5)
      ..cubicTo(20.105, 5, 21, 5.895, 21, 7)
      ..lineTo(21, 17)
      ..cubicTo(21, 18.105, 20.105, 19, 19, 19)
      ..lineTo(5, 19)
      ..cubicTo(3.895, 19, 3, 18.105, 3, 17)
      ..lineTo(3, 7)
      ..close()
      ..moveTo(14, 9)
      ..lineTo(14, 15)
      ..lineTo(15, 15)
      ..cubicTo(16.105, 15, 17, 14.105, 17, 13)
      ..lineTo(17, 11)
      ..cubicTo(17, 9.895, 16.105, 9, 15, 9)
      ..lineTo(14, 9)
      ..close()
      ..moveTo(7, 14.25)
      ..cubicTo(7, 14.664, 7.336, 15, 7.75, 15)
      ..lineTo(9, 15)
      ..cubicTo(9.552, 15, 10, 14.552, 10, 14)
      ..lineTo(10, 13)
      ..cubicTo(10, 12.448, 9.552, 12, 9, 12)
      ..lineTo(8, 12)
      ..cubicTo(7.448, 12, 7, 11.552, 7, 11)
      ..lineTo(7, 10)
      ..cubicTo(7, 9.448, 7.448, 9, 8, 9)
      ..lineTo(9.25, 9)
      ..cubicTo(9.664, 9, 10, 9.336, 10, 9.75));

  static final gauge = TablerGlyph(Path()
      ..moveTo(3, 12)
      ..cubicTo(3, 16.971, 7.029, 21, 12, 21)
      ..cubicTo(16.971, 21, 21, 16.971, 21, 12)
      ..cubicTo(21, 7.029, 16.971, 3, 12, 3)
      ..cubicTo(7.029, 3, 3, 7.029, 3, 12)
      ..close()
      ..moveTo(11, 12)
      ..cubicTo(11, 12.552, 11.448, 13, 12, 13)
      ..cubicTo(12.552, 13, 13, 12.552, 13, 12)
      ..cubicTo(13, 11.448, 12.552, 11, 12, 11)
      ..cubicTo(11.448, 11, 11, 11.448, 11, 12)
      ..close()
      ..moveTo(13.41, 10.59)
      ..lineTo(16, 8)
      ..moveTo(7, 12)
      ..cubicTo(7, 9.239, 9.239, 7, 12, 7));

  static final waveSine = TablerGlyph(Path()
      ..moveTo(21, 12)
      ..lineTo(19, 12)
      ..cubicTo(18.106, 12, 17.338, 11.143, 17.239, 10)
      ..cubicTo(16.943, 6.55, 16.49, 4, 14.49, 4)
      ..cubicTo(12.49, 4, 11.99, 7.582, 11.99, 12)
      ..cubicTo(11.99, 16.418, 11.49, 20, 9.49, 20)
      ..cubicTo(7.49, 20, 7.038, 17.453, 6.741, 14)
      ..cubicTo(6.641, 12.853, 5.874, 12, 4.978, 12)
      ..lineTo(2.978, 12));

  static final sunHigh = TablerGlyph(Path()
      ..moveTo(14.828, 14.828)
      ..cubicTo(15.868, 13.824, 16.285, 12.336, 15.919, 10.938)
      ..cubicTo(15.553, 9.539, 14.461, 8.447, 13.062, 8.081)
      ..cubicTo(11.664, 7.715, 10.176, 8.132, 9.172, 9.172)
      ..cubicTo(7.656, 10.742, 7.678, 13.236, 9.221, 14.779)
      ..cubicTo(10.764, 16.322, 13.258, 16.344, 14.828, 14.828)
      ..close()
      ..moveTo(6.343, 17.657)
      ..lineTo(4.929, 19.071)
      ..moveTo(6.343, 6.343)
      ..lineTo(4.929, 4.929)
      ..moveTo(17.657, 6.343)
      ..lineTo(19.071, 4.929)
      ..moveTo(17.657, 17.657)
      ..lineTo(19.071, 19.071)
      ..moveTo(4, 12)
      ..lineTo(2, 12)
      ..moveTo(12, 4)
      ..lineTo(12, 2)
      ..moveTo(20, 12)
      ..lineTo(22, 12)
      ..moveTo(12, 20)
      ..lineTo(12, 22));

  static final shieldCheck = TablerGlyph(Path()
      ..moveTo(11.46, 20.846)
      ..arcToPoint(Offset(3.5, 6), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: true)
      ..arcToPoint(Offset(12, 3), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: false)
      ..arcToPoint(Offset(20.5, 6), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: false)
      ..arcToPoint(Offset(20.41, 13.06), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: true)
      ..moveTo(15, 19)
      ..lineTo(17, 21)
      ..lineTo(21, 17));

  static final fileText = TablerGlyph(Path()
      ..moveTo(14, 3)
      ..lineTo(14, 7)
      ..arcToPoint(Offset(15, 8), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: false)
      ..lineTo(19, 8)
      ..moveTo(17, 21)
      ..lineTo(7, 21)
      ..arcToPoint(Offset(5, 19), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(5, 5)
      ..arcToPoint(Offset(7, 3), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(14, 3)
      ..lineTo(19, 8)
      ..lineTo(19, 19)
      ..arcToPoint(Offset(17, 21), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..close()
      ..moveTo(9, 9)
      ..lineTo(10, 9)
      ..moveTo(9, 13)
      ..lineTo(15, 13)
      ..moveTo(9, 17)
      ..lineTo(15, 17));

  static final shield = TablerGlyph(Path()
      ..moveTo(12, 3)
      ..arcToPoint(Offset(20.5, 6), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: false)
      ..arcToPoint(Offset(12, 21), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: true)
      ..arcToPoint(Offset(3.5, 6), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: true)
      ..arcToPoint(Offset(12, 3), radius: Radius.elliptical(12, 12), rotation: 0, largeArc: false, clockwise: false));

  static final chartBar = TablerGlyph(Path()
      ..moveTo(3, 13)
      ..arcToPoint(Offset(4, 12), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(8, 12)
      ..arcToPoint(Offset(9, 13), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(9, 19)
      ..arcToPoint(Offset(8, 20), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(4, 20)
      ..arcToPoint(Offset(3, 19), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..close()
      ..moveTo(15, 9)
      ..arcToPoint(Offset(16, 8), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(20, 8)
      ..arcToPoint(Offset(21, 9), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(21, 19)
      ..arcToPoint(Offset(20, 20), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(16, 20)
      ..arcToPoint(Offset(15, 19), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..close()
      ..moveTo(9, 5)
      ..arcToPoint(Offset(10, 4), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(14, 4)
      ..arcToPoint(Offset(15, 5), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(15, 19)
      ..arcToPoint(Offset(14, 20), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(10, 20)
      ..arcToPoint(Offset(9, 19), radius: Radius.elliptical(1, 1), rotation: 0, largeArc: false, clockwise: true)
      ..close()
      ..moveTo(4, 20)
      ..lineTo(18, 20));

  static final scale = TablerGlyph(Path()
      ..moveTo(7, 20)
      ..lineTo(17, 20)
      ..moveTo(6, 6)
      ..lineTo(12, 5)
      ..lineTo(18, 6)
      ..moveTo(12, 3)
      ..lineTo(12, 20)
      ..moveTo(9, 12)
      ..lineTo(6, 6)
      ..lineTo(3, 12)
      ..arcToPoint(Offset(9, 12), radius: Radius.elliptical(3, 3), rotation: 0, largeArc: false, clockwise: false)
      ..moveTo(21, 12)
      ..lineTo(18, 6)
      ..lineTo(15, 12)
      ..arcToPoint(Offset(21, 12), radius: Radius.elliptical(3, 3), rotation: 0, largeArc: false, clockwise: false));

  static final mail = TablerGlyph(Path()
      ..moveTo(3, 7)
      ..arcToPoint(Offset(5, 5), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(19, 5)
      ..arcToPoint(Offset(21, 7), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(21, 17)
      ..arcToPoint(Offset(19, 19), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(5, 19)
      ..arcToPoint(Offset(3, 17), radius: Radius.elliptical(2, 2), rotation: 0, largeArc: false, clockwise: true)
      ..lineTo(3, 7)
      ..close()
      ..moveTo(3, 7)
      ..lineTo(12, 13)
      ..lineTo(21, 7));

  static final circleCheck = TablerGlyph(Path()
      ..moveTo(12, 12)
      ..moveTo(3, 12)
      ..arcToPoint(Offset(21, 12), radius: Radius.elliptical(9, 9), rotation: 0, largeArc: true, clockwise: false)
      ..arcToPoint(Offset(3, 12), radius: Radius.elliptical(9, 9), rotation: 0, largeArc: true, clockwise: false)
      ..moveTo(9, 12)
      ..lineTo(11, 14)
      ..lineTo(15, 10));

  static final circleX = TablerGlyph(Path()
      ..moveTo(12, 12)
      ..moveTo(3, 12)
      ..arcToPoint(Offset(21, 12), radius: Radius.elliptical(9, 9), rotation: 0, largeArc: true, clockwise: false)
      ..arcToPoint(Offset(3, 12), radius: Radius.elliptical(9, 9), rotation: 0, largeArc: true, clockwise: false)
      ..moveTo(10, 10)
      ..lineTo(14, 14)
      ..moveTo(14, 10)
      ..lineTo(10, 14));

  static final chevronRight = TablerGlyph(Path()
      ..moveTo(9, 6)
      ..lineTo(15, 12)
      ..lineTo(9, 18));
}

class TablerIcon extends StatelessWidget {
  final TablerGlyph glyph;
  final double size;
  final Color color;
  const TablerIcon(this.glyph,
      {super.key, this.size = 24, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _TablerPainter(glyph.path, color)),
      );
}

class _TablerPainter extends CustomPainter {
  final Path path;
  final Color color;
  _TablerPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s, s);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TablerPainter o) => o.path != path || o.color != color;
}
