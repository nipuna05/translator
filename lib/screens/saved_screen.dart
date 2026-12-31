import 'package:flutter/material.dart';

import '../models/language.dart';
import '../models/lookup.dart';
import '../services/dictionary.dart';
import '../widgets/backdrop.dart';
import '../widgets/listen_button.dart';

/// Starred translations and recent ones. Tapping one returns it to the caller.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key, required this.dictionary});

  final Dictionary dictionary;

  @override
  Widget build(BuildContext context) => Backdrop(
        child: DefaultTabController(
          length: 2,
          child: ListenableBuilder(
            listenable: dictionary,
            builder: (context, _) => Scaffold(
              appBar: AppBar(
                title: const Text('History and favourites'),
                actions: [
                  if (dictionary.history.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear history',
                      icon: const Icon(Icons.delete_sweep),
                      onPressed: dictionary.clearHistory,
                    ),
                ],
                bottom: const TabBar(tabs: [
                  Tab(text: 'Favourites'),
                  Tab(text: 'History'),
                ]),
              ),
              body: SafeArea(
                child: TabBarView(children: [
                  _list(context, dictionary.favourites,
                      'No favourites yet. Tap the star on a translation.'),
                  _list(context, dictionary.history,
                      'Nothing yet. Your translations will appear here.'),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _list(BuildContext context, List<Lookup> items, String empty) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(empty, textAlign: TextAlign.center),
        ),
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final item in items)
              Card(
                child: ListTile(
                  onTap: () => Navigator.of(context).pop(item),
                  title: Text('${item.source} → ${item.target}'),
                  subtitle: Text(
                      '${languageOf(item.from).name} → ${languageOf(item.to).name}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    ListenButton(text: item.target, lang: item.to),
                    IconButton(
                      tooltip: dictionary.isFavourite(item)
                          ? 'Remove from favourites'
                          : 'Add to favourites',
                      icon: Icon(dictionary.isFavourite(item)
                          ? Icons.star
                          : Icons.star_border),
                      onPressed: () => dictionary.toggleFavourite(item),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
