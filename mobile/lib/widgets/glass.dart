import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Стеклянная панель Liquid Glass.
///
/// [blur] = true включает настоящее размытие фона (BackdropFilter). Оно дорогое,
/// поэтому используется только там, где за панелью есть контент (навигация,
/// панели поверх фото). Для обычных карточек хватает полупрозрачной заливки.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppTheme.radiusM,
    this.blur = false,
    this.sigma = 18,
    this.opacity = 0.62,
    this.tint = Colors.white,
    this.borderOpacity = 0.7,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool blur;
  final double sigma;
  final double opacity;
  final Color tint;
  final double borderOpacity;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint.o(opacity + 0.12), tint.o(opacity - 0.08)],
        ),
        border: Border.all(color: Colors.white.o(borderOpacity), width: 1.1),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (blur) {
      content = BackdropFilter(filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: content);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: shadow
            ? [
                BoxShadow(color: AppColors.darkGreen.o(0.07), blurRadius: 30, offset: const Offset(0, 12)),
                BoxShadow(color: AppColors.darkGreen.o(0.04), blurRadius: 6, offset: const Offset(0, 2)),
              ]
            : null,
      ),
      child: ClipRRect(borderRadius: shape, child: content),
    );
  }
}

/// Анимация лёгкого «нажатия» для любых интерактивных элементов.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.96, this.onLongPress});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null) return;
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: widget.onTap == null ? 0.5 : 1,
          duration: const Duration(milliseconds: 200),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Основная кнопка: зелёный градиент, мягкая тень.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.icon, this.onTap, this.loading = false, this.height = 58});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Pressable(
        onTap: loading ? null : onTap,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            gradient: AppColors.scanGradient,
            borderRadius: BorderRadius.circular(AppTheme.radiusM),
            boxShadow: [BoxShadow(color: AppColors.green.o(0.35), blurRadius: 22, offset: const Offset(0, 10))],
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(
                  width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, color: Colors.white, size: 22), const SizedBox(width: 10)],
                    Flexible(
                      child: Text(label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w700, letterSpacing: 0.1)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Второстепенная стеклянная кнопка.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.icon,
    this.onTap,
    this.color = AppColors.darkGreen,
    this.height = 56,
    this.blur = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final double height;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Glass(
            blur: blur,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            radius: AppTheme.radiusM,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 21),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 15)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Круглая стеклянная кнопка-иконка (назад, закрыть, вспышка).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.dark = false,
    this.size = 46,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = Pressable(
      onTap: onTap,
      scale: 0.9,
      child: SizedBox(
        width: size,
        height: size,
        child: Glass(
          blur: true,
          sigma: 14,
          padding: EdgeInsets.zero,
          radius: size / 2,
          tint: dark ? Colors.black : Colors.white,
          opacity: dark ? 0.32 : 0.62,
          borderOpacity: dark ? 0.25 : 0.7,
          shadow: !dark,
          child: Center(child: Icon(icon, color: dark ? Colors.white : AppColors.darkGreen, size: size * 0.48)),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: tooltip,
      child: tooltip == null ? button : Tooltip(message: tooltip!, child: button),
    );
  }
}
