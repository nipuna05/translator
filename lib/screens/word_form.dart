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

  /// The on-screen keyboard for the "From" language, when it has one.
  late bool _keyboard = _hasKeyboard && !widget.focusOutput;
  bool get _hasKeyboard => keyboards.containsKey(widget.from);

  bool get _hasSinhala => widget.from == 'si' || widget.to == 'si';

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
    await widget.dictionary.saveUserWord(Entry(
      id: old.id,
      pos: _pos,
      singlish: _singlish.text.trim(),
      examples: examples,
      // Keeps the other languages of a copied or edited entry.
      words: {
        ...old.words,
        widget.from: splitWords(_source.text),
        widget.to: splitWords(_target.text),
      },
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget _wordField(TextEditingController controller, String lang, bool focus,
          {bool onScreen = false, Widget? toggle}) =>
      TextFormField(
        controller: controller,
        autofocus: focus,
        // Keeps the phone's own keyboard away while ours is open.
        keyboardType: onScreen ? TextInputType.none : TextInputType.text,
        showCursor: true,
        decoration: InputDecoration(
          suffixIcon: toggle,
          labelText: languageOf(lang).label,
          helperText: 'Main word first, then synonyms, separated by commas',
          helperMaxLines: 2,
        ),
        validator: (v) => splitWords(v ?? '').isEmpty ? 'Enter at least one word' : null,
      );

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
                      onScreen: _keyboard,
                      toggle: !_hasKeyboard
                          ? null
                          : IconButton(
                              tooltip: _keyboard
                                  ? 'Hide keyboard'
                                  : '${languageOf(widget.from).name} keyboard',
                              icon: Icon(_keyboard ? Icons.keyboard_hide : Icons.keyboard),
                              onPressed: () => setState(() => _keyboard = !_keyboard),
                            ),
                    ),
                    if (_keyboard) ...[
                      const SizedBox(height: 8),
                      ScriptKeyboard(lang: widget.from, controller: _source),
                    ],
                    const SizedBox(height: 16),
                    _wordField(_target, widget.to, widget.focusOutput),
                    const SizedBox(height: 16),
                    if (_hasSinhala) ...[
                      TextFormField(
                        controller: _singlish,
                        decoration: const InputDecoration(
                          labelText: 'Singlish (optional)',
                          helperText: 'Sinhala in English letters, for example: watura',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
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
