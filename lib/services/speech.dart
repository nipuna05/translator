import 'package:flutter_tts/flutter_tts.dart';

const _locales = {
  'en': 'en-US', 'si': 'si-LK', 'ta': 'ta-IN', 'hi': 'hi-IN', 'ml': 'ml-IN',
  'te': 'te-IN', 'bn': 'bn-IN', 'ur': 'ur-PK', 'ar': 'ar-SA', 'zh-CN': 'zh-CN',
  'ja': 'ja-JP', 'ko': 'ko-KR', 'th': 'th-TH', 'id': 'id-ID', 'ms': 'ms-MY',
  'fr': 'fr-FR', 'de': 'de-DE', 'es': 'es-ES', 'it': 'it-IT', 'pt': 'pt-PT',
  'nl': 'nl-NL', 'ru': 'ru-RU', 'tr': 'tr-TR',
};

FlutterTts? _tts;

/// Reads [text] aloud with a voice installed on the device or browser.
/// Returns false when there is no voice for the language.
Future<bool> speak(String text, String lang) async {
  try {
    final tts = _tts ??= FlutterTts();
    final locale = _locales[lang] ?? lang;
    if (await tts.isLanguageAvailable(locale) != true) return false;
    await tts.stop();
    await tts.setLanguage(locale);
    await tts.speak(text);
    return true;
  } catch (_) {
    return false;
  }
}
