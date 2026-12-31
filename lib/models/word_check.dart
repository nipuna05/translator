import 'entry.dart';
import 'language.dart';

/// The longest single word or phrase a user may save.
const maxWordLength = 60;

/// Unicode scripts a language is written in. The others use Latin letters.
const _scripts = {
  'si': ['Sinh'],
  'ta': ['Taml'],
  'hi': ['Deva'],
  'ml': ['Mlym'],
  'te': ['Telu'],
  'bn': ['Beng'],
  'ur': ['Arab'],
  'ar': ['Arab'],
  'zh-CN': ['Hani'],
  'ja': ['Hani', 'Hira', 'Kana'],
  'ko': ['Hang'],
  'th': ['Thai'],
  'ru': ['Cyrl'],
};

/// Whether a language is written in English (Latin) letters.
bool usesLatinLetters(String lang) => !_scripts.containsKey(lang);

final _letter = RegExp(r'\p{L}', unicode: true);

/// What is wrong with the words typed for [lang], or null when they are fine.
/// It catches the wrong kind of letters and over-long text; it cannot tell
/// whether the meaning is right.
String? checkWords(String text, String lang) {
  final words = splitWords(text);
  if (words.isEmpty) return 'Enter at least one word';
  final scripts = _scripts[lang] ?? const ['Latn'];
  final allowed = RegExp(
    '[${scripts.map((s) => '\\p{Script_Extensions=$s}').join()}]',
    unicode: true,
  );
  final name = languageOf(lang).name;
  for (final word in words) {
    if (word.runes.length > maxWordLength) {
      return 'Keep each word or phrase under $maxWordLength letters';
    }
    final letters = _letter.allMatches(word).map((m) => m[0]!);
    if (letters.isEmpty || !letters.every(allowed.hasMatch)) {
      return 'Use $name letters only';
    }
  }
  return null;
}
