import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import '../core/decision_policy.dart';
import '../core/field_check.dart';
import '../core/labels.dart';
import '../core/scan_record.dart';
import 'app.dart';
import 'capture_screen.dart';
import 'result_screen.dart';
import 'widgets.dart';

/// Opens the camera for the next leaf of a field check. Earlier screens of
/// the check are dropped, so Back returns to the tab the check began on.
Future<void> checkAnotherLeaf(BuildContext context, ScanRecord leaf) async {
  final services = Services.of(context);
  final sessionId = await services.scans.startSession(leaf);
  final count = (await services.scans.session(sessionId)).length;
  if (!context.mounted) return;
  await Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(
      builder: (_) => CaptureScreen(crop: Crop.values.byName(leaf.crop), sessionId: sessionId, leafNumber: count + 1),
    ),
    (route) => route.isFirst,
  );
}

/// Headline for a field check, shared by this screen and the result card.
String fieldCheckHeadline(BuildContext context, FieldCheckSummary sum) {
  final s = context.s;
  final services = Services.of(context);
  String name(List<String> labels) =>
      labels.map((l) => services.advice.displayName(l, services.settings.lang)).join(s.t('or_separator'));
  return switch (sum.verdict) {
    FieldVerdict.disease =>
      s.t('field_disease_on', {'name': name(sum.main!.labels), 'n': '${sum.main!.leaves}', 'total': '${sum.leaves}'}),
    FieldVerdict.healthy => sum.unsure == 0
        ? s.t('field_all_healthy', {'n': '${sum.healthy}'})
        : s.t('field_healthy_some_unclear', {'n': '${sum.healthy}', 'u': '${sum.unsure}'}),
    FieldVerdict.unsure => s.t('field_unsure'),
  };
}

(Color, Color) fieldCheckTone(BuildContext context, FieldCheckSummary sum) => switch (sum.verdict) {
      FieldVerdict.disease => context.tones.disease,
      FieldVerdict.healthy => sum.watchFor.isEmpty ? context.tones.healthy : context.tones.watch,
      FieldVerdict.unsure => context.tones.unsure,
    };

class FieldCheckScreen extends StatefulWidget {
  const FieldCheckScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  State<FieldCheckScreen> createState() => _FieldCheckScreenState();
}

class _FieldCheckScreenState extends State<FieldCheckScreen> {
  Future<List<ScanRecord>>? _leaves;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _leaves ??= Services.of(context).scans.session(widget.sessionId);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final lang = services.settings.lang;
    String name(String l) => services.advice.displayName(l, lang);

    return Scaffold(
      appBar: AppBar(title: Text(s.t('field_title'))),
      body: FutureBuilder<List<ScanRecord>>(
        future: _leaves,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final leaves = snap.data!;
          final sum = FieldCheckSummary.of([for (final r in leaves) r.toDecision()]);
          final tone = fieldCheckTone(context, sum);
          final text = Theme.of(context).textTheme;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: tone.$1, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    header: true,
                    child: Text(fieldCheckHeadline(context, sum),
                        style: text.headlineSmall?.copyWith(color: tone.$2, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 6),
                  Text(s.t('field_counts', {
                    'total': '${sum.leaves}',
                    'diseased': '${sum.diseased}',
                    'healthy': '${sum.healthy}',
                    'unsure': '${sum.unsure}',
                  })),
                  // Other problems seen on fewer leaves.
                  for (final f in sum.findings.skip(1))
                    Text(s.t('field_also', {
                      'name': f.labels.map(name).join(s.t('or_separator')),
                      'n': '${f.leaves}',
                    })),
                  for (final w in sum.watchFor) Text(s.t('result_mostly_healthy', {'disease': name(w)})),
                ]),
              ),
              if (sum.verdict == FieldVerdict.unsure || sum.unsure > 0) ...[
                const SizedBox(height: 12),
                Text(s.t('capture_tips')),
              ],
              if (leaves.length < kMaxLeavesPerCheck) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(IconlyLight.plus),
                  label: Text(s.t('field_add_leaf', {'n': '${leaves.length + 1}', 'max': '$kMaxLeavesPerCheck'})),
                  onPressed: () => checkAnotherLeaf(context, leaves.last),
                ),
              ],
              if (sum.main != null)
                for (final label in sum.main!.labels) ...[
                  const SizedBox(height: 12),
                  AdviceCard(
                    title: name(label),
                    record: services.advice.get(label, lang),
                    initiallyExpanded: sum.main!.labels.length == 1,
                  ),
                ],
              const SizedBox(height: 16),
              Text(s.t('field_leaves'), style: text.titleMedium),
              const SizedBox(height: 8),
              for (final (i, r) in leaves.indexed) ...[
                ScanTile(
                  record: r,
                  title: r.outcome == Outcome.unsure ? s.t('history_unsure') : name(r.top1Class),
                  subtitle: s.t('field_leaf_n', {'n': '${i + 1}'}),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(record: r)));
                    if (mounted) setState(() => _leaves = services.scans.session(widget.sessionId));
                  },
                ),
                const SizedBox(height: 8),
              ],
              const Divider(height: 24),
              Text(s.t('disclaimer'), style: text.bodySmall),
            ],
          );
        },
      ),
    );
  }
}
