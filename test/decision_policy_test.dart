import 'dart:io';

import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/labels.dart';
import 'package:flutter_test/flutter_test.dart';

final labels = LabelSet.parse(File('assets/model/labels.txt').readAsStringSync());

const cfg = PolicyConfig(
  temperature: 1.0,
  high: 0.85,
  low: 0.55,
  healthyHigh: 0.92,
  watchThreshold: 0.20,
  pairMinSecond: 0.10,
);

/// 23 probabilities: [rest] spread evenly, named classes set explicitly.
List<double> probs(Map<String, double> named) {
  final rest = (1 - named.values.fold<double>(0, (a, b) => a + b)) / (labels.length - named.length);
  return [for (final l in labels.labels) named[l] ?? rest];
}

void main() {
  test('labels.txt has 23 classes in CLASS_NAMES order', () {
    expect(labels.length, 23);
    expect(labels.labels.first, 'bean_angular_leaf_spot');
    expect(labels.labels.last, 'tomato_yellow_leaf_curl_virus');
  });

  test('model output length must equal label count', () {
    expect(() => labels.checkOutputLength(22), throwsA(isA<LabelMismatch>()));
    labels.checkOutputLength(23);
    expect(() => decide(List.filled(22, 1 / 22), labels, Crop.bean, cfg), throwsA(isA<LabelMismatch>()));
  });

  group('rule 1: crop mask', () {
    test('only the selected crop is ranked, renormalised to 1', () {
      final d = decide(probs({'tomato_late_blight': 0.6, 'potato_late_blight': 0.3}), labels, Crop.potato, cfg);
      expect(d.ranked.every((r) => cropOf(r.label) == Crop.potato), isTrue);
      expect(d.ranked.length, 3);
      expect(d.ranked.fold<double>(0, (a, r) => a + r.prob), closeTo(1, 1e-9));
      expect(d.top.label, 'potato_late_blight');
    });

    test('a cross-crop winner cannot be the answer', () {
      final d = decide(probs({'maize_rust': 0.95}), labels, Crop.bean, cfg);
      expect(cropOf(d.top.label), Crop.bean);
    });
  });

  group('rule 2: bands', () {
    test('high', () {
      final d = decide(probs({'maize_rust': 0.95}), labels, Crop.maize, cfg);
      expect(d.band, Band.high);
      expect(d.outcome, Outcome.diagnosis);
    });

    test('medium', () {
      final d = decide(probs({'maize_rust': 0.6, 'maize_streak_virus': 0.2}), labels, Crop.maize, cfg);
      expect(d.band, Band.medium);
      expect(d.outcome, Outcome.diagnosis);
    });

    test('rule 3: low band is never a verdict', () {
      final d = decide(
          probs({'tomato_early_blight': 0.3, 'tomato_target_spot': 0.25, 'tomato_late_blight': 0.2}),
          labels, Crop.tomato, cfg);
      expect(d.band, Band.low);
      expect(d.outcome, Outcome.unsure);
    });
  });

  group('rule 4: stricter bar for Healthy', () {
    test('healthy at ~0.90 after masking is only Medium (a disease would be High)', () {
      final d = decide(probs({'tomato_healthy': 0.78}), labels, Crop.tomato, cfg);
      expect(d.top.label, 'tomato_healthy');
      expect(d.top.prob, inInclusiveRange(cfg.high, cfg.healthyHigh));
      expect(d.band, Band.medium);
      expect(d.outcome, Outcome.diagnosis);
    });

    test('a disease above 0.20 turns Healthy into "watch for"', () {
      final d = decide(probs({'bean_healthy': 0.70, 'bean_rust': 0.25}), labels, Crop.bean, cfg);
      expect(d.outcome, Outcome.mostlyHealthy);
      expect(d.watchFor, 'bean_rust');
    });

    test('clear healthy stays a plain diagnosis', () {
      final d = decide(probs({'maize_healthy': 0.97}), labels, Crop.maize, cfg);
      expect(d.outcome, Outcome.diagnosis);
      expect(d.band, Band.high);
    });
  });

  group('rule 5: bean confusion pair', () {
    test('rust and angular leaf spot on top shows both', () {
      final d = decide(probs({'bean_rust': 0.55, 'bean_angular_leaf_spot': 0.40}), labels, Crop.bean, cfg);
      expect(d.outcome, Outcome.confusionPair);
      expect({d.ranked[0].label, d.ranked[1].label}, {'bean_rust', 'bean_angular_leaf_spot'});
    });

    test('a negligible second place does not trigger it', () {
      final d = decide(probs({'bean_rust': 0.95, 'bean_angular_leaf_spot': 0.04}), labels, Crop.bean, cfg);
      expect(d.outcome, Outcome.diagnosis);
    });
  });

  test('rule 6: viral classes are flagged', () {
    final d = decide(probs({'maize_streak_virus': 0.95}), labels, Crop.maize, cfg);
    expect(d.isViral, isTrue);
  });

  test('temperature > 1 softens confidence without changing the order', () {
    final p = probs({'potato_early_blight': 0.9});
    final soft = applyTemperature(p, 2.0);
    expect(soft.reduce((a, b) => a > b ? a : b), lessThan(0.9));
    expect(soft.indexOf(soft.reduce((a, b) => a > b ? a : b)), p.indexOf(0.9));
    expect(soft.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
  });
}
