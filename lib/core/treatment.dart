// What the farmer did about a scan (spray log), and when to look again.
// Stored next to the scan it answers; sync-ready like ScanRecord.

enum TreatmentAction { sprayed, removedPlants, other, watching }

class Treatment {
  const Treatment({
    this.id,
    required this.scanId,
    required this.timestamp,
    required this.action,
    this.product = '',
    this.note = '',
    this.followUpAt,
    this.followUpDone = false,
  });

  final int? id;
  final int scanId;
  final DateTime timestamp;
  final TreatmentAction action;

  /// Product or active ingredient, as the farmer wrote it.
  final String product;
  final String note;

  /// When to check the field again; null = no reminder.
  final DateTime? followUpAt;
  final bool followUpDone;

  bool isDue(DateTime now) => followUpAt != null && !followUpDone && !followUpAt!.isAfter(now);

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'scan_id': scanId,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'action': action.name,
        'product': product,
        'note': note,
        'follow_up_at': followUpAt?.millisecondsSinceEpoch,
        'follow_up_done': followUpDone ? 1 : 0,
      };

  factory Treatment.fromRow(Map<String, Object?> r) => Treatment(
        id: r['id'] as int?,
        scanId: r['scan_id'] as int,
        timestamp: DateTime.fromMillisecondsSinceEpoch(r['timestamp'] as int),
        action: TreatmentAction.values.asNameMap()[r['action']] ?? TreatmentAction.other,
        product: r['product'] as String? ?? '',
        note: r['note'] as String? ?? '',
        followUpAt: r['follow_up_at'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['follow_up_at'] as int),
        followUpDone: r['follow_up_done'] == 1,
      );
}

/// Days to wait before checking again, offered when logging a treatment.
/// Most sprays need 7-14 days to show whether they worked.
const followUpChoices = [3, 7, 14];
