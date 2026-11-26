// Several leaves from one field, checked together. The answer is counted
// per leaf ("rust on 3 of 5 leaves"), never averaged: averaging lets two
// healthy leaves hide a real infection on the third, and how many leaves
// are affected is what tells the farmer how bad it is.

import 'decision_policy.dart';
import 'labels.dart';

/// Enough to see how widespread a problem is without tiring the farmer.
const kMaxLeavesPerCheck = 5;

/// What one leaf contributes: a disease (or a look-alike pair, which the
/// app never splits), healthy, or nothing (unsure).
class LeafFinding {
  const LeafFinding._(this.labels, {this.healthy = false, this.watchFor});

  factory LeafFinding.of(Decision d) => switch (d.outcome) {
        Outcome.unsure => const LeafFinding._([]),
        Outcome.mostlyHealthy => LeafFinding._(const [], healthy: true, watchFor: d.watchFor),
        Outcome.confusionPair => LeafFinding._([d.ranked[0].label, d.ranked[1].label]..sort()),
        Outcome.diagnosis =>
          isHealthy(d.top.label) ? const LeafFinding._([], healthy: true) : LeafFinding._([d.top.label]),
      };

  /// One disease, or the two labels of a confusion pair (sorted).
  final List<String> labels;
  final bool healthy;
  final String? watchFor;

  bool get isDisease => labels.isNotEmpty;
  bool get isUnsure => !isDisease && !healthy;
}

/// A disease (or pair) and how many leaves showed it.
class FindingCount {
  const FindingCount(this.labels, this.leaves);
  final List<String> labels;
  final int leaves;
}

enum FieldVerdict { disease, healthy, unsure }

class FieldCheckSummary {
  FieldCheckSummary._({
    required this.leaves,
    required this.unsure,
    required this.healthy,
    required this.diseased,
    required this.findings,
    required this.watchFor,
  });

  factory FieldCheckSummary.of(List<Decision> decisions) {
    final leaves = decisions.map(LeafFinding.of).toList();
    final counts = <String, FindingCount>{};
    final strength = <String, double>{};
    for (var i = 0; i < leaves.length; i++) {
      final f = leaves[i];
      if (!f.isDisease) continue;
      final key = f.labels.join('|');
      counts[key] = FindingCount(f.labels, (counts[key]?.leaves ?? 0) + 1);
      strength[key] = (strength[key] ?? 0) + decisions[i].top.prob;
    }
    // Most leaves first; ties go to the surer finding.
    final findings = counts.entries.toList()
      ..sort((a, b) {
        final byLeaves = b.value.leaves.compareTo(a.value.leaves);
        return byLeaves != 0 ? byLeaves : strength[b.key]!.compareTo(strength[a.key]!);
      });
    return FieldCheckSummary._(
      leaves: leaves.length,
      unsure: leaves.where((f) => f.isUnsure).length,
      healthy: leaves.where((f) => f.healthy).length,
      diseased: leaves.where((f) => f.isDisease).length,
      findings: [for (final e in findings) e.value],
      watchFor: {
        for (final f in leaves)
          if (f.watchFor != null) f.watchFor!
      }.toList(),
    );
  }

  final int leaves;
  final int unsure;
  final int healthy;

  /// Leaves with any disease finding.
  final int diseased;

  /// Most widespread first.
  final List<FindingCount> findings;

  /// Diseases a "mostly healthy" leaf said to watch for.
  final List<String> watchFor;

  /// Leaves that gave an answer (not unsure).
  int get answered => leaves - unsure;

  /// Any diseased leaf makes the field diseased: one sick leaf matters.
  FieldVerdict get verdict => diseased > 0
      ? FieldVerdict.disease
      : healthy > 0
          ? FieldVerdict.healthy
          : FieldVerdict.unsure;

  FindingCount? get main => findings.firstOrNull;
}
