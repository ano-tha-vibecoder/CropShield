// The decision policy (spec section 4). Safety lives here, not in the
// model. Python twin: tools/cropshield_common.py decide(); keep in step.

import 'dart:math' as math;

import 'labels.dart';

class PolicyConfig {
  const PolicyConfig({
    required this.temperature,
    required this.high,
    required this.low,
    required this.healthyHigh,
    this.watchThreshold = 0.20,
    this.pairMinSecond = 0.10,
    this.calibratedOn,
  });

  factory PolicyConfig.fromJson(Map<String, dynamic> j) => PolicyConfig(
        temperature: (j['temperature'] as num).toDouble(),
        high: (j['high'] as num).toDouble(),
        low: (j['low'] as num).toDouble(),
        healthyHigh: (j['healthy_high'] as num).toDouble(),
        watchThreshold: (j['watch_threshold'] as num? ?? 0.20).toDouble(),
        pairMinSecond: (j['pair_min_second'] as num? ?? 0.10).toDouble(),
        calibratedOn: j['calibrated_on'] as String?,
      );

  /// Softmax temperature fitted on the validation set (1.0 = unchanged).
  final double temperature;

  /// Top-1 at or above this is the High band (disease classes).
  final double high;

  /// Below this is the Low band: no diagnosis.
  final double low;

  /// High band for Healthy: stricter than any disease (rule 4).
  final double healthyHigh;

  /// A disease at or above this turns Healthy into "watch for" (rule 4).
  final double watchThreshold;

  /// Second of a confusion pair must reach this to trigger rule 5.
  final double pairMinSecond;

  /// Null means the thresholds are placeholders, not calibrated.
  final String? calibratedOn;

  bool get isCalibrated => calibratedOn != null;
}

enum Band { high, medium, low }

enum Outcome {
  /// One disease (or plain Healthy), shown as the answer.
  diagnosis,

  /// Healthy on top, but a disease is above the watch threshold.
  mostlyHealthy,

  /// A known confusion pair: show both, shared advice, see an officer.
  confusionPair,

  /// Low band: "Not sure - retake the photo", top-2 as "possibly".
  unsure,
}

class Ranked {
  const Ranked(this.label, this.prob);
  final String label;
  final double prob;

  Map<String, dynamic> toJson() => {'label': label, 'prob': prob};
  factory Ranked.fromJson(Map<String, dynamic> j) =>
      Ranked(j['label'] as String, (j['prob'] as num).toDouble());
}

class Decision {
  const Decision({
    required this.outcome,
    required this.band,
    required this.ranked,
    this.watchFor,
  });

  final Outcome outcome;
  final Band band;

  /// Crop-masked, renormalised, highest first (all of the crop's classes).
  final List<Ranked> ranked;
  final String? watchFor;

  Ranked get top => ranked.first;
  List<Ranked> get top3 => ranked.take(3).toList();
  bool get isViral => viralClasses.contains(top.label);
}

List<double> applyTemperature(List<double> probs, double t) {
  if (t == 1.0) return List<double>.of(probs);
  final logits = [for (final p in probs) math.log(math.max(p, 1e-12)) / t];
  final m = logits.reduce(math.max);
  final e = [for (final l in logits) math.exp(l - m)];
  final s = e.fold<double>(0, (a, b) => a + b);
  return [for (final v in e) v / s];
}

/// Rule 1: keep only [crop]'s classes and renormalise to sum to 1.
List<Ranked> cropMask(List<double> probs, LabelSet labels, Crop crop) {
  final idx = labels.indicesFor(crop);
  final total = idx.fold<double>(0, (a, i) => a + probs[i]);
  final ranked = [
    for (final i in idx)
      Ranked(labels.labels[i], total > 0 ? probs[i] / total : 1 / idx.length)
  ]..sort((a, b) => b.prob.compareTo(a.prob));
  return ranked;
}

Decision decide(List<double> probs, LabelSet labels, Crop crop, PolicyConfig cfg) {
  labels.checkOutputLength(probs.length);
  final ranked = cropMask(applyTemperature(probs, cfg.temperature), labels, crop);
  final top = ranked.first;

  // Rules 2 and 4: bands, with a stricter bar for Healthy.
  final highBar = isHealthy(top.label) ? cfg.healthyHigh : cfg.high;
  final band = top.prob >= highBar
      ? Band.high
      : top.prob >= cfg.low
          ? Band.medium
          : Band.low;

  // Rule 3: Low band is never a verdict.
  if (band == Band.low) {
    return Decision(outcome: Outcome.unsure, band: band, ranked: ranked);
  }

  // Rule 4: Healthy with a disease above the watch threshold.
  if (isHealthy(top.label)) {
    final disease = ranked.where((r) => !isHealthy(r.label)).firstOrNull;
    if (disease != null && disease.prob >= cfg.watchThreshold) {
      return Decision(
          outcome: Outcome.mostlyHealthy, band: band, ranked: ranked, watchFor: disease.label);
    }
    return Decision(outcome: Outcome.diagnosis, band: band, ranked: ranked);
  }

  // Rule 5: known confusion pairs.
  if (ranked.length > 1 && ranked[1].prob >= cfg.pairMinSecond) {
    final pair = {ranked[0].label, ranked[1].label};
    if (confusionPairs.any((p) => p.length == pair.length && p.containsAll(pair))) {
      return Decision(outcome: Outcome.confusionPair, band: band, ranked: ranked);
    }
  }

  return Decision(outcome: Outcome.diagnosis, band: band, ranked: ranked);
}
