import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Светлый фон с размытыми зелёными световыми пятнами.
/// Пятна рисуются радиальными градиентами — это дешевле, чем blur.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _AmbientPainter()))),
        child,
      ],
    );
  }
}

class _AmbientPainter extends CustomPainter {
  const _AmbientPainter();

  void _spot(Canvas canvas, Offset c, double r, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.o(0)]).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF2F8F1), AppColors.milk, Color(0xFFF4F8F2)],
        ).createShader(Offset.zero & size),
    );
    _spot(canvas, Offset(w * 0.95, h * 0.06), w * 0.75, AppColors.softGreen.o(0.45));
    _spot(canvas, Offset(-w * 0.15, h * 0.42), w * 0.7, AppColors.mint.o(0.9));
    _spot(canvas, Offset(w * 0.85, h * 0.78), w * 0.6, AppColors.softGreen.o(0.25));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
