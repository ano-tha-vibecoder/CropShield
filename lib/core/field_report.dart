// Plain-text report of recent scans for an AGRITEX extension officer.
// Text, not PDF: it reads well in WhatsApp and SMS and needs no extra
// packages. Built here (pure Dart) so it is unit-tested.

import 'decision_policy.dart';
import 'scan_record.dart';
import 'strings.dart';
import 'treatment.dart';

String _day(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

String treatmentLine(Treatment t, Strings s) {
  final what = s.t('treat_${t.action.name}');
  final parts = [what, if (t.product.trim().isNotEmpty) t.product.trim(), if (t.note.trim().isNotEmpty) t.note.trim()];
  return '${_day(t.timestamp)}: ${parts.join(' - ')}';
}

/// [name] turns a label into its display name in the report's language.
String buildFieldReport({
  required List<ScanRecord> scans,
  required Map<int, List<Treatment>> treatments,
  required Strings s,
  required String Function(String label) name,
  required DateTime from,
  required DateTime to,
  required String modelVersion,
}) {
  final inRange = scans.where((r) => !r.timestamp.isBefore(from) && !r.timestamp.isAfter(to)).toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  String result(ScanRecord r) => r.outcome == Outcome.unsure ? s.t('history_unsure') : name(r.top1Class);

  final out = StringBuffer()
    ..writeln(s.t('report_title'))
    ..writeln(s.t('report_period', {'from': _day(from), 'to': _day(to), 'n': '${inRange.length}'}));

  if (inRange.isEmpty) {
    out
      ..writeln()
      ..writeln(s.t('report_empty'));
  } else {
    // Per crop: how often each result came up, most common first.
    final crops = <String, Map<String, int>>{};
    for (final r in inRange) {
      final counts = crops.putIfAbsent(r.crop, () => {});
      counts[result(r)] = (counts[result(r)] ?? 0) + 1;
    }
    out.writeln();
    for (final crop in crops.keys.toList()..sort()) {
      final counts = crops[crop]!.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      out.writeln('${s.t('crop_$crop')}: ${counts.map((e) => '${e.key} x${e.value}').join(', ')}');
    }

    out
      ..writeln()
      ..writeln(s.t('report_scans'));
    for (final r in inRange) {
      final flag = switch (r.userFlag) {
        true => ' (${s.t('report_flag_correct')})',
        false => ' (${s.t('report_flag_wrong')})',
        null => '',
      };
      out.writeln('- ${_day(r.timestamp)}, ${s.t('crop_${r.crop}')}: ${result(r)}, '
          '${s.t('confidence_label', {'band': s.t('band_${r.band.name}')})}$flag');
      for (final t in treatments[r.id] ?? const <Treatment>[]) {
        out.writeln('    ${treatmentLine(t, s)}');
      }
    }
  }

  out
    ..writeln()
    ..write(s.t('report_footer', {'model': modelVersion}));
  return out.toString();
}
