import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// sqflite mirror of the Room `StationDatabase` (schema v3). Table, column
/// names and indices match the Kotlin app, so an upgrade from the native app
/// (same application id, same `radio_india_stations.db` file) would keep
/// every favourite and all listening history.
class StationDatabase {
  StationDatabase._();

  static const _dbFileName = 'radio_india_stations.db';
  static Database? _instance;

  static Future<Database> get() async {
    _instance ??= await _open();
    return _instance!;
  }

  static Future<Database> _open() async {
    final databasesPath = await getDatabasesPath();
    return openDatabase(
      '$databasesPath/$_dbFileName',
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS native_stations (
            url TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            artworkUrl TEXT NOT NULL DEFAULT '',
            isFavorite INTEGER NOT NULL DEFAULT 0,
            lastPlayedAt INTEGER NOT NULL DEFAULT 0,
            region TEXT NOT NULL DEFAULT '',
            language TEXT NOT NULL DEFAULT '',
            genre TEXT NOT NULL DEFAULT '',
            resolvedStreamUrl TEXT NOT NULL DEFAULT ''
          )
        ''');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_stations_fav_title ON native_stations(isFavorite, title)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_stations_recent ON native_stations(lastPlayedAt)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_stations_filters ON native_stations(region, language, genre)');
      },
    );
  }

  static Future<List<Station>> all() async {
    final db = await get();
    final rows = await db.query('native_stations');
    return rows.map(Station.fromMap).toList();
  }

  static Future<List<Station>> favorites() async {
    final db = await get();
    final rows = await db.query('native_stations',
        where: 'isFavorite = ?', whereArgs: [1]);
    return rows.map(Station.fromMap).toList();
  }

  static Future<List<Station>> recent({int limit = 20}) async {
    final db = await get();
    final rows = await db.query('native_stations',
        orderBy: 'lastPlayedAt DESC', limit: limit);
    return rows.map(Station.fromMap).toList();
  }

  static Future<Station?> findByUrl(String url) async {
    final db = await get();
    final rows =
        await db.query('native_stations', where: 'url = ?', whereArgs: [url]);
    return rows.isEmpty ? null : Station.fromMap(rows.first);
  }

  static Future<void> upsert(Station station) async {
    final db = await get();
    await db.insert('native_stations', station.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> removeFavorite(String url) async {
    final db = await get();
    await db.update('native_stations', {'isFavorite': 0},
        where: 'url = ?', whereArgs: [url]);
  }

  static Future<void> deleteIfUnused(String url) async {
    final db = await get();
    await db.delete('native_stations',
        where: 'url = ? AND isFavorite = 0 AND lastPlayedAt = 0',
        whereArgs: [url]);
  }

  static Future<void> delete(String url) async {
    final db = await get();
    await db.delete('native_stations', where: 'url = ?', whereArgs: [url]);
  }

  static Future<void> deleteByUrls(List<String> urls) async {
    if (urls.isEmpty) return;
    final db = await get();
    final placeholders = List.filled(urls.length, '?').join(',');
    await db.delete('native_stations',
        where: 'url IN ($placeholders)', whereArgs: urls);
  }
}
