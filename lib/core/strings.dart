// UI strings. Every visible string comes from assets/i18n/<lang>.json.
// A missing key in Shona or Ndebele falls back to English, never blank.

import 'dart:convert';

class Strings {
  Strings(this.lang, this._primary, this._fallback);

  factory Strings.fromJson(String lang, String primaryJson, String englishJson) {
    Map<String, String> read(String s) =>
        (jsonDecode(s) as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString()));
    final en = read(englishJson);
    return Strings(lang, lang == 'en' ? en : read(primaryJson), en);
  }

  final String lang;
  final Map<String, String> _primary;
  final Map<String, String> _fallback;

  /// `t('result_share_text', {'name': 'Bean rust'})` replaces `{name}`.
  String t(String key, [Map<String, String> params = const {}]) {
    final p = _primary[key];
    var s = (p != null && p.trim().isNotEmpty) ? p : (_fallback[key] ?? key);
    params.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  Set<String> get englishKeys => _fallback.keys.toSet();
}

const supportedLanguages = {'en': 'English', 'sn': 'chiShona', 'nd': 'isiNdebele'};
