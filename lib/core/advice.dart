// Advice records (spec section 7). One JSON file per language, keyed by label.

import 'dart:convert';

import 'labels.dart';

class ChemicalControl {
  const ChemicalControl({required this.activeIngredient, required this.note});
  factory ChemicalControl.fromJson(Map<String, dynamic> j) => ChemicalControl(
      activeIngredient: j['active_ingredient'] as String? ?? '', note: j['note'] as String? ?? '');
  final String activeIngredient;
  final String note;
}

class AdviceRecord {
  const AdviceRecord({
    required this.label,
    required this.displayName,
    required this.severity,
    required this.isViral,
    required this.symptoms,
    required this.actNow,
    required this.chemicalControl,
    required this.culturalControl,
    required this.prevention,
    required this.seeExpertIf,
    required this.source,
    required this.reviewedBy,
    required this.reviewDate,
  });

  factory AdviceRecord.fromJson(String label, Map<String, dynamic> j) {
    List<String> strings(String k) =>
        [for (final s in (j[k] as List? ?? const [])) s as String].where((s) => s.trim().isNotEmpty).toList();
    return AdviceRecord(
      label: label,
      displayName: j['display_name'] as String? ?? '',
      severity: j['severity'] as String? ?? '',
      isViral: j['is_viral'] as bool? ?? false,
      symptoms: strings('symptoms'),
      actNow: strings('act_now'),
      chemicalControl: [
        for (final c in (j['chemical_control'] as List? ?? const []))
          ChemicalControl.fromJson(c as Map<String, dynamic>)
      ].where((c) => c.activeIngredient.trim().isNotEmpty).toList(),
      culturalControl: strings('cultural_control'),
      prevention: strings('prevention'),
      seeExpertIf: strings('see_expert_if'),
      source: j['source'] as String? ?? '',
      reviewedBy: j['reviewed_by'] as String? ?? '',
      reviewDate: j['review_date'] as String? ?? '',
    );
  }

  final String label;
  final String displayName;
  final String severity;
  final bool isViral;
  final List<String> symptoms;
  final List<String> actNow;
  final List<ChemicalControl> chemicalControl;
  final List<String> culturalControl;
  final List<String> prevention;
  final List<String> seeExpertIf;
  final String source;
  final String reviewedBy;
  final String reviewDate;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  bool get isReviewed => reviewedBy.trim().isNotEmpty && _date.hasMatch(reviewDate);

  bool get hasContent => actNow.isNotEmpty || prevention.isNotEmpty || culturalControl.isNotEmpty;
}

Map<String, AdviceRecord> parseAdvice(String jsonText) {
  final raw = jsonDecode(jsonText) as Map<String, dynamic>;
  return {
    for (final e in raw.entries)
      if (!e.key.startsWith('_')) e.key: AdviceRecord.fromJson(e.key, e.value as Map<String, dynamic>)
  };
}

/// Content rules as checks. Returns human-readable problems; empty = ship.
List<String> validateAdvice(Map<String, AdviceRecord> advice, List<String> labels, String lang) {
  final problems = <String>[];
  for (final label in labels) {
    final r = advice[label];
    if (r == null) {
      problems.add('[$lang] $label: missing record');
      continue;
    }
    if (!r.isReviewed) problems.add('[$lang] $label: no reviewed_by / review_date');
    if (!r.hasContent) problems.add('[$lang] $label: no advice content');
    if (r.displayName.trim().isEmpty) problems.add('[$lang] $label: no display_name');
    if (r.isViral != viralClasses.contains(label)) {
      problems.add('[$lang] $label: is_viral should be ${viralClasses.contains(label)}');
    }
    if (r.isViral && r.chemicalControl.isNotEmpty) {
      problems.add('[$lang] $label: viral class must not list a chemical cure');
    }
    if (isHealthy(label) && r.prevention.isEmpty) {
      problems.add('[$lang] $label: healthy classes need prevention tips');
    }
    if (r.chemicalControl.isNotEmpty && r.source.trim().isEmpty) {
      problems.add('[$lang] $label: chemical control without a cited source');
    }
  }
  final extra = advice.keys.toSet().difference(labels.toSet());
  if (extra.isNotEmpty) problems.add('[$lang] records for unknown labels: $extra');
  return problems;
}
