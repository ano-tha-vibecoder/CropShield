import 'dart:convert';
import 'dart:io';

import 'package:cropshield/core/advice.dart';
import 'package:cropshield/core/labels.dart';
import 'package:cropshield/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final labels = LabelSet.parse(File('assets/model/labels.txt').readAsStringSync()).labels;

  test('every advice file parses and has no records for unknown labels', () {
    for (final lang in supportedLanguages.keys) {
      final advice = parseAdvice(File('assets/advice/advice_$lang.json').readAsStringSync());
      expect(advice.keys.toSet().difference(labels.toSet()), isEmpty, reason: lang);
    }
  });

  test('English advice has a record and display name for every label', () {
    final advice = parseAdvice(File('assets/advice/advice_en.json').readAsStringSync());
    for (final l in labels) {
      expect(advice[l]?.displayName.trim(), isNotEmpty, reason: l);
      expect(advice[l]!.isViral, viralClasses.contains(l), reason: l);
    }
  });

  test('validator catches the content rules', () {
    final bad = parseAdvice(jsonEncode({
      'maize_streak_virus': {
        'display_name': 'Maize streak virus',
        'is_viral': true,
        'act_now': ['x'],
        'chemical_control': [
          {'active_ingredient': 'something', 'note': ''}
        ],
      },
      'maize_healthy': {'display_name': 'Healthy maize', 'act_now': ['x']},
    }));
    final problems = validateAdvice(bad, ['maize_streak_virus', 'maize_healthy'], 'en').join('\n');
    expect(problems, contains('viral class must not list a chemical cure'));
    expect(problems, contains('chemical control without a cited source'));
    expect(problems, contains('healthy classes need prevention tips'));
    expect(problems, contains('no reviewed_by'));
  });

  test('UI strings: missing translation falls back to English, never blank', () {
    final en = File('assets/i18n/en.json').readAsStringSync();
    final s = Strings.fromJson('sn', jsonEncode({'yes': 'Hongu', 'no': ''}), en);
    expect(s.t('yes'), 'Hongu');
    expect(s.t('no'), 'No');
    expect(s.t('result_pair_title', {'a': 'A', 'b': 'B'}), 'A or B');
  });

  test('Shona and Ndebele string files contain only keys English has', () {
    final en = (jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map).keys.toSet();
    for (final lang in ['sn', 'nd']) {
      final keys = (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map)
          .keys
          .where((k) => !(k as String).startsWith('@@'))
          .toSet();
      expect(keys.difference(en), isEmpty, reason: lang);
    }
  });

  test('translations keep exactly the English {placeholders}', () {
    final en = (jsonDecode(File('assets/i18n/en.json').readAsStringSync()) as Map).cast<String, String>();
    Set<String> holes(String s) => RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();
    for (final lang in ['sn', 'nd']) {
      final t = (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map).cast<String, String>();
      for (final e in t.entries.where((e) => !e.key.startsWith('@@'))) {
        expect(holes(e.value), holes(en[e.key]!), reason: '$lang ${e.key}');
      }
    }
  });
}
