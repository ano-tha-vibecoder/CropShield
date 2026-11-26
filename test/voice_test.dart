import 'dart:convert';
import 'dart:io';

import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/labels.dart';
import 'package:cropshield/core/speech_script.dart';
import 'package:flutter_test/flutter_test.dart';

Decision d(Outcome outcome, String top, {String? second, String? watch, Band band = Band.high}) => Decision(
      outcome: outcome,
      band: band,
      ranked: [Ranked(top, 0.8), Ranked(second ?? 'maize_healthy', 0.2)],
      watchFor: watch,
    );

void main() {
  final labels = LabelSet.parse(File('assets/model/labels.txt').readAsStringSync()).labels;
  final en = (jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map).cast<String, String>();
  final clips = allClipIds(labels).toSet();

  final scripts = [
    resultScript(d(Outcome.diagnosis, 'maize_rust'), actNow: ['Spray now']),
    resultScript(d(Outcome.diagnosis, 'maize_streak_virus', band: Band.medium)),
    resultScript(d(Outcome.diagnosis, 'maize_healthy')),
    resultScript(d(Outcome.mostlyHealthy, 'maize_healthy', watch: 'maize_rust')),
    resultScript(d(Outcome.confusionPair, 'bean_rust', second: 'bean_angular_leaf_spot')),
    resultScript(d(Outcome.unsure, 'maize_rust', band: Band.low)),
  ];

  test('every phrase a result can use has a clip id and an English string', () {
    for (final script in scripts) {
      for (final p in script) {
        if (p.key != null) expect(en[p.key], isNotNull, reason: p.key);
        if (p.clipId != null) expect(clips, contains(p.clipId), reason: p.clipId);
      }
    }
  });

  test('advice is spoken by text-to-speech only, never needs a clip', () {
    final parts = scripts.first;
    final advice = parts.where((p) => p.freeText != null || p.key == 'voice_act_now');
    expect(advice, hasLength(2));
    expect(advice.every((p) => p.ttsOnly && p.clipId == null), isTrue);
  });

  test('a virus is always called a virus; look-alikes always send to the officer', () {
    expect(scripts[1].map((p) => p.key), contains('voice_viral'));
    expect(scripts[4].map((p) => p.key), contains('voice_see_officer'));
    expect(scripts[4].map((p) => p.label).whereType<String>(), ['bean_rust', 'bean_angular_leaf_spot']);
  });

  test('unsure never names a disease', () {
    expect(scripts[5].where((p) => p.label != null), isEmpty);
  });

  test('every result ends with the guide disclaimer', () {
    for (final script in scripts) {
      expect(script.last.key, 'voice_guide');
    }
  });

  test('the recording script lists exactly the clips the app needs', () {
    final rows = const LineSplitter().convert(File('voice/clips_to_record.csv').readAsStringSync()).skip(1);
    expect({for (final r in rows) r.split(',').first}, clips);
  });

  test('recorded clips: report what each language still needs', () {
    for (final lang in ['sn', 'nd']) {
      final dir = Directory('assets/voice/$lang');
      final have = dir.existsSync()
          ? {
              for (final f in dir.listSync().whereType<File>())
                if (!f.uri.pathSegments.last.startsWith('.')) f.uri.pathSegments.last.split('.').first
            }
          : <String>{};
      expect(have.difference(clips), isEmpty, reason: 'unknown clip files in $lang');
      final missing = clips.difference(have);
      // Informational until recordings arrive: the app falls back to English.
      // ignore: avoid_print
      print('$lang: ${clips.length - missing.length}/${clips.length} clips recorded');
    }
  });
}
