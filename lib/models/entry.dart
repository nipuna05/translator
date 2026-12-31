/// Where an entry came from. Also the order of trust when showing results.
enum Origin { user, builtin, online }

/// One meaning, written in any number of languages.
///
/// `words[lang]` lists the words for this meaning: the first is the main one,
/// the rest are synonyms. Because an entry is a meaning rather than a pair,
/// it can be translated in any direction.
class Entry {
  Entry({
    required this.words,
    this.pos = '',
    this.singlish = '',
    this.examples = const {},
    this.readings = const {},
    this.origin = Origin.user,
    String? id,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString();

  final String id;
  final String pos;

  /// Sinhala written in English letters. Typed by the user, and matched like a spelling.
  final String singlish;
  final Map<String, List<String>> words;
  final Map<String, String> examples;

  /// How the main word is said, in English letters, per language.
  final Map<String, String> readings;
  final Origin origin;

  List<String> wordsFor(String lang) => words[lang] ?? const [];

  bool matches(String lang, String query) =>
      wordsFor(lang).any((w) => normalize(w) == query);

  Map<String, dynamic> toJson() => {
        'id': id,
        'pos': pos,
        if (singlish.isNotEmpty) 'singlish': singlish,
        'words': words,
        if (examples.isNotEmpty) 'examples': examples,
        if (readings.isNotEmpty) 'readings': readings,
      };

  factory Entry.fromJson(Map<String, dynamic> json, Origin origin) => Entry(
        id: json['id'] as String?,
        pos: json['pos'] as String? ?? '',
        singlish: json['singlish'] as String? ?? '',
        origin: origin,
        words: (json['words'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, List<String>.from(v as List)),
        ),
        examples: Map<String, String>.from(json['examples'] as Map? ?? const {}),
        readings: Map<String, String>.from(json['readings'] as Map? ?? const {}),
      );
}

/// Makes typed text comparable: case, extra spaces, end punctuation and the
/// invisible joiners that Sinhala keyboards insert differently.
String normalize(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[\u200B-\u200D\uFEFF]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll(RegExp(r'[.!?,;:]+$'), '')
    .trim();

/// Splits "a, b, c" typed by a user into separate words, without repeats.
List<String> splitWords(String text) {
  final seen = <String>{};
  return [
    for (final part in text.split(RegExp(r'[,;|\n]')))
      if (part.trim().isNotEmpty && seen.add(normalize(part))) part.trim(),
  ];
}
