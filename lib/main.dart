import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/translate_screen.dart';
import 'services/dictionary.dart';
import 'services/voice_input.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dictionary = await Dictionary.open(
    await rootBundle.loadString('assets/dictionary.json'),
  );
  runApp(TranslatorApp(dictionary: dictionary));
}

class TranslatorApp extends StatelessWidget {
  const TranslatorApp({super.key, required this.dictionary, this.voice});

  final Dictionary dictionary;
  final VoiceInput? voice;

  static ThemeData _theme(Brightness brightness) => ThemeData(
        colorSchemeSeed: const Color(0xFF00695C),
        brightness: brightness,
        // Screens are see-through so the backdrop shows.
        scaffoldBackgroundColor: Colors.transparent,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: (brightness == Brightness.dark ? Colors.black : Colors.white)
              .withValues(alpha: 0.6),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: (brightness == Brightness.dark ? Colors.black : Colors.white)
                .withValues(alpha: 0.6),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Translator',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: TranslateScreen(dictionary: dictionary, voice: voice),
      );
}
