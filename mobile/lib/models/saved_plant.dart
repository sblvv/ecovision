import 'dart:convert';

import 'plant_result.dart';

/// Растение из локальной коллекции (SQLite).
class SavedPlant {
  SavedPlant({
    this.id,
    required this.russianName,
    required this.scientificName,
    required this.photoPath,
    required this.recognizedAt,
    required this.score,
    required this.result,
  });

  final int? id;
  final String? russianName;
  final String scientificName;
  final String photoPath;
  final DateTime recognizedAt;
  final double score;

  /// Полный нормализованный ответ сервера: характеристики, варианты, источники.
  final IdentifyResult result;

  String get displayName => russianName ?? scientificName;

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'russian_name': russianName,
        'scientific_name': scientificName,
        'photo_path': photoPath,
        'recognized_at': recognizedAt.millisecondsSinceEpoch,
        'score': score,
        'details_json': jsonEncode(result.details.map((e) => e.toJson()).toList()),
        'raw_json': jsonEncode(result.toJson()),
      };

  factory SavedPlant.fromRow(Map<String, Object?> row) => SavedPlant(
        id: row['id'] as int?,
        russianName: row['russian_name'] as String?,
        scientificName: row['scientific_name'] as String,
        photoPath: row['photo_path'] as String,
        recognizedAt: DateTime.fromMillisecondsSinceEpoch(row['recognized_at'] as int),
        score: (row['score'] as num).toDouble(),
        result: IdentifyResult.fromJson(jsonDecode(row['raw_json'] as String) as Map<String, dynamic>),
      );
}
