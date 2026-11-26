// One scan, stored locally in a sync-ready shape (spec section 5).
// `synced` exists so Phase 3 cloud sync needs no migration.

import 'dart:convert';

import 'decision_policy.dart';

class ScanRecord {
  const ScanRecord({
    this.id,
    required this.timestamp,
    required this.crop,
    required this.top1Class,
    required this.top1Prob,
    required this.top3,
    required this.band,
    required this.outcome,
    required this.modelVersion,
    this.watchFor,
    this.photoPath,
    this.lat,
    this.lon,
    this.userFlag,
    this.synced = false,
    this.sessionId,
  });

  final int? id;
  final DateTime timestamp;
  final String crop;
  final String top1Class;
  final double top1Prob;
  final List<Ranked> top3;
  final Band band;
  final Outcome outcome;
  final String modelVersion;
  final String? watchFor;
  final String? photoPath;
  final double? lat;
  final double? lon;

  /// Null = not answered, true = farmer said correct, false = wrong.
  final bool? userFlag;
  final bool synced;

  /// Leaves checked together share this (the first leaf's id); null = single leaf.
  final int? sessionId;

  Decision toDecision() => Decision(outcome: outcome, band: band, ranked: top3, watchFor: watchFor);

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'crop': crop,
        'top1_class': top1Class,
        'top1_prob': top1Prob,
        'top3_json': jsonEncode([for (final r in top3) r.toJson()]),
        'band': band.name,
        'outcome': outcome.name,
        'watch_for': watchFor,
        'model_version': modelVersion,
        'photo_path': photoPath,
        'lat': lat,
        'lon': lon,
        'user_flag': userFlag == null ? null : (userFlag! ? 1 : 0),
        'synced': synced ? 1 : 0,
        'session_id': sessionId,
      };

  factory ScanRecord.fromRow(Map<String, Object?> r) => ScanRecord(
        id: r['id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int),
        crop: r['crop'] as String,
        top1Class: r['top1_class'] as String,
        top1Prob: (r['top1_prob'] as num).toDouble(),
        top3: [
          for (final j in jsonDecode(r['top3_json'] as String) as List) Ranked.fromJson(j as Map<String, dynamic>)
        ],
        band: Band.values.byName(r['band'] as String),
        outcome: Outcome.values.byName(r['outcome'] as String),
        watchFor: r['watch_for'] as String?,
        modelVersion: r['model_version'] as String,
        photoPath: r['photo_path'] as String?,
        lat: (r['lat'] as num?)?.toDouble(),
        lon: (r['lon'] as num?)?.toDouble(),
        userFlag: r['user_flag'] == null ? null : r['user_flag'] == 1,
        synced: r['synced'] == 1,
        sessionId: r['session_id'] as int?,
      );

  ScanRecord copyWith({int? id, bool? userFlag, int? sessionId}) => ScanRecord(
        id: id ?? this.id,
        timestamp: timestamp,
        crop: crop,
        top1Class: top1Class,
        top1Prob: top1Prob,
        top3: top3,
        band: band,
        outcome: outcome,
        modelVersion: modelVersion,
        watchFor: watchFor,
        photoPath: photoPath,
        lat: lat,
        lon: lon,
        userFlag: userFlag ?? this.userFlag,
        synced: synced,
        sessionId: sessionId ?? this.sessionId,
      );
}
