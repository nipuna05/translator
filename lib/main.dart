import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/translate_screen.dart';
import 'services/dictionary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dictionary = await Dictionary.open(
    await rootBundle.loadString('assets/dictionary.json'),
  );
  runApp(TranslatorApp(dictionary: dictionary));
}

class TranslatorApp extends StatelessWidget {
  const TranslatorApp({super.key, required this.dictionary});

  final Dictionary dictionary;

  static ThemeData _theme(Brightness brightness) => ThemeData(
        colorSchemeSeed: const Color(0xFF00695C),
        brightness: brightness,
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Translator',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: TranslateScreen(dictionary: dictionary),
      );
}
