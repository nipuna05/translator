import 'package:speech_to_text/speech_to_text.dart';

import 'speech.dart';

/// Turns speech into text with the recognizer of the device or browser.
abstract class VoiceInput {
  /// Starts listening in [lang]. [onWords] gets the text heard so far, with
  /// true on the last call. [onEnd] is called once when listening is over, with
  /// what went wrong or null.
  Future<void> start(
    String lang, {
    required void Function(String words, bool done) onWords,
    required void Function(String? problem) onEnd,
  });

  Future<void> cancel();
}

class DeviceVoiceInput implements VoiceInput {
  final _speech = SpeechToText();
  void Function(String? problem)? _onEnd;

  static const _unavailable =
      'Voice input is not available. Check that the microphone is allowed; '
      'some browsers and devices do not support it.';

  void _end(String? problem) {
    final onEnd = _onEnd;
    _onEnd = null;
    onEnd?.call(problem);
  }

  @override
  Future<void> start(
    String lang, {
    required void Function(String words, bool done) onWords,
    required void Function(String? problem) onEnd,
  }) async {
    _onEnd = onEnd;
    try {
      final ready = await _speech.initialize(
        onError: (e) => _end(switch (e.errorMsg) {
          'error_no_match' || 'no-speech' || 'error_speech_timeout' =>
            'I did not hear a word. Try again.',
          'error_language_not_supported' ||
          'error_language_unavailable' ||
          'language-not-supported' =>
            'This device cannot recognise speech in that language.',
          'network' || 'error_network' =>
            'Voice input needs the internet on this device.',
          _ => _unavailable,
        }),
        onStatus: (status) {
          if (status == SpeechToText.doneStatus) _end(null);
        },
      );
      if (!ready) return _end(_unavailable);
      await _speech.listen(
        onResult: (r) => onWords(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(localeId: localeOf(lang)),
      );
    } catch (_) {
      _end(_unavailable);
    }
  }

  @override
  Future<void> cancel() async {
    _onEnd = null;
    try {
      await _speech.cancel();
    } catch (_) {
      // Nothing was listening.
    }
  }
}
