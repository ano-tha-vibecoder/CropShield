import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import '../core/labels.dart';
import 'app.dart';
import 'widgets.dart';

/// Every class the model knows, grouped by crop, read from the same advice
/// files as the result screen. Works offline like the rest of the app.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  Crop? _crop;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final lang = services.settings.lang;
    final query = _search.text.trim().toLowerCase();
    final labels = services.labels.labels;

    final byCrop = <Crop, List<String>>{};
    for (final label in labels) {
      final crop = cropOf(label);
      if (_crop != null && crop != _crop) continue;
      final name = services.advice.displayName(label, lang);
      if (query.isNotEmpty && !name.toLowerCase().contains(query)) continue;
      byCrop.putIfAbsent(crop, () => []).add(label);
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.t('library_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(IconlyLight.search),
              hintText: s.t('library_search', {'n': '${labels.length}'}),
              filled: true,
              fillColor: context.tones.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.tones.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.tones.line),
              ),
            ),
          ),
          const SizedBox(height: 10),
          CropFilter(selected: _crop, onChanged: (c) => setState(() => _crop = c)),
          const SizedBox(height: 6),
          if (byCrop.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Center(child: Text(s.t('library_empty'))),
            ),
          for (final e in byCrop.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 6),
              child: Text('${s.t('crop_${e.key.name}')} · ${e.value.length}',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
            for (final label in e.value) ...[
              _ConditionTile(label: label),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

/// "All" plus one chip per crop. Shared by Library and History.
class CropFilter extends StatelessWidget {
  const CropFilter({super.key, required this.selected, required this.onChanged});

  final Crop? selected;
  final ValueChanged<Crop?> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Wrap(spacing: 6, runSpacing: 6, children: [
      ChoiceChip(label: Text(s.t('filter_all')), selected: selected == null, onSelected: (_) => onChanged(null)),
      for (final crop in Crop.values)
        ChoiceChip(
          label: Text(s.t('crop_${crop.name}')),
          selected: selected == crop,
          onSelected: (_) => onChanged(crop),
        ),
    ]);
  }
}

class _ConditionTile extends StatelessWidget {
  const _ConditionTile({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final lang = services.settings.lang;
    final viral = viralClasses.contains(label);
    final healthy = isHealthy(label);
    final ready = services.advice.get(label, lang) != null;
    final subtitle = viral
        ? s.t('library_viral_sub')
        : healthy
            ? s.t('library_healthy_sub')
            : s.t(ready ? 'library_ready' : 'library_pending');

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        title: Text(services.advice.displayName(label, lang), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: viral
            ? Pill(text: s.t('tag_virus'), colors: context.tones.disease)
            : healthy
                ? Pill(text: s.t('tag_healthy'), colors: context.tones.healthy)
                : const Icon(IconlyLight.arrowRight2),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ConditionScreen(label: label))),
      ),
    );
  }
}

/// One class from the library: what it is and what to do about it.
class ConditionScreen extends StatelessWidget {
  const ConditionScreen({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final lang = services.settings.lang;
    final name = services.advice.displayName(label, lang);
    final viral = viralClasses.contains(label);
    final healthy = isHealthy(label);
    final colors = healthy ? context.tones.healthy : context.tones.disease;

    return Scaffold(
      appBar: AppBar(title: Text(s.t('crop_${cropOf(label).name}'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: colors.$1, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: colors.$2)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                if (viral) Pill(text: s.t('tag_virus'), colors: context.tones.disease, icon: IconlyBold.danger),
                if (healthy) Pill(text: s.t('tag_healthy'), colors: context.tones.healthy, icon: IconlyBold.tickSquare),
              ]),
              if (viral) ...[const SizedBox(height: 8), Text(s.t('result_viral_note'))],
            ]),
          ),
          const SizedBox(height: 12),
          AdviceCard(title: name, record: services.advice.get(label, lang), initiallyExpanded: true),
          const Divider(height: 32),
          Text(s.t('disclaimer'), style: Theme.of(context).textTheme.bodySmall),
          if (kDebugMode)
            Text('label: $label', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
