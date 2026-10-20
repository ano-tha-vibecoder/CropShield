// Local scan history (sqflite) plus the downscaled photos in app-private storage.

import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/scan_record.dart';

/// Tentative cap from the spec; oldest scans and their photos are dropped.
const kHistoryCap = 500;

class ScanRepository {
  ScanRepository._(this._db, this._photoDir);

  final Database _db;
  final Directory _photoDir;

  static Future<ScanRepository> open() async {
    final db = await openDatabase(
      p.join(await getDatabasesPath(), 'cropshield.db'),
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE scans (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          timestamp INTEGER NOT NULL,
          crop TEXT NOT NULL,
          top1_class TEXT NOT NULL,
          top1_prob REAL NOT NULL,
          top3_json TEXT NOT NULL,
          band TEXT NOT NULL,
          outcome TEXT NOT NULL,
          watch_for TEXT,
          model_version TEXT NOT NULL,
          photo_path TEXT,
          lat REAL,
          lon REAL,
          user_flag INTEGER,
          synced INTEGER NOT NULL DEFAULT 0
        )'''),
    );
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'scans'));
    await dir.create(recursive: true);
    return ScanRepository._(db, dir);
  }

  Future<String> savePhoto(Uint8List jpeg, DateTime when) async {
    final file = File(p.join(_photoDir.path, '${when.millisecondsSinceEpoch}.jpg'));
    await file.writeAsBytes(jpeg, flush: true);
    return file.path;
  }

  Future<ScanRecord> insert(ScanRecord r) async {
    final id = await _db.insert('scans', r.toRow());
    await _prune();
    return r.copyWith(id: id);
  }

  Future<List<ScanRecord>> all() async =>
      [for (final row in await _db.query('scans', orderBy: 'timestamp DESC')) ScanRecord.fromRow(row)];

  Future<void> setFlag(int id, bool correct) =>
      _db.update('scans', {'user_flag': correct ? 1 : 0}, where: 'id = ?', whereArgs: [id]);

  Future<void> _prune() async {
    final old = await _db.query('scans',
        columns: ['id', 'photo_path'], orderBy: 'timestamp DESC', limit: -1, offset: kHistoryCap);
    for (final row in old) {
      final path = row['photo_path'] as String?;
      if (path != null) {
        final f = File(path);
        if (await f.exists()) await f.delete();
      }
      await _db.delete('scans', where: 'id = ?', whereArgs: [row['id']]);
    }
  }
}
