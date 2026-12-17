import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/plant_result.dart';
import '../models/saved_plant.dart';
import '../screens/camera_screen.dart';
import '../screens/identify_screen.dart';
import '../screens/photo_preview_screen.dart';
import '../screens/plant_detail_screen.dart';
import '../widgets/common.dart';

/// Централизованные переходы между экранами.
class AppNavigator {
  AppNavigator._();

  static final navigatorKey = GlobalKey<NavigatorState>();

  /// Переключение вкладок нижней панели (устанавливается в MainShell).
  static void Function(int index)? switchTab;

  static Route<T> route<T>(Widget page, {bool fullscreen = false}) =>
      MaterialPageRoute<T>(builder: (_) => page, fullscreenDialog: fullscreen);

  static Future<void> openCamera(BuildContext context) =>
      Navigator.of(context).push(route(const CameraScreen(), fullscreen: true));

  static Future<void> pickFromGallery(BuildContext context) async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (file == null || !context.mounted) return;
      await Navigator.of(context).push(route(PhotoPreviewScreen(imagePath: file.path, fromGallery: true)));
    } catch (_) {
      if (context.mounted) {
        showToast(context, 'Не удалось открыть галерею. Проверьте разрешение на доступ к фото.',
            icon: Icons.error_outline_rounded);
      }
    }
  }

  static Future<void> openPreview(BuildContext context, String path, {bool replace = false}) {
    final r = route<void>(PhotoPreviewScreen(imagePath: path));
    return replace ? Navigator.of(context).pushReplacement(r) : Navigator.of(context).push(r);
  }

  static Future<void> identify(BuildContext context, String path) =>
      Navigator.of(context).pushReplacement(route(IdentifyScreen(imagePath: path)));

  static Future<void> showResult(BuildContext context, {required IdentifyResult result, required String imagePath}) =>
      Navigator.of(context)
          .pushReplacement(route(PlantDetailScreen.fromResult(result: result, imagePath: imagePath)));

  static Future<void> openSaved(BuildContext context, SavedPlant plant) =>
      Navigator.of(context).push(route(PlantDetailScreen.fromSaved(plant: plant)));

  static void goHomeAndTab(BuildContext context, int tab) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    switchTab?.call(tab);
  }
}
