// What "Read aloud" says for a result, as a list of short phrases.
//
// Each phrase is either a fixed sentence (a UI string key) or a class name,
// so the same script can be spoken two ways:
//   - by the phone's text-to-speech engine, from the strings, or
//   - by playing one recorded clip per phrase, for chiShona and isiNdebele,
//     which Android's speech engines do not have.
// Advice lines are free text, so only text-to-speech reads them.

import 'decision_policy.dart';
import 'labels.dart';

class SpeechPart {
  const SpeechPart.say(this.key, {this.ttsOnly = false})
      : label = null,
        freeText = null;
  const SpeechPart.name(String this.label)
      : key = null,
        freeText = null,
        ttsOnly = false;
  const SpeechPart.text(String this.freeText)
      : key = null,
        label = null,
        ttsOnly = true;

  /// A UI string key, recorded as clip `<key>`.
  final String? key;

  /// A class label, spoken as its display name, recorded as clip `label_<label>`.
  final String? label;

  /// Advice text: text-to-speech only, never a clip.
  final String? freeText;

  /// Read only by text-to-speech in the app language (advice and its
  /// heading): skipped when playing clips or falling back to English.
  final bool ttsOnly;

  /// Clip file name without extension; null when [ttsOnly].
  String? get clipId => ttsOnly ? null : key ?? 'label_$label';
}

/// The script for one result. [actNow] is the advice's "act now" list in
/// the reading language (empty when advice is not reviewed yet).
List<SpeechPart> resultScript(Decision d, {List<String> actNow = const []}) {
  final parts = <SpeechPart>[];
  switch (d.outcome) {
    case Outcome.unsure:
      return const [SpeechPart.say('voice_unsure'), SpeechPart.say('voice_guide')];
    case Outcome.mostlyHealthy:
      parts.addAll([
        const SpeechPart.say('voice_mostly_healthy'),
        const SpeechPart.say('voice_watch_for'),
        SpeechPart.name(d.watchFor!),
      ]);
    case Outcome.confusionPair:
      parts.addAll([
        const SpeechPart.say('voice_one_of_two'),
        SpeechPart.name(d.ranked[0].label),
        const SpeechPart.say('voice_or'),
        SpeechPart.name(d.ranked[1].label),
        const SpeechPart.say('voice_see_officer'),
      ]);
    case Outcome.diagnosis:
      parts.addAll([
        SpeechPart.say(isHealthy(d.top.label) ? 'voice_looks' : 'voice_likely'),
        SpeechPart.name(d.top.label),
      ]);
      if (d.isViral) parts.add(const SpeechPart.say('voice_viral'));
  }
  parts.add(SpeechPart.say('voice_band_${d.band.name}'));
  if (actNow.isNotEmpty) {
    parts.add(const SpeechPart.say('voice_act_now', ttsOnly: true));
    parts.addAll(actNow.map(SpeechPart.text));
  }
  parts.add(const SpeechPart.say('voice_guide'));
  return parts;
}

/// Every clip a language needs so any result can be read without
/// text-to-speech: the fixed sentences plus one name per class.
List<String> allClipIds(List<String> labels) => [
      'voice_unsure',
      'voice_guide',
      'voice_mostly_healthy',
      'voice_watch_for',
      'voice_one_of_two',
      'voice_or',
      'voice_see_officer',
      'voice_looks',
      'voice_likely',
      'voice_viral',
      // Low band never gets here: unsure returns before the band line.
      for (final b in [Band.high, Band.medium]) 'voice_band_${b.name}',
      for (final l in labels) 'label_$l',
    ];
