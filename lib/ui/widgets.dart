import 'dart:io';

import 'package:flutter/material.dart';

import '../core/advice.dart';
import '../core/scan_record.dart';
import 'app.dart';

/// Small rounded label: confidence bands, virus / healthy tags.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.text, required this.colors, this.icon});

  final String text;
  final (Color, Color) colors;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: colors.$1, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: colors.$2), const SizedBox(width: 4)],
          Text(text, style: TextStyle(color: colors.$2, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// One saved scan, as shown on Home (recent) and in History.
class ScanTile extends StatelessWidget {
  const ScanTile({super.key, required this.record, required this.title, required this.subtitle, this.onTap});

  final ScanRecord record;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final photo = record.photoPath;
    return Card(
      child: MergeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: photo != null && File(photo).existsSync()
                    ? Image.file(File(photo), width: 52, height: 52, fit: BoxFit.cover, cacheWidth: 104)
                    : Container(width: 52, height: 52, color: context.tones.unsure.$1),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              const SizedBox(width: 8),
              // Short on screen; screen readers say "Confidence: High".
              Semantics(
                label: s.t('confidence_label', {'band': s.t('band_${record.band.name}')}),
                child: ExcludeSemantics(
                  child: Pill(text: s.t('band_${record.band.name}'), colors: context.tones.band(record.band)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The advice for one class. Unreviewed advice shows the pending notice
/// instead (release builds); see AdviceRepository.get.
class AdviceCard extends StatelessWidget {
  const AdviceCard({super.key, required this.title, required this.record, required this.initiallyExpanded});

  final String title;
  final AdviceRecord? record;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final r = record;
    final text = Theme.of(context).textTheme;

    List<Widget> part(String key, List<String> items) => items.isEmpty
        ? const []
        : [
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Text(s.t(key), style: text.titleSmall),
            ),
            for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text('•  $i')),
          ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        title: Text(s.t('advice_for', {'name': title}), style: const TextStyle(fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: r == null
            ? [Text(s.t('advice_pending'))]
            : [
                if (r.isViral) Text(s.t('viral_no_cure'), style: text.bodyMedium),
                ...part('advice_symptoms', r.symptoms),
                ...part('advice_act_now', r.actNow),
                ...part('advice_chemical', [
                  for (final c in r.chemicalControl)
                    c.note.isEmpty ? c.activeIngredient : '${c.activeIngredient}: ${c.note}'
                ]),
                ...part('advice_cultural', r.culturalControl),
                ...part('advice_prevention', r.prevention),
                ...part('advice_see_expert', r.seeExpertIf),
                if (r.source.isNotEmpty || r.reviewedBy.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      s.t('advice_source', {'source': r.source, 'reviewer': r.reviewedBy, 'date': r.reviewDate}),
                      style: text.bodySmall,
                    ),
                  ),
              ],
      ),
    );
  }
}

String formatScanDate(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} '
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
