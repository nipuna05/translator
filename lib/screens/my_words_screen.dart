import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/backdrop.dart';
import '../models/entry.dart';
import '../models/language.dart';
import '../services/dictionary.dart';
import 'word_form.dart';

/// The user's own words: search, edit, delete and move between devices.
class MyWordsScreen extends StatefulWidget {
  const MyWordsScreen({super.key, required this.dictionary});

  final Dictionary dictionary;

  @override
  State<MyWordsScreen> createState() => _MyWordsScreenState();
}

class _MyWordsScreenState extends State<MyWordsScreen> {
  String _search = '';

  Dictionary get _dictionary => widget.dictionary;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export() async {
    await Clipboard.setData(ClipboardData(text: _dictionary.exportUserWords()));
    if (mounted) _say('Word list copied. Paste it somewhere safe.');
  }

  Future<void> _import() async {
    var text = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import words'),
        content: TextField(
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'Paste an exported word list'),
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Import')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final count = await _dictionary.importUserWords(text);
      if (mounted) _say('$count words imported');
    } on FormatException catch (e) {
      if (mounted) _say(e.message);
    }
  }

  Future<void> _delete(Entry entry) async {
    await _dictionary.deleteUserWord(entry.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Deleted'),
      action: SnackBarAction(label: 'Undo', onPressed: () => _dictionary.saveUserWord(entry)),
    ));
  }

  void _edit(Entry entry) {
    final langs = entry.words.keys.toList();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WordForm(
        dictionary: _dictionary,
        from: langs.first,
        to: langs.length > 1 ? langs[1] : (langs.first == 'en' ? 'si' : 'en'),
        entry: entry,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => Backdrop(child: Scaffold(
        appBar: AppBar(
          title: const Text('My words'),
          actions: [
            IconButton(tooltip: 'Export', icon: const Icon(Icons.upload), onPressed: _export),
            IconButton(tooltip: 'Import', icon: const Icon(Icons.download), onPressed: _import),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _dictionary,
            builder: (context, _) {
              final query = normalize(_search);
              final words = _dictionary.userWords
                  .where((e) => e.words.values
                      .any((list) => list.any((w) => normalize(w).contains(query))))
                  .toList();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    decoration: const InputDecoration(
                        labelText: 'Search my words', prefixIcon: Icon(Icons.search)),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                Expanded(
                  child: words.isEmpty
                      ? const Center(child: Text('No words here yet.'))
                      : ListView.builder(
                          itemCount: words.length,
                          itemBuilder: (context, i) {
                            final e = words[i];
                            return ListTile(
                              title: Text(e.words.values.map((w) => w.first).join('  →  ')),
                              subtitle: Text([
                                e.words.keys.map((k) => languageOf(k).name).join(' / '),
                                if (e.pos.isNotEmpty) e.pos,
                                if (e.singlish.isNotEmpty) e.singlish,
                              ].join(' · ')),
                              onTap: () => _edit(e),
                              trailing: IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(e),
                              ),
                            );
                          },
                        ),
                ),
                ListTile(
                  title: Text('${_dictionary.builtinCount} built-in words · '
                      '${_dictionary.cacheCount} saved from online'),
                  trailing: TextButton(
                    onPressed: _dictionary.cacheCount == 0 ? null : _dictionary.clearCache,
                    child: const Text('Clear online'),
                  ),
                ),
              ]);
            },
          ),
        ),
      ));
}
