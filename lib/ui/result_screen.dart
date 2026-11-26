import 'dart:io';

import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../core/decision_policy.dart';
import '../core/labels.dart';
import '../core/field_check.dart';
import '../core/field_report.dart';
import '../core/scan_record.dart';
import '../core/speech_script.dart';
import '../core/strings.dart';
import '../core/treatment.dart';
import '../services/voice.dart';
import 'app.dart';
import 'field_check_screen.dart';
import 'treatment_sheet.dart';
import 'widgets.dart';

/// Steps 3 and 4: the honest result, then what to do next.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.record});

  final ScanRecord record;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late bool? _flag = widget.record.userFlag;
  List<Treatment> _treatments = const [];

  /// Every leaf of this scan's field check (just this one when single).
  List<ScanRecord> _session = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = widget.record.id;
    if (id != null && _treatments.isEmpty) {
      Services.of(context).scans.treatmentsFor(id).then((t) {
        if (mounted) setState(() => _treatments = t);
      });
    }
    final session = widget.record.sessionId;
    if (session != null && _session.isEmpty) {
      Services.of(context).scans.session(session).then((l) {
        if (mounted) setState(() => _session = l);
      });
    }
  }

  VoiceReadout? _voice;

  @override
  void dispose() {
    _voice?.stop();
    super.dispose();
  }

  Future<void> _readAloud() async {
    final services = Services.of(context);
    final voice = _voice = services.voice;
    if (voice.speaking.value) return voice.stop();
    final s = context.s;
    final lang = services.settings.lang;
    final d = widget.record.toDecision();
    final advice = d.outcome == Outcome.diagnosis ? services.advice.get(d.top.label, lang) : null;
    final mode = await voice.speak(
      parts: resultScript(d, actNow: advice?.actNow ?? const []),
      lang: lang,
      strings: s,
      english: services.settings.english,
      names: services.advice.displayName,
    );
    if (!mounted) return;
    final note = switch (mode) {
      VoiceMode.englishFallback => s.t('voice_fallback', {'lang': supportedLanguages[lang] ?? lang}),
      VoiceMode.unavailable => s.t('voice_unavailable'),
      _ => null,
    };
    if (note != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
  }

  Future<void> _logTreatment() async {
    final t = await showTreatmentSheet(context, widget.record);
    if (t == null || !mounted) return;
    setState(() => _treatments = [t, ..._treatments]);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t.followUpAt == null
          ? context.s.t('treat_saved')
          : context.s.t('treat_saved_reminder', {'date': formatScanDate(t.followUpAt!).split(' ').first})),
    ));
  }

  String _name(String label) {
    final services = Services.of(context);
    return services.advice.displayName(label, services.settings.lang);
  }

  Future<void> _setFlag(bool correct) async {
    final id = widget.record.id;
    if (id == null) return;
    await Services.of(context).scans.setFlag(id, correct);
    setState(() => _flag = correct);
  }

  Future<void> _share(String headline) async {
    final s = context.s;
    final r = widget.record;
    final text = s.t('share_text', {
      'crop': s.t('crop_${r.crop}'),
      'result': headline,
      'confidence': s.t('band_${r.band.name}'),
      'model': r.modelVersion,
    });
    final photo = r.photoPath;
    if (photo != null && File(photo).existsSync()) {
      await Share.shareXFiles([XFile(photo, mimeType: 'image/jpeg')], text: text);
    } else {
      await Share.share(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final r = widget.record;
    final d = r.toDecision();
    final lang = services.settings.lang;

    final String headline;
    final String? subline;
    final (Color, Color) tone;
    final IconData toneIcon;
    switch (d.outcome) {
      case Outcome.unsure:
        headline = s.t('result_unsure_title');
        subline = s.t('result_possibly', {
          'names': d.ranked.take(2).map((x) => _name(x.label)).join(s.t('or_separator')),
        });
        tone = context.tones.unsure;
        toneIcon = IconlyBold.infoCircle;
      case Outcome.mostlyHealthy:
        headline = s.t('result_mostly_healthy', {'disease': _name(d.watchFor!)});
        subline = null;
        tone = context.tones.watch;
        toneIcon = IconlyBold.show;
      case Outcome.confusionPair:
        headline = s.t('result_pair_title', {'a': _name(d.ranked[0].label), 'b': _name(d.ranked[1].label)});
        subline = s.t('result_pair_body');
        tone = context.tones.disease;
        toneIcon = IconlyBold.danger;
      case Outcome.diagnosis:
        headline = _name(d.top.label);
        subline = isHealthy(d.top.label) ? null : s.t('result_likely');
        tone = isHealthy(d.top.label) ? context.tones.healthy : context.tones.disease;
        toneIcon = isHealthy(d.top.label) ? IconlyBold.tickSquare : IconlyBold.danger;
    }

    // Which advice to show for each outcome.
    final adviceLabels = switch (d.outcome) {
      Outcome.unsure => <String>[],
      Outcome.confusionPair => [d.ranked[0].label, d.ranked[1].label],
      Outcome.mostlyHealthy => [d.top.label, d.watchFor!],
      Outcome.diagnosis => [d.top.label],
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('result_title')),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: services.voice.speaking,
            builder: (context, speaking, _) => IconButton(
              tooltip: s.t(speaking ? 'voice_stop' : 'voice_read'),
              icon: Icon(speaking ? IconlyBold.volumeOff : IconlyLight.volumeUp),
              onPressed: _readAloud,
            ),
          ),
          IconButton(tooltip: s.t('share'), icon: const Icon(IconlyLight.send), onPressed: () => _share(headline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (_session.length > 1) ...[
            _FieldCheckCard(leaves: _session, current: r),
            const SizedBox(height: 12),
          ],
          if (r.photoPath != null && File(r.photoPath!).existsSync())
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.file(File(r.photoPath!),
                  height: 220, fit: BoxFit.cover, cacheWidth: 512, semanticLabel: s.t('photo_of_leaf')),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: tone.$1, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Icon(toneIcon, color: tone.$2, size: 24),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(headline,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: tone.$2, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
                if (subline != null) ...[const SizedBox(height: 6), Text(subline)],
                const SizedBox(height: 10),
                Pill(
                  text: s.t('confidence_label', {'band': s.t('band_${d.band.name}')}),
                  colors: (context.tones.card, context.tones.band(d.band).$2),
                ),
              ],
            ),
          ),
          if (d.outcome == Outcome.unsure) ...[
            const SizedBox(height: 12),
            Text(s.t('capture_tips')),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(IconlyBold.camera),
              label: Text(s.t('retake')),
              onPressed: () => Navigator.pop(context),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('other_possibilities'), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  for (final x in d.top3) _ProbRow(name: _name(x.label), prob: x.prob),
                ]),
              ),
            ),
          ],
          if (d.outcome == Outcome.confusionPair)
            _Banner(icon: IconlyLight.profile, text: s.t('see_extension_officer')),
          if (d.isViral && d.outcome == Outcome.diagnosis)
            _Banner(icon: IconlyLight.danger, text: s.t('result_viral_note')),
          for (final label in adviceLabels) ...[
            const SizedBox(height: 12),
            AdviceCard(
              title: _name(label),
              record: services.advice.get(label, lang),
              initiallyExpanded: adviceLabels.length == 1,
            ),
          ],
          if (r.id != null && (_session.isEmpty ? 1 : _session.length) < kMaxLeavesPerCheck) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(IconlyLight.plus),
              label: Text(s.t('field_check_another')),
              onPressed: () => checkAnotherLeaf(context, r),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(s.t('field_check_another_why'), style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
          if (r.id != null && d.outcome != Outcome.unsure) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    header: true,
                    child: Text(s.t('treat_section'), style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 4),
                  if (_treatments.isEmpty)
                    Text(s.t('treat_none'), style: Theme.of(context).textTheme.bodySmall)
                  else
                    for (final t in _treatments)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(treatmentLine(t, s)),
                      ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(IconlyLight.editSquare),
                      label: Text(s.t('treat_log')),
                      onPressed: _logTreatment,
                    ),
                  ),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (r.id != null) ...[
            Text(s.t('was_this_correct'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Row(children: [
              ChoiceChip(label: Text(s.t('yes')), selected: _flag == true, onSelected: (_) => _setFlag(true)),
              const SizedBox(width: 8),
              ChoiceChip(label: Text(s.t('no')), selected: _flag == false, onSelected: (_) => _setFlag(false)),
            ]),
            if (_flag != null) Text(s.t('thanks_feedback')),
          ],
          const Divider(height: 32),
          Text(s.t('disclaimer'), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text('${s.t('model_version')}: ${r.modelVersion}', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ProbRow extends StatelessWidget {
  const _ProbRow({required this.name, required this.prob});
  final String name;
  final double prob;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: MergeSemantics(
          child: Row(children: [
            Expanded(flex: 3, child: Text(name)),
            Expanded(
              flex: 2,
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: prob,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(99),
                  backgroundColor: context.tones.line,
                ),
              ),
            ),
            SizedBox(width: 48, child: Text('${(prob * 100).round()}%', textAlign: TextAlign.end)),
          ]),
        ),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: ListTile(leading: Icon(icon), title: Text(text)),
      );
}

/// "Leaf 2 of 3 in this field check" with the check's running answer.
class _FieldCheckCard extends StatelessWidget {
  const _FieldCheckCard({required this.leaves, required this.current});

  final List<ScanRecord> leaves;
  final ScanRecord current;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final sum = FieldCheckSummary.of([for (final r in leaves) r.toDecision()]);
    final tone = fieldCheckTone(context, sum);
    final n = leaves.indexWhere((r) => r.id == current.id) + 1;
    return Card(
      child: ListTile(
        leading: Icon(IconlyBold.category, color: tone.$2),
        title: Text(fieldCheckHeadline(context, sum), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(s.t('field_leaf_of', {'n': '$n', 'total': '${leaves.length}'})),
        trailing: const Icon(IconlyLight.arrowRight2),
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => FieldCheckScreen(sessionId: current.sessionId!))),
      ),
    );
  }
}
