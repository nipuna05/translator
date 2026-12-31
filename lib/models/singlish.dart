/// Matching for words typed in English letters, and for near misses.
library;

const _vowels = {
  'අ': 'a', 'ආ': 'a', 'ඇ': 'ae', 'ඈ': 'ae', 'ඉ': 'i', 'ඊ': 'i', 'උ': 'u',
  'ඌ': 'u', 'ඍ': 'ru', 'එ': 'e', 'ඒ': 'e', 'ඓ': 'ai', 'ඔ': 'o', 'ඕ': 'o',
  'ඖ': 'au',
};

const _consonants = {
  'ක': 'k', 'ඛ': 'k', 'ග': 'g', 'ඝ': 'g', 'ඞ': 'ng', 'ඟ': 'ng', 'ච': 'ch',
  'ඡ': 'ch', 'ජ': 'j', 'ඣ': 'j', 'ඤ': 'gn', 'ඥ': 'gn', 'ඦ': 'nj', 'ට': 't',
  'ඨ': 't', 'ඩ': 'd', 'ඪ': 'd', 'ණ': 'n', 'ඬ': 'nd', 'ත': 'th', 'ථ': 'th',
  'ද': 'd', 'ධ': 'd', 'න': 'n', 'ඳ': 'nd', 'ප': 'p', 'ඵ': 'p', 'බ': 'b',
  'භ': 'b', 'ම': 'm', 'ඹ': 'mb', 'ය': 'y', 'ර': 'r', 'ල': 'l', 'ව': 'w',
  'ශ': 'sh', 'ෂ': 'sh', 'ස': 's', 'හ': 'h', 'ළ': 'l', 'ෆ': 'f',
};

const _signs = {
  'ා': 'a', 'ැ': 'ae', 'ෑ': 'ae', 'ි': 'i', 'ී': 'i', 'ු': 'u', 'ූ': 'u',
  'ෘ': 'ru', 'ෲ': 'ru', 'ෙ': 'e', 'ේ': 'e', 'ෛ': 'ai', 'ො': 'o', 'ෝ': 'o',
  'ෞ': 'au',
};

const _halKirima = '්';

/// Writes Sinhala script in English letters, e.g. වතුර → wathura.
String romanize(String sinhala) {
  final out = StringBuffer();
  // A consonant sounds "a" unless a vowel sign or hal kirima follows it.
  var open = false;
  for (final rune in sinhala.runes) {
    final c = String.fromCharCode(rune);
    if (rune >= 0x200B && rune <= 0x200D) continue;
    if (_signs.containsKey(c)) {
      out.write(_signs[c]);
      open = false;
      continue;
    }
    if (c == _halKirima) {
      open = false;
      continue;
    }
    if (open) out.write('a');
    open = _consonants.containsKey(c);
    out.write(_consonants[c] ?? _vowels[c] ?? (c == 'ං' ? 'ng' : c));
  }
  if (open) out.write('a');
  return out.toString();
}

/// Drops the accents of romaji and pinyin: arigatō → arigato.
String plainLetters(String text) {
  const accents = {
    'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔùüǖǘǚǜ',
  };
  var plain = text.toLowerCase();
  accents.forEach((letter, marked) {
    plain = plain.replaceAll(RegExp('[$marked]'), letter);
  });
  return plain;
}

/// Removes the differences between the ways people spell the same sound,
/// so that watura, wathura and vathuraa all compare equal.
String soundKey(String latin) {
  var key = plainLetters(latin).replaceAll(RegExp('[^a-z]'), '');
  const same = {
    'th': 't', 'dh': 'd', 'sh': 's', 'ch': 'c', 'kh': 'k', 'gh': 'g',
    'bh': 'b', 'ph': 'f', 'ae': 'a', 'ou': 'o', 'v': 'w',
  };
  same.forEach((from, to) => key = key.replaceAll(from, to));
  return key.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}

bool isLatin(String text) => RegExp(r"^[a-zA-Z\s'.!?-]+$").hasMatch(text.trim());

/// Number of single-letter changes needed to turn [a] into [b].
int editDistance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final current = [i + 1];
    for (var j = 0; j < b.length; j++) {
      final change = previous[j] + (a[i] == b[j] ? 0 : 1);
      final add = current[j] + 1;
      final remove = previous[j + 1] + 1;
      final best = add < remove ? add : remove;
      current.add(change < best ? change : best);
    }
    previous = current;
  }
  return previous.last;
}
