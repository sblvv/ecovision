import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/saved_plant.dart';
import '../services/image_service.dart';

enum SortOrder { newest, oldest }

/// Локальная коллекция растений (SQLite). Работает полностью офлайн.
class PlantDatabase extends ChangeNotifier {
  PlantDatabase._();
  static final PlantDatabase instance = PlantDatabase._();

  static const _table = 'plants';
  Database? _db;

  Future<void> init() async {
    final path = p.join(await getDatabasesPath(), 'ecovision.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            russian_name TEXT,
            scientific_name TEXT NOT NULL,
            photo_path TEXT NOT NULL,
            recognized_at INTEGER NOT NULL,
            score REAL NOT NULL,
            details_json TEXT NOT NULL,
            raw_json TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX idx_plants_date ON $_table(recognized_at)');
      },
    );
  }

  Database get _database {
    final db = _db;
    if (db == null) throw StateError('PlantDatabase не инициализирована');
    return db;
  }

  Future<int> insert(SavedPlant plant) async {
    final id = await _database.insert(_table, plant.toRow());
    notifyListeners();
    return id;
  }

  /// Все растения. Фильтрация по названию выполняется в Dart, потому что
  /// встроенная в SQLite функция LOWER() не работает с кириллицей.
  Future<List<SavedPlant>> all({String query = '', SortOrder sort = SortOrder.newest, int? limit}) async {
    final q = query.trim().toLowerCase();
    final rows = await _database.query(
      _table,
      orderBy: 'recognized_at ${sort == SortOrder.newest ? 'DESC' : 'ASC'}',
      limit: q.isEmpty ? limit : null,
    );
    final result = <SavedPlant>[];
    for (final row in rows) {
      try {
        result.add(SavedPlant.fromRow(row));
      } catch (_) {
        // Повреждённая запись пропускается, коллекция продолжает работать.
      }
    }
    if (q.isEmpty) return result;
    final filtered = result
        .where((e) => (e.russianName ?? '').toLowerCase().contains(q) || e.scientificName.toLowerCase().contains(q))
        .toList();
    return limit == null ? filtered : filtered.take(limit).toList();
  }

  Future<int> count() async {
    final r = await _database.rawQuery('SELECT COUNT(*) AS c FROM $_table');
    return (r.first['c'] as int?) ?? 0;
  }

  Future<void> delete(SavedPlant plant) async {
    if (plant.id == null) return;
    await _database.delete(_table, where: 'id = ?', whereArgs: [plant.id]);
    await ImageService.instance.deletePhoto(plant.photoPath);
    notifyListeners();
  }

  Future<void> clear() async {
    await _database.delete(_table);
    await ImageService.instance.deleteAllPhotos();
    notifyListeners();
  }
}
