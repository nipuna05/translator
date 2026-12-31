import 'entry.dart';
import 'singlish.dart';

/// How to say the main word of [lang], written in English letters. Empty when
/// it is not known, or when the word is already in English letters.
String pronunciation(Entry entry, String lang) {
  final saved = entry.readings[lang];
  if (saved != null && saved.isNotEmpty) return saved;
  final words = entry.wordsFor(lang);
  if (words.isEmpty) return '';
  return switch (lang) {
    'si' => romanize(words.first),
    'ta' => romanizeTamil(words.first),
    _ => '',
  };
}

const _vowels = {
  'அ': 'a', 'ஆ': 'aa', 'இ': 'i', 'ஈ': 'ee', 'உ': 'u', 'ஊ': 'oo', 'எ': 'e',
  'ஏ': 'e', 'ஐ': 'ai', 'ஒ': 'o', 'ஓ': 'o', 'ஔ': 'au',
};
const _consonants = {
  'க': 'k', 'ங': 'ng', 'ச': 's', 'ஞ': 'nj', 'ட': 't', 'ண': 'n', 'த': 'th',
  'ந': 'n', 'ப': 'p', 'ம': 'm', 'ய': 'y', 'ர': 'r', 'ல': 'l', 'வ': 'v',
  'ழ': 'zh', 'ள': 'l', 'ற': 'r', 'ன': 'n', 'ஜ': 'j', 'ஷ': 'sh', 'ஸ': 's',
  'ஹ': 'h',
};
const _signs = {
  'ா': 'aa', 'ி': 'i', 'ீ': 'ee', 'ு': 'u', 'ூ': 'oo', 'ெ': 'e', 'ே': 'e',
  'ை': 'ai', 'ொ': 'o', 'ோ': 'o', 'ௌ': 'au',
};
const _pulli = '்';

/// A simple Tamil romanization, e.g. நன்றி → nanri.
String romanizeTamil(String tamil) {
  final out = StringBuffer();
  // A consonant sounds "a" unless a vowel sign or pulli follows it.
  var open = false;
  for (final rune in tamil.runes) {
    final c = String.fromCharCode(rune);
    if (_signs.containsKey(c) || c == _pulli) {
      out.write(_signs[c] ?? '');
      open = false;
      continue;
    }
    if (open) out.write('a');
    open = _consonants.containsKey(c);
    out.write(_consonants[c] ?? _vowels[c] ?? c);
  }
  if (open) out.write('a');
  return out.toString();
}
