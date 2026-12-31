import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/backdrop.dart';
import '../widgets/script_keyboard.dart';
import '../models/entry.dart';
import '../models/language.dart';
import '../models/pronunciation.dart';
import '../models/singlish.dart';
import '../services/dictionary.dart';
import '../services/online.dart';
import '../services/speech.dart';
import 'download_screen.dart';
import 'my_words_screen.dart';
import 'word_form.dart';

class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key, required this.dictionary});

  final Dictionary dictionary;

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  final _input = TextEditingController();
  String _from = 'si';
  String _to = 'en';
  List<Entry> _results = const [];
  String? _message;
  bool _busy = false;
  bool _keyboard = false;

  /// Raised on every change so a slow online answer for old input is dropped.
  int _request = 0;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _reset() {
    _request++;
    setState(() {
      _results = const [];
      _message = null;
      _busy = false;
    });
  }

  Future<void> _generate() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _reset();
    if (_from == _to) {
      setState(() => _message = 'Choose two different languages.');
      return;
    }
    final request = _request;
    // A word that is not stored takes a moment, so say what is happening.
    final searching = widget.dictionary.findLocal(text, _from, _to).isEmpty &&
        !(_from == 'si' && isLatin(text));
    setState(() {
      _busy = true;
      if (searching) {
        _message = 'This word is not saved in the app yet. '
            'I am finding it online, please wait…';
      }
    });
    var results = <Entry>[];
    String? message;
    try {
      results = await widget.dictionary.translate(text, _from, _to);
      if (results.isEmpty) {
        message = _from == 'si' && isLatin(text)
            ? 'This Singlish word is not in the app yet. Type it in Sinhala '
                'letters to search online, or add it yourself.'
            : 'No translation found. You can add it yourself.';
      } else if (!widget.dictionary.isExact(results.first, text, _from)) {
        if (results.first.origin != Origin.online) {
          message = 'No exact word found. These are the closest ones.';
        }
      }
    } on OnlineException catch (e) {
      message = '${e.message} This word is not saved in the app yet.';
    }
    if (!mounted || request != _request) return;
    setState(() {
      _busy = false;
      _results = results;
      _message = message;
    });
  }

  void _swap() {
    final best = _results.isEmpty ? null : _results.first.wordsFor(_to).first;
    final from = _from;
    _from = _to;
    _to = from;
    if (best != null) _input.text = best;
    _reset();
  }

  /// Opens the add form filled with what is on screen. [focusOutput] is set
  /// when the user wants to add a translation rather than a source word.
  Future<void> _addWord({required bool focusOutput, Entry? basedOn}) async {
    final typed = _input.text.trim();
    // Singlish belongs in its own box, not in the Sinhala one.
    final singlish = _from == "si" && isLatin(typed);
    final entry = basedOn ??
        Entry(
          singlish: singlish ? typed : "",
          words: {
            if (typed.isNotEmpty && !singlish) _from: [typed],
          },
        );
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => WordForm(
        dictionary: widget.dictionary,
        from: _from,
        to: _to,
        entry: entry,
        focusOutput: focusOutput,
      ),
    ));
    if (saved == true && mounted && _input.text.trim().isNotEmpty) {
      final results = widget.dictionary.findLocal(_input.text, _from, _to);
      setState(() {
        _results = results;
        _message = null;
      });
    }
  }

  Widget _languagePicker(String label, String value, ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final l in languages)
            DropdownMenuItem(
              value: l.code,
              child: Text(l.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (code) {
          onChanged(code!);
          _reset();
        },
      );

  @override
  Widget build(BuildContext context) {
    final onScreen = _keyboard && keyboards.containsKey(_from);
    final suggestions = _results.isEmpty
        ? widget.dictionary
            .suggest(_input.text, _from)
            .where((w) => w != _input.text)
            .toList()
        : const <String>[];
    return Backdrop(child: Scaffold(
      appBar: AppBar(
        title: const Text('Translator'),
        actions: [
          // Installed apps have nothing to download.
          if (kIsWeb)
            TextButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Download app'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DownloadScreen()),
              ),
            ),
          IconButton(
            tooltip: 'My words',
            icon: const Icon(Icons.menu_book),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MyWordsScreen(dictionary: widget.dictionary),
              ));
              _reset();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(children: [
                  Expanded(child: _languagePicker('From', _from, (v) => _from = v)),
                  IconButton(
                    tooltip: 'Swap languages',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed: _swap,
                  ),
                  Expanded(child: _languagePicker('To', _to, (v) => _to = v)),
                ]),
                const SizedBox(height: 16),
                TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: 200,
                  textInputAction: TextInputAction.search,
                  // Keeps the phone's own keyboard away while ours is open.
                  keyboardType: onScreen ? TextInputType.none : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: 'Word or short phrase in ${languageOf(_from).name}',
                    helperText: _from == 'si' ? 'Sinhala letters or Singlish, e.g. watura' : null,
                    suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (keyboards.containsKey(_from))
                        KeyboardIcon(
                          name: languageOf(_from).name,
                          open: onScreen,
                          onPressed: () => setState(() => _keyboard = !_keyboard),
                        ),
                      if (_input.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _input.clear();
                            _reset();
                          },
                        ),
                    ]),
                  ),
                  onChanged: (_) => _reset(),
                  onSubmitted: (_) => _generate(),
                ),
                if (keyboards.containsKey(_from))
                  KeyboardHint(
                    name: languageOf(_from).name,
                    open: onScreen,
                    onPressed: () => setState(() => _keyboard = !_keyboard),
                  ),
                if (onScreen) ...[
                  ScriptKeyboard(lang: _from, controller: _input, onChanged: _reset),
                  const SizedBox(height: 8),
                ],
                if (suggestions.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final word in suggestions)
                      ActionChip(
                        label: Text(word),
                        onPressed: () {
                          _input.text = word;
                          _generate();
                        },
                      ),
                  ]),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    FilledButton.icon(
                      icon: const Icon(Icons.translate),
                      label: const Text('Generate'),
                      onPressed: _busy ? null : _generate,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text('Add ${languageOf(_from).name} word'),
                      onPressed: () => _addWord(focusOutput: false),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text('Add ${languageOf(_to).name} translation'),
                      onPressed: () => _addWord(focusOutput: true),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_busy) const LinearProgressIndicator(),
                if (_message != null)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(_message!),
                    ),
                  ),
                for (final entry in _results)
                  _ResultCard(
                    entry: entry,
                    // Singlish and near matches show which word was found.
                    matched: entry.matches(_from, normalize(_input.text))
                        ? null
                        : entry.wordsFor(_from).firstOrNull,
                    from: _from,
                    to: _to,
                    // A built-in word is copied, so it gets a new id when saved.
                    onEdit: () => _addWord(
                      focusOutput: true,
                      basedOn: entry.origin == Origin.user
                          ? entry
                          : Entry(
                              pos: entry.pos,
                              singlish: entry.singlish,
                              words: entry.words,
                              examples: entry.examples,
                              readings: entry.readings,
                            ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ));
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.entry,
    required this.matched,
    required this.from,
    required this.to,
    required this.onEdit,
  });

  final Entry entry;
  final String? matched;
  final String from;
  final String to;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final said = pronunciation(entry, to);
    final target = entry.wordsFor(to);
    final source = entry.wordsFor(from);
    final example = entry.examples[to] ?? entry.examples[from] ?? entry.examples['en'];
    final badge = switch (entry.origin) {
      Origin.user => 'My word',
      Origin.builtin => 'In app',
      Origin.online => 'Found online · please check',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 8, children: [
              if (entry.pos.isNotEmpty) Chip(label: Text(entry.pos)),
              Chip(label: Text(badge)),
            ]),
            const SizedBox(height: 8),
            if (matched != null) Text(matched!, style: theme.textTheme.titleMedium),
            Row(children: [
              Expanded(
                child: SelectableText(target.first, style: theme.textTheme.headlineMedium),
              ),
              IconButton.filledTonal(
                tooltip: 'Listen',
                icon: const Icon(Icons.volume_up),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (!await speak(target.first, to)) {
                    messenger.showSnackBar(SnackBar(
                      content: Text('This device has no ${languageOf(to).name} voice. '
                          'Add one in your device\'s speech settings.'),
                    ));
                  }
                },
              ),
            ]),
            if (said.isNotEmpty)
              Text('Say: $said',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontStyle: FontStyle.italic)),
            if (target.length > 1) ...[
              const SizedBox(height: 8),
              Text('Synonyms: ${target.skip(1).join(', ')}'),
            ],
            const SizedBox(height: 4),
            Text(
              'Listen needs the ${languageOf(to).name} voice to be installed '
              'on your device.',
              style: theme.textTheme.bodySmall,
            ),
            if (source.length > 1) ...[
              const SizedBox(height: 4),
              Text('${languageOf(from).name}: ${source.join(', ')}',
                  style: theme.textTheme.bodySmall),
            ],
            if (example != null) ...[
              const SizedBox(height: 8),
              Text('“$example”', style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: target.first));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Copied')));
                  }
                },
              ),
              TextButton.icon(
                icon: const Icon(Icons.edit),
                label: Text(entry.origin == Origin.user ? 'Edit' : 'Correct or save'),
                onPressed: onEdit,
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
