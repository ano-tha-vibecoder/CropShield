import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/field_check.dart';
import 'package:cropshield/core/scan_record.dart';
import 'package:flutter_test/flutter_test.dart';

Decision leaf(String label, {double p = 0.9, Outcome outcome = Outcome.diagnosis, String? second, String? watch}) =>
    Decision(
      outcome: outcome,
      band: outcome == Outcome.unsure ? Band.low : Band.high,
      ranked: [Ranked(label, p), Ranked(second ?? 'maize_healthy', 1 - p)],
      watchFor: watch,
    );

void main() {
  test('counts leaves, never averages: one rusty leaf among healthy ones still says rust', () {
    final sum = FieldCheckSummary.of([
      leaf('maize_healthy', p: 0.99),
      leaf('maize_healthy', p: 0.99),
      leaf('maize_rust', p: 0.8),
    ]);
    expect(sum.verdict, FieldVerdict.disease);
    expect(sum.main!.labels, ['maize_rust']);
    expect(sum.main!.leaves, 1);
    expect((sum.leaves, sum.diseased, sum.healthy, sum.unsure), (3, 1, 2, 0));
  });

  test('the most widespread disease leads; ties go to the surer one', () {
    final sum = FieldCheckSummary.of([
      leaf('maize_rust', p: 0.8),
      leaf('maize_streak_virus', p: 0.95),
      leaf('maize_streak_virus', p: 0.9),
      leaf('maize_rust', p: 0.8),
      leaf('maize_lethal_necrosis', p: 0.99),
    ]);
    expect(sum.findings.map((f) => (f.labels.single, f.leaves)).toList(), [
      ('maize_streak_virus', 2),
      ('maize_rust', 2),
      ('maize_lethal_necrosis', 1),
    ]);
  });

  test('a confusion pair is one finding, whichever label came first', () {
    final sum = FieldCheckSummary.of([
      leaf('bean_rust', outcome: Outcome.confusionPair, second: 'bean_angular_leaf_spot'),
      leaf('bean_angular_leaf_spot', outcome: Outcome.confusionPair, second: 'bean_rust'),
    ]);
    expect(sum.findings.single.labels, ['bean_angular_leaf_spot', 'bean_rust']);
    expect(sum.findings.single.leaves, 2);
  });

  test('unsure leaves are left out, not counted as healthy', () {
    final sum = FieldCheckSummary.of([
      leaf('maize_healthy', p: 0.99),
      leaf('maize_rust', p: 0.4, outcome: Outcome.unsure),
    ]);
    expect(sum.verdict, FieldVerdict.healthy);
    expect((sum.healthy, sum.unsure, sum.answered), (1, 1, 1));
  });

  test('mostly healthy counts as healthy and keeps what to watch for', () {
    final sum = FieldCheckSummary.of([
      leaf('maize_healthy', p: 0.95, outcome: Outcome.mostlyHealthy, watch: 'maize_rust'),
      leaf('maize_healthy', p: 0.99),
    ]);
    expect(sum.verdict, FieldVerdict.healthy);
    expect(sum.watchFor, ['maize_rust']);
  });

  test('all unsure gives no verdict', () {
    final sum = FieldCheckSummary.of([
      leaf('maize_rust', p: 0.4, outcome: Outcome.unsure),
      leaf('maize_healthy', p: 0.5, outcome: Outcome.unsure),
    ]);
    expect(sum.verdict, FieldVerdict.unsure);
    expect(sum.main, isNull);
  });

  test('session id survives a database round trip', () {
    final r = ScanRecord(
      id: 7,
      timestamp: DateTime(2026, 11, 26),
      crop: 'maize',
      top1Class: 'maize_rust',
      top1Prob: 0.9,
      top3: const [Ranked('maize_rust', 0.9)],
      band: Band.high,
      outcome: Outcome.diagnosis,
      modelVersion: 'v',
      sessionId: 5,
    );
    expect(ScanRecord.fromRow(r.toRow()).sessionId, 5);
    expect(r.copyWith(userFlag: true).sessionId, 5);
  });
}
