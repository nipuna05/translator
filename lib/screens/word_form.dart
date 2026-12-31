import 'package:flutter/material.dart';

import '../widgets/backdrop.dart';
import '../models/entry.dart';
import '../models/language.dart';
import '../models/word_check.dart';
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

  Future<String?> _ask(String title, String message, List<(String, String)> choices) =>
      showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            for (final (value, label) in choices)
              FilledButton.tonal(
                  onPressed: () => Navigator.pop(context, value), child: Text(label)),
          ],
        ),
      );

  /// Offers the earlier word instead of making a duplicate. True means carry on
  /// saving this one.
  Future<bool> _checkExisting() async {
    final typed = splitWords(_source.text);
    Entry? existing;
    for (final word in typed) {
      existing ??= widget.dictionary
          .userEntryFor(word, widget.from, except: widget.entry.id);
    }
    if (existing == null) return true;
    final choice = await _ask(
      'Already added',
      'You already added "${existing.wordsFor(widget.from).first}".',
      [('new', 'Save as new'), ('edit', 'Edit existing')],
    );
    if (choice == 'edit' && mounted) {
      // Opens the earlier word with what was just typed added to it.
      List<String> both(String lang, String text) =>
          splitWords([...existing!.wordsFor(lang), ...splitWords(text)].join('\n'));
      final merged = Entry(
        id: existing.id,
        pos: existing.pos.isEmpty ? _pos : existing.pos,
        singlish: existing.singlish.isEmpty ? _singlish.text.trim() : existing.singlish,
        examples: existing.examples,
        readings: existing.readings,
        words: {
          ...existing.words,
          widget.from: both(widget.from, _source.text),
          widget.to: both(widget.to, _target.text),
        },
      );
      Navigator.of(context).pushReplacement(MaterialPageRoute<bool>(
        builder: (_) => WordForm(
          dictionary: widget.dictionary,
          from: widget.from,
          to: widget.to,
          entry: merged,
          focusOutput: true,
        ),
      ));
    }
    return choice == 'new';
  }

  /// Warns when the app already has a different translation.
  Future<bool> _checkBuiltin() async {
    final typed = splitWords(_target.text).map(normalize).toSet();
    for (final word in splitWords(_source.text)) {
      final known = widget.dictionary.builtinFor(word, widget.from, widget.to);
      if (known.isEmpty ||
          known.any((e) => e.wordsFor(widget.to).map(normalize).any(typed.contains))) {
        continue;
      }
      if (!mounted) return false;
      final have = known.map((e) => e.wordsFor(widget.to).first).join(', ');
      return await _ask(
            'Different from the app',
            'The app already has "$have" for "$word". Save yours anyway?',
            [('save', 'Save mine')],
          ) ==
          'save';
    }
    return true;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!await _checkExisting() || !await _checkBuiltin() || !mounted) return;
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
        validator: (v) => checkWords(v ?? '', lang),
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
                              // Singlish is English letters, and may be left empty.
                              validator: (v) => (v ?? '').trim().isEmpty
                                  ? null
                                  : checkWords(v!, 'en'),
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
