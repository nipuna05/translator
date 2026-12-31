import 'package:flutter/material.dart';

import '../widgets/backdrop.dart';
import '../models/entry.dart';
import '../models/language.dart';
import '../services/dictionary.dart';
import '../widgets/script_keyboard.dart';

/// Adds or edits one of the user's words. Both the source and the output side
/// take several words separated by commas: the first is the main one.
class WordForm extends StatefulWidget {
  const WordForm({
    super.key,
    required this.dictionary,
    required this.from,
    required this.to,
    required this.entry,
    this.focusOutput = false,
  });

  final Dictionary dictionary;
  final String from;
  final String to;
  final Entry entry;
  final bool focusOutput;

  @override
  State<WordForm> createState() => _WordFormState();
}

class _WordFormState extends State<WordForm> {
  static const _types = ['', 'noun', 'verb', 'adjective', 'adverb', 'pronoun', 'phrase', 'other'];

  final _form = GlobalKey<FormState>();
  late final _source = _controller(widget.from);
  late final _target = _controller(widget.to);
  late final _example =
      TextEditingController(text: widget.entry.examples[widget.to] ?? '');
  late final _singlish = TextEditingController(text: widget.entry.singlish);
  late String _pos = widget.entry.pos;

  bool get _fromSinhala => widget.from == 'si';

  /// The language whose on-screen keyboard is open, if any.
  late String? _keyboard = _initialKeyboard();

  String? _initialKeyboard() {
    final lang = widget.focusOutput ? widget.to : widget.from;
    return keyboards.containsKey(lang) ? lang : null;
  }

  TextEditingController _controller(String lang) =>
      TextEditingController(text: widget.entry.wordsFor(lang).join(', '));

  @override
  void dispose() {
    _source.dispose();
    _target.dispose();
    _example.dispose();
    _singlish.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final old = widget.entry;
    final examples = {...old.examples};
    final example = _example.text.trim();
    example.isEmpty ? examples.remove(widget.to) : examples[widget.to] = example;
    // A saved pronunciation only stays while its word is unchanged.
    final words = {
      ...old.words,
      widget.from: splitWords(_source.text),
      widget.to: splitWords(_target.text),
    };
    final readings = {
      for (final r in old.readings.entries)
        if (words[r.key]?.firstOrNull == old.wordsFor(r.key).firstOrNull)
          r.key: r.value,
    };
    await widget.dictionary.saveUserWord(Entry(
      id: old.id,
      pos: _pos,
      singlish: _singlish.text.trim(),
      examples: examples,
      readings: readings,
      // Keeps the other languages of a copied or edited entry.
      words: words,
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

  /// A word box, with its on-screen keyboard underneath when open.
  Widget _wordField(TextEditingController controller, String lang, bool focus,
      {Widget? below}) {
    final open = _keyboard == lang;
    return Column(children: [
      TextFormField(
        controller: controller,
        autofocus: focus,
        // Keeps the phone's own keyboard away while ours is open.
        keyboardType: open ? TextInputType.none : TextInputType.text,
        showCursor: true,
        decoration: InputDecoration(
          labelText: languageOf(lang).label,
          helperText: 'Main word first, then synonyms, separated by commas',
          helperMaxLines: 2,
          suffixIcon: !keyboards.containsKey(lang)
              ? null
              : KeyboardIcon(
                  name: languageOf(lang).name,
                  open: open,
                  onPressed: () => setState(() => _keyboard = open ? null : lang),
                ),
        ),
        validator: (v) => splitWords(v ?? '').isEmpty ? 'Enter at least one word' : null,
      ),
      // Above the keyboard, which would otherwise push it out of sight.
      if (below != null) ...[const SizedBox(height: 16), below],
      if (keyboards.containsKey(lang))
        KeyboardHint(
          name: languageOf(lang).name,
          open: open,
          onPressed: () => setState(() => _keyboard = open ? null : lang),
        ),
      if (open) ...[
        ScriptKeyboard(lang: lang, controller: controller),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => Backdrop(child: Scaffold(
        appBar: AppBar(title: const Text('Save word')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _wordField(
                      _source,
                      widget.from,
                      !widget.focusOutput,
                      below: !_fromSinhala
                          ? null
                          : TextFormField(
                              controller: _singlish,
                              decoration: const InputDecoration(
                                labelText: 'Singlish (optional)',
                                helperText: 'Sinhala in English letters, for example: watura',
                                helperMaxLines: 2,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    _wordField(_target, widget.to, widget.focusOutput),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _pos,
                      decoration: const InputDecoration(labelText: 'Word type'),
                      items: [
                        for (final t in {..._types, _pos})
                          DropdownMenuItem(value: t, child: Text(t.isEmpty ? 'Not set' : t)),
                      ],
                      onChanged: (v) => _pos = v!,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _example,
                      decoration: const InputDecoration(labelText: 'Example (optional)'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _save, child: const Text('Save on this device')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
}
