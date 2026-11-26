// Manual dependency injection: everything the screens need, built once
// at startup. No DI framework for a solo MVP (spec section 5).

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/advice.dart';
import '../core/decision_policy.dart';
import '../core/labels.dart';
import '../core/strings.dart';
import 'classifier.dart';
import 'scan_repository.dart';
import 'voice.dart';

class ModelInfo {
  ModelInfo({required this.version, required this.policy});
  final String version;
  final PolicyConfig policy;
}

/// Language choice + the strings for it. Screens rebuild on change.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs, this._english, this.strings);

  final SharedPreferences _prefs;
  final String _english;
  Strings strings;

  String get lang => strings.lang;

  /// English strings, for the read-aloud fallback when a language has no voice.
  Strings get english => Strings.fromJson('en', _english, _english);

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final en = await rootBundle.loadString('assets/i18n/en.json');
    final lang = prefs.getString('lang') ?? 'en';
    final s = Strings.fromJson(lang, await rootBundle.loadString('assets/i18n/$lang.json'), en);
    return AppSettings._(prefs, en, s);
  }

  Future<void> setLanguage(String lang) async {
    strings = Strings.fromJson(lang, await rootBundle.loadString('assets/i18n/$lang.json'), _english);
    await _prefs.setString('lang', lang);
    notifyListeners();
  }

  /// First-run screens seen (language picked, how-it-works read).
  bool get onboarded => _prefs.getBool('onboarded') ?? false;

  Future<void> setOnboarded(bool done) async {
    await _prefs.setBool('onboarded', done);
    notifyListeners();
  }

  /// Follows the phone unless the farmer picks light or dark in About.
  ThemeMode get themeMode => ThemeMode.values.asNameMap()[_prefs.getString('theme')] ?? ThemeMode.system;

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString('theme', mode.name);
    notifyListeners();
  }
}

/// Advice for the chosen language, falling back to English per record,
/// never to blank. Release builds only show reviewed records.
class AdviceRepository {
  AdviceRepository(this._byLang);
  final Map<String, Map<String, AdviceRecord>> _byLang;

  static Future<AdviceRepository> load() async {
    final out = <String, Map<String, AdviceRecord>>{};
    for (final lang in supportedLanguages.keys) {
      out[lang] = parseAdvice(await rootBundle.loadString('assets/advice/advice_$lang.json'));
    }
    return AdviceRepository(out);
  }

  AdviceRecord? get(String label, String lang) {
    bool usable(AdviceRecord? r) => r != null && r.hasContent && (kDebugMode || r.isReviewed);
    final local = _byLang[lang]?[label];
    if (usable(local)) return local;
    final en = _byLang['en']?[label];
    return usable(en) ? en : null;
  }

  /// Display name even when the advice body is not ready yet.
  String displayName(String label, String lang) {
    for (final l in [lang, 'en']) {
      final n = _byLang[l]?[label]?.displayName ?? '';
      if (n.trim().isNotEmpty) return n;
    }
    final words = label.split('_').skip(1).join(' ');
    return words.isEmpty ? label : words[0].toUpperCase() + words.substring(1);
  }
}

class AppServices {
  AppServices({
    required this.settings,
    required this.labels,
    required this.model,
    required this.classifier,
    required this.advice,
    required this.scans,
    required this.voice,
  });

  final AppSettings settings;
  final LabelSet labels;
  final ModelInfo model;
  final Classifier classifier;
  final AdviceRepository advice;
  final ScanRepository scans;
  final VoiceReadout voice;

  static Future<AppServices> init(AppSettings settings) async {
    final labels = LabelSet.parse(await rootBundle.loadString('assets/model/labels.txt'));
    final meta = jsonDecode(await rootBundle.loadString('assets/model/model_meta.json')) as Map<String, dynamic>;
    final policy = PolicyConfig.fromJson(
        jsonDecode(await rootBundle.loadString('assets/model/policy_config.json')) as Map<String, dynamic>);
    final classifier = await Classifier.load(labels);
    return AppServices(
      settings: settings,
      labels: labels,
      model: ModelInfo(version: meta['model_version'] as String? ?? 'unknown', policy: policy),
      classifier: classifier,
      advice: await AdviceRepository.load(),
      scans: await ScanRepository.open(),
      voice: await VoiceReadout.load(),
    );
  }
}
