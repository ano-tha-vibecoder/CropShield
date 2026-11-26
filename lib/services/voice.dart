// "Read aloud" for results. Prefers, in order:
//   1. recorded clips in assets/voice/<lang>/ (chiShona, isiNdebele: a
//      native speaker beats any engine, and Android has none for them),
//   2. the phone's own text-to-speech in the app language,
//   3. English text-to-speech, with a note that the language is missing.
// All offline: the phone's engine must have its voice data installed.

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/speech_script.dart';
import '../core/strings.dart';

enum VoiceMode { clips, tts, englishFallback, unavailable }

/// Text-to-speech locales to try for each app language.
const _ttsLocales = {
  'en': ['en-GB', 'en-US', 'en'],
  'sn': ['sn-ZW', 'sn'],
  'nd': ['nd-ZW', 'nd'],
};

const _clipExtensions = ['m4a', 'mp3', 'ogg'];

class VoiceReadout {
  VoiceReadout._(this._assets);

  final Set<String> _assets;
  // Created on first use, so screens can be built without the plugins.
  late final _tts = FlutterTts();
  late final _player = AudioPlayer();

  /// True while something is being read; screens show a stop button.
  final speaking = ValueNotifier<bool>(false);
  int _run = 0;

  /// No clips and no engine set-up: for rendering screens in tests.
  @visibleForTesting
  VoiceReadout.silent() : _assets = const {};

  static Future<VoiceReadout> load() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final voice = VoiceReadout._(manifest.listAssets().where((a) => a.startsWith('assets/voice/')).toSet());
    try {
      await voice._tts.awaitSpeakCompletion(true);
      // Slower than default: clearer outdoors and for second-language listeners.
      await voice._tts.setSpeechRate(0.42);
    } catch (_) {}
    return voice;
  }

  String? _clipAsset(String lang, String clipId) {
    for (final ext in _clipExtensions) {
      final a = 'assets/voice/$lang/$clipId.$ext';
      if (_assets.contains(a)) return a;
    }
    return null;
  }

  /// Clips recorded so far for [lang], out of [allClipIds]. For About.
  int clipCount(String lang, List<String> clipIds) => clipIds.where((c) => _clipAsset(lang, c) != null).length;

  Future<String?> _ttsLocale(String lang) async {
    for (final l in _ttsLocales[lang] ?? [lang]) {
      try {
        if (await _tts.isLanguageAvailable(l) == true) return l;
      } catch (_) {
        return null; // no engine at all
      }
    }
    return null;
  }

  Future<VoiceMode> modeFor(String lang, List<String> clipIds) async {
    if (lang != 'en' && clipIds.every((c) => _clipAsset(lang, c) != null)) return VoiceMode.clips;
    if (await _ttsLocale(lang) != null) return VoiceMode.tts;
    if (await _ttsLocale('en') != null) return VoiceMode.englishFallback;
    return VoiceMode.unavailable;
  }

  /// Reads [parts]. [names] gives a label's display name per language.
  /// Returns the mode used, so the screen can explain a fallback.
  Future<VoiceMode> speak({
    required List<SpeechPart> parts,
    required String lang,
    required Strings strings,
    required Strings english,
    required String Function(String label, String lang) names,
  }) async {
    await stop();
    final run = ++_run;
    final clipParts = parts.where((p) => p.clipId != null).toList();
    final mode = await modeFor(lang, [for (final p in clipParts) p.clipId!]);
    if (mode == VoiceMode.unavailable) return mode;

    speaking.value = true;
    try {
      if (mode == VoiceMode.clips) {
        for (final p in clipParts) {
          if (run != _run) break;
          final done = _player.onPlayerComplete.first;
          await _player.play(AssetSource(_clipAsset(lang, p.clipId!)!.substring('assets/'.length)));
          await done;
        }
      } else {
        final readLang = mode == VoiceMode.tts ? lang : 'en';
        final s = mode == VoiceMode.tts ? strings : english;
        await _tts.setLanguage((await _ttsLocale(readLang))!);
        // One utterance per part: natural pauses, and stop() takes effect
        // between parts. The English fallback skips the advice, which is in
        // the app language.
        for (final p in mode == VoiceMode.tts ? parts : clipParts) {
          if (run != _run) break;
          await _tts.speak(p.freeText ?? (p.key != null ? s.t(p.key!) : names(p.label!, readLang)));
        }
      }
    } catch (e) {
      debugPrint('voice failed: $e');
    } finally {
      if (run == _run) speaking.value = false;
    }
    return mode;
  }

  Future<void> stop() async {
    _run++;
    speaking.value = false;
    try {
      await _tts.stop();
      await _player.stop();
    } catch (_) {}
  }
}
