import 'package:flutter/material.dart';

import '../core/scan_record.dart';
import '../core/treatment.dart';
import 'app.dart';

/// "What did you do?" for one scan: the action, the product, and when to
/// be reminded to check the field again. Returns the saved treatment.
Future<Treatment?> showTreatmentSheet(BuildContext context, ScanRecord scan) => showModalBottomSheet<Treatment>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TreatmentSheet(scan: scan),
    );

class _TreatmentSheet extends StatefulWidget {
  const _TreatmentSheet({required this.scan});

  final ScanRecord scan;

  @override
  State<_TreatmentSheet> createState() => _TreatmentSheetState();
}

class _TreatmentSheetState extends State<_TreatmentSheet> {
  final _product = TextEditingController();
  final _note = TextEditingController();
  TreatmentAction _action = TreatmentAction.sprayed;
  int? _followUpDays = 7;
  bool _saving = false;

  @override
  void dispose() {
    _product.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final now = DateTime.now();
    final t = await Services.of(context).scans.addTreatment(Treatment(
          scanId: widget.scan.id!,
          timestamp: now,
          action: _action,
          product: _action == TreatmentAction.sprayed ? _product.text.trim() : '',
          note: _note.text.trim(),
          followUpAt: _followUpDays == null ? null : now.add(Duration(days: _followUpDays!)),
        ));
    if (mounted) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(s.t('treat_title'), style: text.titleLarge),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in TreatmentAction.values)
              ChoiceChip(
                label: Text(s.t('treat_${a.name}')),
                selected: _action == a,
                onSelected: (_) => setState(() => _action = a),
              ),
          ]),
          if (_action == TreatmentAction.sprayed) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _product,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: s.t('treat_product'), border: const OutlineInputBorder()),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            decoration: InputDecoration(labelText: s.t('treat_note'), border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Text(s.t('treat_follow_up'), style: text.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in [...followUpChoices, null])
              ChoiceChip(
                label: Text(d == null ? s.t('treat_no_reminder') : s.t('treat_in_days', {'n': '$d'})),
                selected: _followUpDays == d,
                onSelected: (_) => setState(() => _followUpDays = d),
              ),
          ]),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _saving ? null : _save,
            child: Text(s.t('treat_save')),
          ),
        ]),
      ),
    );
  }
}
