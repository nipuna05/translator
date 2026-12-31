import 'package:flutter/material.dart';

import '../models/language.dart';
import '../services/speech.dart';

/// Reads [text] aloud, or says that the device has no voice for [lang].
class ListenButton extends StatelessWidget {
  const ListenButton({super.key, required this.text, required this.lang});

  final String text;
  final String lang;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
        tooltip: 'Listen',
        icon: const Icon(Icons.volume_up),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          if (!await speak(text, lang)) {
            messenger.showSnackBar(SnackBar(
              content: Text('This device has no ${languageOf(lang).name} voice. '
                  'Add one in your device\'s speech settings.'),
            ));
          }
        },
      );
}
