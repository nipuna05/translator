import 'package:flutter/material.dart';

String _range(int first, int last) => String.fromCharCodes([
      for (var c = first; c <= last; c++) c,
    ]);

/// Rows of keys for each language that has its own letters. A key is one
/// character, or a list entry when it is a sequence.
final Map<String, List<List<String>>> keyboards = {
  'si': [
    'අ ආ ඇ ඈ ඉ ඊ උ ඌ එ ඒ ඓ ඔ ඕ ඖ'.split(' '),
    'ක ඛ ග ඝ ඟ ච ඡ ජ ඣ ඤ ඥ'.split(' '),
    'ට ඨ ඩ ඪ ණ ඬ ත ථ ද ධ න ඳ'.split(' '),
    'ප ඵ බ භ ම ඹ ය ර ල ව'.split(' '),
    'ශ ෂ ස හ ළ ෆ'.split(' '),
    // Vowel signs, then hal kirima, anusvara, visarga, rakar and yansa.
    'ා ැ ෑ ි ී ු ූ ෘ ෙ ේ ෛ ො ෝ ෞ'.split(' '),
    ['්', 'ං', 'ඃ', '්\u200Dර', '්\u200Dය', 'ර්\u200D'],
  ],
  'ta': [
    'அ ஆ இ ஈ உ ஊ எ ஏ ஐ ஒ ஓ ஔ ஃ'.split(' '),
    'க ங ச ஞ ட ண த ந ப ம ய ர'.split(' '),
    'ல வ ழ ள ற ன ஜ ஷ ஸ ஹ'.split(' '),
    'ா ி ீ ு ூ ெ ே ை ொ ோ ௌ ்'.split(' '),
  ],
  // Other scripts are shown in alphabet (Unicode) order.
  for (final (code, chars) in [
    ('hi', '${_range(0x0905, 0x0939)}${_range(0x093E, 0x094D)}ं'),
    ('bn', 'অআইঈউঊঋএঐওঔকখগঘঙচছজঝঞটঠডঢণতথদধনপফবভমযরলশষসহািীুূৃেৈোৌ্ংঃঁ'),
    ('ml', '${_range(0x0D05, 0x0D0C)}${_range(0x0D0E, 0x0D10)}${_range(0x0D12, 0x0D39)}ാിീുൂൃെേൈൊോൌ്ംഃ'),
    ('te', '${_range(0x0C05, 0x0C0C)}${_range(0x0C0E, 0x0C10)}${_range(0x0C12, 0x0C28)}${_range(0x0C2A, 0x0C39)}ాిీుూృెేైొోౌ్ంః'),
    ('th', '${_range(0x0E01, 0x0E3A)}${_range(0x0E40, 0x0E4C)}'),
    ('ru', _range(0x0430, 0x044F)),
    ('ar', '${_range(0x0621, 0x063A)}${_range(0x0641, 0x064A)}'),
    ('ur', 'آابپتٹثجچحخدڈذرڑزژسشصضطظعغفقکگلمنںوہھءیے'),
  ])
    code: [chars.split('')],
};

/// An on-screen keyboard that types into [controller] at the cursor.
class ScriptKeyboard extends StatelessWidget {
  const ScriptKeyboard({
    super.key,
    required this.lang,
    required this.controller,
    this.onChanged,
  });

  final String lang;
  final TextEditingController controller;

  /// Called after a key, which the text field itself does not report.
  final VoidCallback? onChanged;

  TextSelection get _selection {
    final s = controller.selection;
    return s.isValid ? s : TextSelection.collapsed(offset: controller.text.length);
  }

  void _replace(int start, int end, String text) {
    controller.value = TextEditingValue(
      text: controller.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    onChanged?.call();
  }

  void _type(String text) => _replace(_selection.start, _selection.end, text);

  /// Removes the selection, or else the one character before the cursor.
  void _backspace() {
    final s = _selection;
    if (!s.isCollapsed) return _replace(s.start, s.end, '');
    if (s.start > 0) _replace(s.start - 1, s.start, '');
  }

  static String _label(String key) {
    // Repaya only shows when it sits on a letter, so show it on one.
    if (key == 'ර්\u200D') return '$keyක';
    return RegExp(r'^\p{M}', unicode: true).hasMatch(key) ? '◌$key' : key;
  }

  Widget _key(Widget child, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(40, 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        onPressed: onTap,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(fontSize: 18);
    // Tapping a key must not take the cursor out of the text field.
    return TextFieldTapRegion(
      child: ExcludeFocus(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final row in keyboards[lang]!)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(spacing: 4, runSpacing: 4, children: [
                  // A dotted circle shows where a combining sign will sit.
                  for (final k in row)
                    _key(
                      Text(_label(k), style: text),
                      () => _type(k),
                    ),
                ]),
              ),
            Wrap(spacing: 4, children: [
              _key(const Text('Space'), () => _type(' ')),
              _key(const Text(','), () => _type(', ')),
              _key(const Icon(Icons.backspace_outlined, semanticLabel: 'Backspace'), _backspace),
            ]),
          ],
        ),
      ),
    );
  }
}

/// The keyboard icon inside a text box.
class KeyboardIcon extends StatelessWidget {
  const KeyboardIcon({
    super.key,
    required this.name,
    required this.open,
    required this.onPressed,
  });

  /// The language of the keyboard.
  final String name;
  final bool open;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: open ? 'Hide keyboard' : '$name keyboard',
        icon: Icon(open ? Icons.keyboard_hide : Icons.keyboard),
        onPressed: onPressed,
      );
}

/// The clickable sentence under a text box that says the keyboard is there.
class KeyboardHint extends StatelessWidget {
  const KeyboardHint({
    super.key,
    required this.name,
    required this.open,
    required this.onPressed,
  });

  final String name;
  final bool open;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: Icon(open ? Icons.keyboard_hide : Icons.touch_app),
          label: Text(
            open
                ? 'Hide the $name keyboard'
                : 'Click here to type with the $name virtual keyboard',
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
          onPressed: onPressed,
        ),
      );
}
