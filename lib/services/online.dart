import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/entry.dart';

class OnlineException implements Exception {
  OnlineException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Looks a word up on the internet. To use a paid service later, implement
/// this and pass it to `Dictionary`.
abstract class OnlineTranslator {
  Future<List<Entry>> lookup(String text, String from, String to);
}

/// Free services, no key: MyMemory for the translation and, for English
/// words, dictionaryapi.dev for part of speech, synonyms and examples.
class FreeOnlineTranslator implements OnlineTranslator {
  FreeOnlineTranslator([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 12);

  @override
  Future<List<Entry>> lookup(String text, String from, String to) async {
    final translations = await _translate(text, from, to);
    if (translations.isEmpty) return const [];

    final english = from == 'en' ? text : (to == 'en' ? translations.first : null);
    final details = english == null ? null : await _englishDetails(english);

    final words = <String, List<String>>{from: [text], to: translations};
    final examples = <String, String>{};
    if (details != null) {
      words['en'] = splitWords([...words['en']!, ...details.synonyms].join('\n'));
      if (details.example.isNotEmpty) examples['en'] = details.example;
    }
    return [
      Entry(
        pos: details?.pos ?? '',
        words: words,
        examples: examples,
        origin: Origin.online,
      ),
    ];
  }

  Future<List<String>> _translate(String text, String from, String to) async {
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': text,
      'langpair': '$from|$to',
    });
    final Map<String, dynamic> body;
    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode == 429) {
        throw OnlineException('Daily limit of the free service is reached.');
      }
      body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on OnlineException {
      rethrow;
    } catch (_) {
      throw OnlineException('No internet connection, or the service is down.');
    }
    if (body['quotaFinished'] == true) {
      throw OnlineException('Daily limit of the free service is reached.');
    }
    if ('${body['responseStatus']}' != '200') {
      throw OnlineException('The free service could not translate this.');
    }
    return parseTranslations(body, text);
  }

  /// The main answer plus close alternatives, without blanks, repeats or
  /// answers that only echo the input back.
  static List<String> parseTranslations(Map<String, dynamic> body, String text) {
    final candidates = <String>[
      (body['responseData'] as Map?)?['translatedText'] as String? ?? '',
      for (final m in body['matches'] as List? ?? const [])
        if (m is Map &&
            (num.tryParse('${m['match']}') ?? 0) >= 0.95 &&
            normalize('${m['segment']}') == normalize(text))
          '${m['translation'] ?? ''}',
    ];
    final seen = <String>{normalize(text)};
    return [
      for (final c in candidates)
        if (normalize(c).isNotEmpty && seen.add(normalize(c))) c.trim(),
    ].take(5).toList();
  }

  /// Extra detail only, so any failure is ignored.
  Future<({String pos, List<String> synonyms, String example})?> _englishDetails(
      String word) async {
    try {
      final uri = Uri(
        scheme: 'https',
        host: 'api.dictionaryapi.dev',
        pathSegments: ['api', 'v2', 'entries', 'en', normalize(word)],
      );
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;
      final meanings = (data.first as Map)['meanings'] as List;
      // Only the main definition of each word type is trusted. The wider lists
      // mix in slang, e.g. "bubble bath" for giraffe.
      final main = [
        for (final m in meanings.cast<Map>()) (m['definitions'] as List).first as Map,
      ];
      final synonyms = [
        for (final d in main) ...List<String>.from(d['synonyms'] as List? ?? []),
      ];
      final example = main.first['example'] as String? ?? '';
      return (
        pos: {for (final m in meanings.cast<Map>()) '${m['partOfSpeech']}'}.join(', '),
        synonyms: synonyms.take(6).toList(),
        example: example,
      );
    } catch (_) {
      return null;
    }
  }
}
