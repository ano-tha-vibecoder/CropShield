import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../core/decision_policy.dart';
import '../core/field_report.dart';
import '../core/labels.dart';
import '../core/scan_record.dart';
import 'app.dart';
import 'library_screen.dart';
import 'result_screen.dart';
import 'widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Future<List<ScanRecord>>? _scans;
  Crop? _crop;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scans ??= Services.of(context).scans.all();
  }

  /// Text summary for the extension officer, shared through any app.
  Future<void> _shareReport() async {
    final s = context.s;
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(s.t('report_pick_period'), style: Theme.of(ctx).textTheme.titleMedium),
          ),
          for (final d in [7, 30, 90])
            ListTile(title: Text(s.t('report_last_days', {'n': '$d'})), onTap: () => Navigator.pop(ctx, d)),
        ]),
      ),
    );
    if (days == null || !mounted) return;
    final services = Services.of(context);
    final now = DateTime.now();
    final report = buildFieldReport(
      scans: await services.scans.all(),
      treatments: await services.scans.treatmentsByScan(),
      s: s,
      name: (l) => services.advice.displayName(l, services.settings.lang),
      from: DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1)),
      to: now,
      modelVersion: services.model.version,
    );
    await Share.share(report, subject: s.t('report_title'));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('history_title')), actions: [
        IconButton(tooltip: s.t('report_share'), icon: const Icon(IconlyLight.send), onPressed: _shareReport),
      ]),
      body: FutureBuilder<List<ScanRecord>>(
        future: _scans,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          if (all.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(IconlyLight.timeCircle, size: 48, color: context.tones.unsure.$2),
                const SizedBox(height: 12),
                Text(s.t('history_empty')),
              ]),
            );
          }
          final now = DateTime.now();
          final thisMonth = all.where((r) => r.timestamp.year == now.year && r.timestamp.month == now.month).length;
          final healthy = all.where((r) => r.outcome != Outcome.unsure && isHealthy(r.top1Class)).length;
          final scans = _crop == null ? all : all.where((r) => r.crop == _crop!.name).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Row(children: [
                Expanded(child: _Stat(value: all.length, label: s.t('stats_total'))),
                const SizedBox(width: 8),
                Expanded(child: _Stat(value: thisMonth, label: s.t('stats_month'))),
                const SizedBox(width: 8),
                Expanded(child: _Stat(value: healthy, label: s.t('stats_healthy'))),
              ]),
              const SizedBox(height: 12),
              CropFilter(selected: _crop, onChanged: (c) => setState(() => _crop = c)),
              const SizedBox(height: 12),
              if (scans.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Center(child: Text(s.t('history_none_for_crop'))),
                ),
              for (final r in scans) ...[
                ScanTile(
                  record: r,
                  title: r.outcome == Outcome.unsure
                      ? s.t('history_unsure')
                      : services.advice.displayName(r.top1Class, services.settings.lang),
                  subtitle: '${s.t('crop_${r.crop}')} · ${formatScanDate(r.timestamp)}',
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(record: r)));
                    setState(() => _scans = services.scans.all());
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      );
}
