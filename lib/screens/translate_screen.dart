import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/backdrop.dart';
import '../widgets/listen_button.dart';
import '../widgets/report_dialog.dart';
import '../widgets/script_keyboard.dart';
import '../models/entry.dart';
import '../models/language.dart';
import '../models/lookup.dart';
import '../models/pronunciation.dart';
import '../models/singlish.dart';
import '../models/word_check.dart';
import '../services/dictionary.dart';
import '../services/online.dart';
import '../services/voice_input.dart';
import 'download_screen.dart';
import 'my_words_screen.dart';
import 'phrasebook_screen.dart';
import 'saved_screen.dart';
import 'word_form.dart';

class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key, required this.dictionary, this.voice});

  final Dictionary dictionary;

  /// Replaced in tests; the device's own recognizer otherwise.
  final VoiceInput? voice;

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  final _input = TextEditingController();

  /// The optional box for typing a word the way it sounds.
  final _latin = TextEditingController();

  /// What to translate: whichever of the two boxes was typed in.
  String get _typed =>
      _latin.text.trim().isNotEmpty ? _latin.text.trim() : _input.text.trim();
  String _from = 'si';
  String _to = 'en';
  List<Entry> _results = const [];
  String? _message;
  bool _busy = false;
  bool _keyboard = false;
  late final VoiceInput _voice = widget.voice ?? DeviceVoiceInput();
  bool _listening = false;

  /// Raised on every change so a slow online answer for old input is dropped.
  int _request = 0;

  @override
  void dispose() {
    if (_listening) _voice.cancel();
    _input.dispose();
    _latin.dispose();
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

  void _stopListening() {
    if (!_listening) return;
    _voice.cancel();
    setState(() => _listening = false);
  }

  /// Fills the main box from speech and translates what was said.
  Future<void> _listen() async {
    if (_listening) return _stopListening();
    final messenger = ScaffoldMessenger.of(context);
    _reset();
    setState(() {
      _listening = true;
      _keyboard = false;
    });
    await _voice.start(
      _from,
      onWords: (words, done) {
        if (!mounted || !_listening) return;
        _latin.clear();
        _input.text = words.characters.take(200).toString();
        _reset();
        if (done) {
          _stopListening();
          _generate();
        }
      },
      onEnd: (problem) {
        if (!mounted) return;
        setState(() => _listening = false);
        if (problem != null) {
          messenger.showSnackBar(SnackBar(content: Text(problem)));
        }
      },
    );
  }

  Future<void> _generate() async {
    final text = _typed;
    if (text.isEmpty) return;
    _reset();
    if (_from == _to) {
      setState(() => _message = 'Choose two different languages.');
      return;
    }
    final request = _request;
    // A word that is not stored takes a moment, so say what is happening.
    final searching = widget.dictionary.findLocal(text, _from, _to).isEmpty &&
        !Dictionary.isRomanized(text, _from);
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
        final name = languageOf(_from).name;
        message = Dictionary.isRomanized(text, _from)
            ? 'The app does not have this $name word in English letters yet. '
                'Type it in $name letters to search online, or add it yourself.'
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
    // A near miss is a guess, so it is not kept.
    final best = results.firstOrNull;
    if (best != null &&
        (best.origin == Origin.online ||
            widget.dictionary.isExact(best, text, _from))) {
      widget.dictionary.addHistory(_lookupOf(best));
    }
    setState(() {
      _busy = false;
      _results = results;
      _message = message;
    });
  }

  /// What history and favourites keep for a result.
  Lookup _lookupOf(Entry entry) {
    final typed = _typed;
    return Lookup(
      from: _from,
      to: _to,
      // Singlish and near matches keep the word that was found.
      source: entry.matches(_from, normalize(typed))
          ? typed
          : entry.wordsFor(_from).firstOrNull ?? typed,
      target: entry.wordsFor(_to).first,
    );
  }

  Future<void> _share(Entry entry) async {
    final item = _lookupOf(entry);
    final said = pronunciation(entry, _to);
    final text = [
      '${item.source} → ${item.target}',
      if (said.isNotEmpty) 'Say: $said',
    ].join('\n');
    final messenger = ScaffoldMessenger.of(context);
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(const SnackBar(
          content: Text('Sharing is not available here. Copied instead.')));
    }
  }

  Future<void> _openSaved() async {
    final item = await Navigator.of(context).push<Lookup>(MaterialPageRoute(
      builder: (_) => SavedScreen(dictionary: widget.dictionary),
    ));
    if (!mounted) return;
    if (item == null) {
      setState(() {});
      return;
    }
    _from = item.from;
    _to = item.to;
    _input.text = item.source;
    _latin.clear();
    await _generate();
  }

  void _swap() {
    _stopListening();
    final best = _results.isEmpty ? null : _results.first.wordsFor(_to).first;
    final from = _from;
    _from = _to;
    _to = from;
    if (best != null) _input.text = best;
    _latin.clear();
    _reset();
  }

  /// Opens the add form filled with what is on screen. [focusOutput] is set
  /// when the user wants to add a translation rather than a source word.
  Future<void> _addWord({required bool focusOutput, Entry? basedOn}) async {
    final typed = _typed;
    // English letters do not belong in the box for the language's own.
    final sounds = Dictionary.isRomanized(typed, _from);
    final singlish = sounds && _from == "si";
    final entry = basedOn ??
        Entry(
          singlish: singlish ? typed : "",
          words: {
            if (typed.isNotEmpty && !sounds) _from: [typed],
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
    if (saved == true && mounted && _typed.isNotEmpty) {
      final results = widget.dictionary.findLocal(_typed, _from, _to);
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
          _stopListening();
          onChanged(code!);
          _reset();
        },
      );

  /// "Thank you" in the chosen language, as a sample of what to type.
  String _example() {
    final thanks = widget.dictionary.findLocal('thank you', 'en', _from);
    if (thanks.isEmpty) return '';
    final said = plainLetters(pronunciation(thanks.first, _from));
    return said.isEmpty ? '' : ', for example: $said';
  }

  @override
  Widget build(BuildContext context) {
    final onScreen = _keyboard && keyboards.containsKey(_from);
    final suggestions = _results.isEmpty
        ? widget.dictionary
            .suggest(_typed, _from)
            .where((w) => w != _typed)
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
                    suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: _listening ? 'Stop listening' : 'Speak',
                        icon: Icon(_listening ? Icons.stop_circle : Icons.mic),
                        onPressed: _listen,
                      ),
                      if (keyboards.containsKey(_from))
                        KeyboardIcon(
                          name: languageOf(_from).name,
                          open: onScreen,
                          onPressed: () => setState(() => _keyboard = !_keyboard),
                        ),
                      if (_typed.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _input.clear();
                            _latin.clear();
                            _reset();
                          },
                        ),
                    ]),
                  ),
                  onChanged: (_) {
                    _stopListening();
                    _latin.clear();
                    _reset();
                  },
                  onSubmitted: (_) => _generate(),
                ),
                if (_listening)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Listening… speak in ${languageOf(_from).name}. Your '
                      'device or browser may send the audio to its maker to '
                      'recognise it.',
                    ),
                  ),
                if (keyboards.containsKey(_from))
                  KeyboardHint(
                    name: languageOf(_from).name,
                    open: onScreen,
                    onPressed: () => setState(() => _keyboard = !_keyboard),
                  ),
                if (onScreen) ...[
                  ScriptKeyboard(
                    lang: _from,
                    controller: _input,
                    onChanged: () {
                      _latin.clear();
                      _reset();
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                if (!usesLatinLetters(_from)) ...[
                  TextField(
                    controller: _latin,
                    maxLength: 200,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Or type it in English letters (optional)',
                      helperText: 'Write ${languageOf(_from).name} the way it '
                          'sounds${_example()}',
                      helperMaxLines: 2,
                      counterText: '',
                    ),
                    onChanged: (_) {
                      _input.clear();
                      _reset();
                    },
                    onSubmitted: (_) => _generate(),
                  ),
                  const SizedBox(height: 8),
                ],
                if (suggestions.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final word in suggestions)
                      ActionChip(
                        label: Text(word),
                        onPressed: () {
                          _input.text = word;
                          _latin.clear();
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
                    OutlinedButton.icon(
                      icon: const Icon(Icons.history),
                      label: const Text('History and favourites'),
                      onPressed: _openSaved,
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.auto_stories),
                      label: const Text('Phrasebook'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PhrasebookScreen(
                            dictionary: widget.dictionary,
                            from: _from,
                            to: _to,
                          ),
                        ),
                      ),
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
                    matched: entry.matches(_from, normalize(_typed))
                        ? null
                        : entry.wordsFor(_from).firstOrNull,
                    from: _from,
                    to: _to,
                    favourite: widget.dictionary.isFavourite(_lookupOf(entry)),
                    onFavourite: () async {
                      final saving =
                          widget.dictionary.toggleFavourite(_lookupOf(entry));
                      setState(() {});
                      await saving;
                    },
                    onShare: () => _share(entry),
                    // The user's own words are theirs to edit, not to report.
                    onReport: entry.origin == Origin.user
                        ? null
                        : () => showReportDialog(context, _lookupOf(entry),
                            online: entry.origin == Origin.online),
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
    required this.favourite,
    required this.onFavourite,
    required this.onReport,
    required this.onShare,
  });

  final Entry entry;
  final String? matched;
  final String from;
  final String to;
  final VoidCallback onEdit;
  final bool favourite;
  final VoidCallback onFavourite;
  final VoidCallback? onReport;
  final VoidCallback onShare;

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
              IconButton(
                tooltip: favourite ? 'Remove from favourites' : 'Add to favourites',
                icon: Icon(favourite ? Icons.star : Icons.star_border),
                onPressed: onFavourite,
              ),
              ListenButton(text: target.first, lang: to),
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
            Wrap(alignment: WrapAlignment.end, children: [
              if (onReport != null)
                TextButton.icon(
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Report wrong'),
                  onPressed: onReport,
                ),
              TextButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                onPressed: onShare,
              ),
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
