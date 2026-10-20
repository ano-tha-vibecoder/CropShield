// Release gate (spec sections 7 and 8). These FAIL until the model is
// exported and calibrated and the agronomist has signed off the advice.
// Run before every pilot build:   flutter test
// Skip during development:        flutter test --exclude-tags release
@Tags(['release'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:cropshield/core/advice.dart';
import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/labels.dart';
import 'package:flutter_test/flutter_test.dart';

/// Languages that must be fully reviewed for this build. Add 'sn' and 'nd'
/// here once their translations are signed off (Must Have for the pilot).
const shippedAdviceLanguages = ['en'];

void main() {
  final labels = LabelSet.parse(File('assets/model/labels.txt').readAsStringSync()).labels;

  for (final lang in shippedAdviceLanguages) {
    test('23/23 labels have reviewed advice in $lang', () {
      final advice = parseAdvice(File('assets/advice/advice_$lang.json').readAsStringSync());
      final problems = validateAdvice(advice, labels, lang);
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }

  test('model file is bundled', () {
    expect(File('assets/model/model.tflite').existsSync(), isTrue,
        reason: 'copy the chosen cropshield_<variant>.tflite to assets/model/model.tflite');
  });

  test('model_meta.json comes from the export', () {
    final meta = jsonDecode(File('assets/model/model_meta.json').readAsStringSync()) as Map;
    expect(meta['model_version'], isNot('NOT_EXPORTED_YET'));
  });

  test('decision thresholds are calibrated, not placeholders', () {
    final cfg = PolicyConfig.fromJson(
        jsonDecode(File('assets/model/policy_config.json').readAsStringSync()) as Map<String, dynamic>);
    expect(cfg.isCalibrated, isTrue, reason: 'run tools/calibrate.py');
    expect(cfg.healthyHigh, greaterThan(cfg.high));
    expect(cfg.low, lessThan(cfg.high));
  });
}
