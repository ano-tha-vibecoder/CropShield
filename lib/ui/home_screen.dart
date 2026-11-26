import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import '../core/decision_policy.dart';
import '../core/field_report.dart';
import '../core/labels.dart';
import '../core/scan_record.dart';
import '../core/strings.dart';
import '../core/treatment.dart';
import 'app.dart';
import 'capture_screen.dart';
import 'result_screen.dart';
import 'shell.dart';
import 'widgets.dart';

/// Step 1 of the core flow: pick the crop. The farmer always knows it, and
/// it removes every cross-crop error (spec section 4, rule 1).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final ValueChanged<AppTab> onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<List<ScanRecord>>? _recent;
  Future<List<(Treatment, ScanRecord)>>? _due;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _recent ??= _load();
    _due ??= Services.of(context).scans.dueFollowUps(DateTime.now());
  }

  Future<List<ScanRecord>> _load() async => (await Services.of(context).scans.all()).take(3).toList();

  void _reload() => setState(() {
        _recent = _load();
        _due = Services.of(context).scans.dueFollowUps(DateTime.now());
      });

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _reload();
  }

  Future<void> _closeFollowUp(Treatment t, {Crop? rescan}) async {
    await Services.of(context).scans.setFollowUpDone(t.id!);
    if (!mounted) return;
    if (rescan != null) {
      await _open(CaptureScreen(crop: rescan));
    } else {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('home_greeting')),
        actions: [
          PopupMenuButton<String>(
            tooltip: s.t('language'),
            icon: const Icon(IconlyLight.chat),
            onSelected: services.settings.setLanguage,
            itemBuilder: (_) => [
              for (final e in supportedLanguages.entries)
                CheckedPopupMenuItem(value: e.key, checked: e.key == services.settings.lang, child: Text(e.value)),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(text: s.t('works_offline'), colors: context.tones.healthy, icon: IconlyBold.shieldDone),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<(Treatment, ScanRecord)>>(
              future: _due,
              builder: (context, snap) => Column(children: [
                for (final (t, scan) in snap.data ?? const <(Treatment, ScanRecord)>[]) ...[
                  _FollowUpCard(
                    treatment: t,
                    scan: scan,
                    onCheck: () => _closeFollowUp(t, rescan: Crop.values.byName(scan.crop)),
                    onDismiss: () => _closeFollowUp(t),
                  ),
                  const SizedBox(height: 12),
                ],
              ]),
            ),
            _CropPicker(onPick: (crop) => _open(CaptureScreen(crop: crop))),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(IconlyLight.camera, color: context.tones.watch.$2, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.t('tips_title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(s.t('capture_tips'), style: text.bodySmall?.copyWith(fontSize: 13)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 20),
            FutureBuilder<List<ScanRecord>>(
              future: _recent,
              builder: (context, snap) {
                final scans = snap.data ?? const <ScanRecord>[];
                if (scans.isEmpty) return const SizedBox.shrink();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(s.t('recent_scans'), style: text.titleMedium)),
                    TextButton.icon(
                      onPressed: () => widget.onOpenTab(AppTab.history),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(IconlyLight.arrowRight2, size: 18),
                      label: Text(s.t('see_all')),
                    ),
                  ]),
                  for (final r in scans) ...[
                    ScanTile(
                      record: r,
                      title: r.outcome == Outcome.unsure
                          ? s.t('history_unsure')
                          : services.advice.displayName(r.top1Class, services.settings.lang),
                      subtitle: '${s.t('crop_${r.crop}')} · ${formatScanDate(r.timestamp)}',
                      onTap: () => _open(ResultScreen(record: r)),
                    ),
                    const SizedBox(height: 8),
                  ],
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CropPicker extends StatelessWidget {
  const _CropPicker({required this.onPick});

  final ValueChanged<Crop> onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final labels = Services.of(context).labels;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kLeaf, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(IconlyBold.scan, color: Colors.white, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.t('home_pick_crop'),
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            for (final crop in Crop.values)
              Material(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onPick(crop),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(s.t('crop_${crop.name}'),
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(s.t('conditions_count', {'n': '${labels.indicesFor(crop).length}'}),
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

/// A reminder the farmer set when logging a treatment: time to look again.
class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({required this.treatment, required this.scan, required this.onCheck, required this.onDismiss});

  final Treatment treatment;
  final ScanRecord scan;
  final VoidCallback onCheck;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final tone = context.tones.watch;
    final what = scan.outcome == Outcome.unsure
        ? s.t('history_unsure')
        : services.advice.displayName(scan.top1Class, services.settings.lang);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(color: tone.$1, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(IconlyBold.calendar, color: tone.$2),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.t('follow_up_title', {'crop': s.t('crop_${scan.crop}')}),
                style: TextStyle(color: tone.$2, fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(s.t('follow_up_body', {'result': what, 'date': formatScanDate(scan.timestamp).split(' ').first})),
        Text(treatmentLine(treatment, s), style: Theme.of(context).textTheme.bodySmall),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: onDismiss, child: Text(s.t('follow_up_dismiss'))),
          const SizedBox(width: 4),
          FilledButton.icon(
            icon: const Icon(IconlyBold.camera, size: 18),
            label: Text(s.t('follow_up_check')),
            onPressed: onCheck,
          ),
        ]),
      ]),
    );
  }
}
