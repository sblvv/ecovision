import 'package:flutter/material.dart';

/// Палитра EcoVision.
class AppColors {
  AppColors._();

  static const milk = Color(0xFFF7F9F5);
  static const white = Color(0xFFFFFFFF);
  static const softGreen = Color(0xFFA8D5B5);
  static const green = Color(0xFF4C9B70);
  static const darkGreen = Color(0xFF245B43);
  static const mint = Color(0xFFE3F1E7);
  static const grey = Color(0xFF89958D);

  static const text = Color(0xFF1C2B23);
  static const danger = Color(0xFFC0533F);
  static const warning = Color(0xFFD9922E);

  static const scanGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6DB88C), green, darkGreen],
  );
}

extension ColorOpacity on Color {
  /// Прозрачность без устаревших API (работает на всех версиях Flutter 3.x).
  Color o(double opacity) => withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
}
