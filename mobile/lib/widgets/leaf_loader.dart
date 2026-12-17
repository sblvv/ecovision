import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Фирменная анимация распознавания: зелёный круг, расходящиеся волны
/// и «дышащий» лист. Без фиктивного процента выполнения.
class LeafLoader extends StatefulWidget {
  const LeafLoader({super.key, this.size = 210});

  final double size;

  @override
  State<LeafLoader> createState() => _LeafLoaderState();
}

class _LeafLoaderState extends State<LeafLoader> with TickerProviderStateMixin {
  late final AnimationController _appear =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _appear.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
      child: SizedBox(
        width: s,
        height: s,
        child: AnimatedBuilder(
          animation: Listenable.merge([_appear, _loop]),
          builder: (context, _) {
            final a = Curves.easeOutBack.transform(_appear.value).clamp(0.0, 1.2);
            final t = _loop.value;
            final breathe = 1 + 0.06 * math.sin(t * 2 * math.pi);
            return Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < 3; i++) _ripple((t + i / 3) % 1, s),
                Transform.scale(
                  scale: a * breathe,
                  child: Container(
                    width: s * 0.52,
                    height: s * 0.52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.scanGradient,
                      boxShadow: [
                        BoxShadow(color: AppColors.green.o(0.4), blurRadius: 34, offset: const Offset(0, 14)),
                      ],
                    ),
                    child: Transform.rotate(
                      angle: 0.18 * math.sin(t * 2 * math.pi),
                      child: Icon(Icons.eco_rounded, color: Colors.white, size: s * 0.26),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: t * 2 * math.pi,
                  child: SizedBox(
                    width: s * 0.66,
                    height: s * 0.66,
                    child: CustomPaint(painter: _ArcPainter(opacity: _appear.value)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _ripple(double p, double s) {
    final size = s * (0.5 + 0.5 * p);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.softGreen.o(0.28 * (1 - p)),
        border: Border.all(color: AppColors.softGreen.o(0.6 * (1 - p)), width: 1.2),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({required this.opacity});

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: [
        AppColors.green.o(0),
        AppColors.green.o(0.9 * opacity),
      ]).createShader(rect);
    canvas.drawArc(rect.deflate(2), 0, math.pi * 1.2, false, paint);
  }

  @override
  bool shouldRepaint(covariant _ArcPainter old) => old.opacity != opacity;
}
