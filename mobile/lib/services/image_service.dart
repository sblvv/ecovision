import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Подготовка и хранение фотографий.
class ImageService {
  ImageService._();
  static final ImageService instance = ImageService._();

  /// Сжимает фото перед отправкой: не больше ~1600 px по длинной стороне,
  /// JPEG 85%. Учитывает EXIF-поворот. Выполняется в нативном коде,
  /// не блокируя UI-поток.
  Future<Uint8List> prepareForUpload(String path) async {
    final result = await FlutterImageCompress.compressWithFile(
      path,
      minWidth: 1600,
      minHeight: 1600,
      quality: 85,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
      keepExif: false,
    );
    if (result != null && result.isNotEmpty) return result;
    return File(path).readAsBytes();
  }

  Future<Directory> _plantsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'plants'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Сохраняет фото растения в личную папку приложения (для коллекции офлайн).
  Future<String> savePlantPhoto(Uint8List jpegBytes) async {
    final dir = await _plantsDir();
    final file = File(p.join(dir.path, 'plant_${DateTime.now().microsecondsSinceEpoch}.jpg'));
    await file.writeAsBytes(jpegBytes, flush: true);
    return file.path;
  }

  Future<void> deletePhoto(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> deleteAllPhotos() async {
    try {
      final dir = await _plantsDir();
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}
