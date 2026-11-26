import 'dart:io';

import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/field_report.dart';
import 'package:cropshield/core/scan_record.dart';
import 'package:cropshield/core/strings.dart';
import 'package:cropshield/core/treatment.dart';
import 'package:flutter_test/flutter_test.dart';

ScanRecord scan(int id, DateTime t, String crop, String label, {Outcome outcome = Outcome.diagnosis, bool? flag}) =>
    ScanRecord(
      id: id,
      timestamp: t,
      crop: crop,
      top1Class: label,
      top1Prob: 0.9,
      top3: [Ranked(label, 0.9)],
      band: Band.high,
      outcome: outcome,
      modelVersion: 'test-v1',
      userFlag: flag,
    );

void main() {
  final en = File('assets/i18n/en.json').readAsStringSync();
  final s = Strings.fromJson('en', en, en);
  String name(String l) => {'maize_rust': 'Maize rust', 'maize_healthy': 'Healthy maize', 'bean_rust': 'Bean rust'}[l]!;

  group('Treatment', () {
    final now = DateTime(2026, 11, 26, 9);
    Treatment t({DateTime? at, bool done = false}) =>
        Treatment(scanId: 1, timestamp: now, action: TreatmentAction.sprayed, followUpAt: at, followUpDone: done);

    test('is due on or after the follow-up time, until done', () {
      expect(t(at: now).isDue(now), isTrue);
      expect(t(at: now.subtract(const Duration(days: 2))).isDue(now), isTrue);
      expect(t(at: now.add(const Duration(minutes: 1))).isDue(now), isFalse);
      expect(t(at: now, done: true).isDue(now), isFalse);
      expect(t().isDue(now), isFalse);
    });

    test('survives a database round trip', () {
      final a = Treatment(
        id: 4,
        scanId: 9,
        timestamp: now,
        action: TreatmentAction.removedPlants,
        product: '',
        note: 'two rows',
        followUpAt: now.add(const Duration(days: 7)),
      );
      final b = Treatment.fromRow(a.toRow());
      expect(b.toRow(), a.toRow());
    });

    test('unknown stored action reads as other, not a crash', () {
      final row = Treatment(scanId: 1, timestamp: now, action: TreatmentAction.sprayed).toRow()..['action'] = 'burnt';
      expect(Treatment.fromRow(row).action, TreatmentAction.other);
    });

    test('every action has a UI string', () {
      for (final a in TreatmentAction.values) {
        expect(s.t('treat_${a.name}'), isNot('treat_${a.name}'));
      }
    });
  });

  group('field report', () {
    final scans = [
      scan(1, DateTime(2026, 11, 1), 'maize', 'maize_rust', flag: true),
      scan(2, DateTime(2026, 11, 20), 'maize', 'maize_rust'),
      scan(3, DateTime(2026, 11, 21), 'maize', 'maize_healthy', outcome: Outcome.unsure),
      scan(4, DateTime(2026, 11, 22), 'bean', 'bean_rust', flag: false),
      scan(5, DateTime(2026, 9, 1), 'bean', 'bean_rust'), // outside the period
    ];
    final treatments = {
      2: [
        Treatment(scanId: 2, timestamp: DateTime(2026, 11, 20), action: TreatmentAction.sprayed, product: 'Mancozeb'),
      ],
    };
    final report = buildFieldReport(
      scans: scans,
      treatments: treatments,
      s: s,
      name: name,
      from: DateTime(2026, 10, 28),
      to: DateTime(2026, 11, 26),
      modelVersion: 'test-v1',
    );

    test('covers only the period, newest first', () {
      expect(report, contains('2026-10-28 to 2026-11-26: 4 scans'));
      expect(report, isNot(contains('2026-09-01')));
      expect(report.indexOf('2026-11-22'), lessThan(report.indexOf('2026-11-01')));
    });

    test('summarises results per crop, unsure counted as Not sure', () {
      expect(report, contains('Maize: Maize rust x2, Not sure x1'));
      expect(report, contains('Beans: Bean rust x1'));
    });

    test('lists the farmer feedback and the spray log', () {
      expect(report, contains('farmer says correct'));
      expect(report, contains('farmer says wrong'));
      expect(report, contains('2026-11-20: Sprayed - Mancozeb'));
      expect(report, contains('model test-v1'));
    });

    test('an empty period says so', () {
      final empty = buildFieldReport(
        scans: scans,
        treatments: const {},
        s: s,
        name: name,
        from: DateTime(2025, 1, 1),
        to: DateTime(2025, 1, 31),
        modelVersion: 'test-v1',
      );
      expect(empty, contains('No scans in this period.'));
    });
  });
}
