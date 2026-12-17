import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../navigation/app_navigator.dart';
import 'camera_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/glass.dart';

/// Предпросмотр снимка: «Повторить» или «Распознать».
class PhotoPreviewScreen extends StatelessWidget {
  const PhotoPreviewScreen({super.key, required this.imagePath, this.fromGallery = false});

  final String imagePath;
  final bool fromGallery;

  Future<void> _retake(BuildContext context) async {
    if (fromGallery) {
      try {
        final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
        if (file == null || !context.mounted) return;
        await AppNavigator.openPreview(context, file.path, replace: true);
      } catch (_) {}
    } else {
      await Navigator.of(context).pushReplacement(AppNavigator.route(const CameraScreen(), fullscreen: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.black),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Image.file(File(imagePath), fit: BoxFit.contain, errorBuilder: (_, __, ___) {
                return const Center(
                    child: Text('Не удалось открыть изображение', style: TextStyle(color: Colors.white70)));
              }),
            ),
            Positioned(
              top: pad.top + 12,
              left: 16,
              child: GlassIconButton(
                  icon: Icons.arrow_back_rounded, dark: true, tooltip: 'Назад', onTap: () => Navigator.pop(context)),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: pad.bottom + 24,
              child: Row(
                children: [
                  Expanded(
                    child: GlassButton(
                      label: fromGallery ? 'Другое фото' : 'Повторить',
                      icon: fromGallery ? Icons.photo_library_outlined : Icons.refresh_rounded,
                      color: Colors.white,
                      blur: true,
                      onTap: () => _retake(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Распознать',
                      icon: Icons.auto_awesome_rounded,
                      height: 56,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        AppNavigator.identify(context, imagePath);
                      },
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
}
