// Local scan history (sqflite) plus the downscaled photos in app-private storage.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/scan_record.dart';
import '../core/treatment.dart';

/// Tentative cap from the spec; oldest scans and their photos are dropped.
const kHistoryCap = 500;

class ScanRepository {
  ScanRepository._(this._db, this._photoDir);

  final Database _db;
  final Directory _photoDir;

  /// [dbPath] and [photoDir] are for tests; the app uses the defaults.
  static Future<ScanRepository> open({@visibleForTesting String? dbPath, @visibleForTesting Directory? photoDir}) async {
    final db = await openDatabase(
      dbPath ?? p.join(await getDatabasesPath(), 'cropshield.db'),
      version: 3,
      onCreate: (db, _) async {
        await db.execute('''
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
          synced INTEGER NOT NULL DEFAULT 0,
          session_id INTEGER
        )''');
        await _createTreatments(db);
      },
      // v2: spray log and follow-up reminders.
      onUpgrade: (db, from, _) async {
        if (from < 2) await _createTreatments(db);
        // v3: leaves checked together (multi-leaf field check).
        if (from < 3) await db.execute('ALTER TABLE scans ADD COLUMN session_id INTEGER');
      },
    );
    final dir = photoDir ?? Directory(p.join((await getApplicationDocumentsDirectory()).path, 'scans'));
    await dir.create(recursive: true);
    return ScanRepository._(db, dir);
  }

  static Future<void> _createTreatments(Database db) => db.execute('''
        CREATE TABLE treatments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          scan_id INTEGER NOT NULL REFERENCES scans(id) ON DELETE CASCADE,
          timestamp INTEGER NOT NULL,
          action TEXT NOT NULL,
          product TEXT NOT NULL DEFAULT '',
          note TEXT NOT NULL DEFAULT '',
          follow_up_at INTEGER,
          follow_up_done INTEGER NOT NULL DEFAULT 0,
          synced INTEGER NOT NULL DEFAULT 0
        )''');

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

  Future<ScanRecord?> byId(int id) async {
    final rows = await _db.query('scans', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : ScanRecord.fromRow(rows.first);
  }

  /// Every leaf of a field check, first leaf first.
  Future<List<ScanRecord>> session(int sessionId) async => [
        for (final row in await _db.query('scans',
            where: 'session_id = ? OR id = ?', whereArgs: [sessionId, sessionId], orderBy: 'timestamp'))
          ScanRecord.fromRow(row)
      ];

  /// Makes [scan] the first leaf of a field check; returns the session id.
  Future<int> startSession(ScanRecord scan) async {
    if (scan.sessionId != null) return scan.sessionId!;
    await _db.update('scans', {'session_id': scan.id}, where: 'id = ?', whereArgs: [scan.id]);
    return scan.id!;
  }

  Future<Treatment> addTreatment(Treatment t) async {
    final id = await _db.insert('treatments', t.toRow());
    return Treatment.fromRow({...t.toRow(), 'id': id});
  }

  Future<List<Treatment>> treatmentsFor(int scanId) async => [
        for (final row
            in await _db.query('treatments', where: 'scan_id = ?', whereArgs: [scanId], orderBy: 'timestamp DESC'))
          Treatment.fromRow(row)
      ];

  /// Every treatment, grouped by the scan it belongs to.
  Future<Map<int, List<Treatment>>> treatmentsByScan() async {
    final out = <int, List<Treatment>>{};
    for (final row in await _db.query('treatments', orderBy: 'timestamp DESC')) {
      final t = Treatment.fromRow(row);
      out.putIfAbsent(t.scanId, () => []).add(t);
    }
    return out;
  }

  /// Follow-ups whose day has come, oldest first, with the scan they follow.
  Future<List<(Treatment, ScanRecord)>> dueFollowUps(DateTime now) async {
    final rows = await _db.query('treatments',
        where: 'follow_up_at IS NOT NULL AND follow_up_done = 0 AND follow_up_at <= ?',
        whereArgs: [now.millisecondsSinceEpoch],
        orderBy: 'follow_up_at');
    final out = <(Treatment, ScanRecord)>[];
    for (final row in rows) {
      final t = Treatment.fromRow(row);
      final scan = await byId(t.scanId);
      if (scan != null) out.add((t, scan));
    }
    return out;
  }

  Future<void> setFollowUpDone(int treatmentId) =>
      _db.update('treatments', {'follow_up_done': 1}, where: 'id = ?', whereArgs: [treatmentId]);

  Future<void> _prune() async {
    final old = await _db.query('scans',
        columns: ['id', 'photo_path'], orderBy: 'timestamp DESC', limit: -1, offset: kHistoryCap);
    for (final row in old) {
      final path = row['photo_path'] as String?;
      if (path != null) {
        final f = File(path);
        if (await f.exists()) await f.delete();
      }
      await _db.delete('treatments', where: 'scan_id = ?', whereArgs: [row['id']]);
      await _db.delete('scans', where: 'id = ?', whereArgs: [row['id']]);
    }
  }
}
