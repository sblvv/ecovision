import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'glass.dart';

/// Логотип EcoVision: лист в градиентном круге.
class EcoLogo extends StatelessWidget {
  const EcoLogo({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.scanGradient,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [BoxShadow(color: AppColors.green.o(0.35), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Icon(Icons.eco_rounded, color: Colors.white, size: size * 0.58),
    );
  }
}

/// Фото из локального файла с аккуратной заглушкой, если файл недоступен.
class LocalPhoto extends StatelessWidget {
  const LocalPhoto({super.key, required this.path, this.fit = BoxFit.cover, this.cacheWidth});

  final String path;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => const PhotoPlaceholder(),
    );
  }
}

class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.mint, Color(0xFFD3EADB)]),
      ),
      child: const Center(child: Icon(Icons.local_florist_rounded, color: AppColors.green, size: 40)),
    );
  }
}

/// Сетевое изображение (эталонные фото Pl@ntNet) с плавным появлением.
class NetPhoto extends StatelessWidget {
  const NetPhoto({super.key, required this.url, this.fit = BoxFit.cover, this.cacheWidth});

  final String url;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: fit,
      cacheWidth: cacheWidth,
      frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
        opacity: frame == null && !sync ? 0 : 1,
        duration: const Duration(milliseconds: 300),
        child: child,
      ),
      errorBuilder: (context, error, stack) => const PhotoPlaceholder(),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700, color: AppColors.text, letterSpacing: -0.2)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Пустое или ошибочное состояние с иконкой листа.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.eco_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [AppColors.softGreen.o(0.55), AppColors.mint.o(0.2)]),
            ),
            child: Center(
              child: Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.o(0.85),
                  border: Border.all(color: Colors.white),
                ),
                child: Icon(icon, size: 44, color: AppColors.green),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.darkGreen)),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.grey)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 26),
            SizedBox(width: 260, child: PrimaryButton(label: actionLabel!, icon: Icons.photo_camera_rounded, onTap: onAction)),
          ],
        ],
      ),
    );
  }
}

/// Индикатор уверенности распознавания.
class ConfidenceBar extends StatelessWidget {
  const ConfidenceBar({super.key, required this.score, this.compact = false});

  final double score;
  final bool compact;

  Color get _color {
    if (score >= 0.6) return AppColors.green;
    if (score >= 0.3) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: score.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: compact ? 6 : 9,
          child: Stack(
            children: [
              Container(color: AppColors.mint),
              FractionallySizedBox(
                widthFactor: v,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [_color.o(0.7), _color]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.milk,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusL)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: Text(message, style: const TextStyle(color: AppColors.grey, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: destructive ? AppColors.danger : AppColors.green),
          child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showToast(BuildContext context, String message, {IconData icon = Icons.check_circle_rounded}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Row(children: [
      Icon(icon, color: AppColors.softGreen, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(message)),
    ]),
    duration: const Duration(seconds: 3),
  ));
}
