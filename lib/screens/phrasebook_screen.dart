import 'package:flutter/material.dart';

import '../models/language.dart';
import '../models/lookup.dart';
import '../models/phrasebook.dart';
import '../models/pronunciation.dart';
import '../services/dictionary.dart';
import '../widgets/backdrop.dart';
import '../widgets/listen_button.dart';
import '../widgets/report_dialog.dart';

/// Ready-made word lists by topic, taken from the built-in words.
class PhrasebookScreen extends StatefulWidget {
  const PhrasebookScreen({
    super.key,
    required this.dictionary,
    required this.from,
    required this.to,
  });

  final Dictionary dictionary;
  final String from;
  final String to;

  @override
  State<PhrasebookScreen> createState() => _PhrasebookScreenState();
}

class _PhrasebookScreenState extends State<PhrasebookScreen> {
  late String _from = widget.from;
  late String _to = widget.to;
  Topic _topic = phrasebook.first;

  Widget _picker(String label, String value, ValueChanged<String> onChanged) =>
      Expanded(
        child: DropdownButtonFormField<String>(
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
          onChanged: (code) => setState(() => onChanged(code!)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = [
      for (final word in _topic.words)
        ...widget.dictionary.builtinFor(word, 'en', 'en').take(1),
    ];
    return Backdrop(
      child: Scaffold(
        appBar: AppBar(title: const Text('Phrasebook')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                // A new topic starts from the top.
                key: ValueKey(_topic.name),
                padding: const EdgeInsets.all(16),
                children: [
                  Row(children: [
                    _picker('I speak', _from, (v) => _from = v),
                    const SizedBox(width: 12),
                    _picker('Show me', _to, (v) => _to = v),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final topic in phrasebook)
                      ChoiceChip(
                        label: Text(topic.name),
                        selected: topic == _topic,
                        onSelected: (_) => setState(() => _topic = topic),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    'Listen needs the ${languageOf(_to).name} voice to be '
                    'installed on your device.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  for (final entry in entries)
                    Card(
                      child: ListTile(
                        title: Text(entry.wordsFor(_to).first,
                            style: theme.textTheme.titleLarge),
                        subtitle: Text([
                          if (pronunciation(entry, _to).isNotEmpty)
                            'Say: ${pronunciation(entry, _to)}',
                          if (_from != _to) entry.wordsFor(_from).first,
                        ].join('\n')),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            tooltip: 'Report wrong',
                            icon: const Icon(Icons.flag_outlined),
                            onPressed: () => showReportDialog(
                              context,
                              Lookup(
                                from: _from,
                                to: _to,
                                source: entry.wordsFor(_from).first,
                                target: entry.wordsFor(_to).first,
                              ),
                              online: false,
                            ),
                          ),
                          ListenButton(
                              text: entry.wordsFor(_to).first, lang: _to),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
