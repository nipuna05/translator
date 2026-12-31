import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:translator/main.dart';
import 'package:translator/models/entry.dart';
import 'package:translator/models/language.dart';
import 'package:translator/models/lookup.dart';
import 'package:translator/models/phrasebook.dart';
import 'package:translator/models/pronunciation.dart';
import 'package:translator/models/report.dart';
import 'package:translator/models/word_check.dart';
import 'package:translator/screens/download_screen.dart';
import 'package:translator/screens/word_form.dart';
import 'package:translator/services/dictionary.dart';
import 'package:translator/services/online.dart';
import 'package:translator/services/voice_input.dart';

class FakeOnline implements OnlineTranslator {
  int calls = 0;
  bool offline = false;

  /// Set to hold an answer back, like a slow connection.
  Completer<void>? gate;

  @override
  Future<List<Entry>> lookup(String text, String from, String to) async {
    calls++;
    await gate?.future;
    if (offline) throw OnlineException('No internet connection.');
    return [
      Entry(origin: Origin.online, words: {from: [text], to: ['result']}),
    ];
  }
}

class FakeVoice implements VoiceInput {
  String? lang;
  late void Function(String, bool) say;
  late void Function(String?) end;
  bool cancelled = false;

  @override
  Future<void> start(String lang,
      {required void Function(String words, bool done) onWords,
      required void Function(String? problem) onEnd}) async {
    this.lang = lang;
    say = onWords;
    end = onEnd;
  }

  @override
  Future<void> cancel() async => cancelled = true;
}

void main() {
  final builtin = File('assets/dictionary.json').readAsStringSync();
  late FakeOnline online;
  late Dictionary dictionary;

  Future<Dictionary> open() => Dictionary.open(builtin, online: online);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    online = FakeOnline();
    dictionary = await open();
  });

  test('built-in words translate both ways without the internet', () async {
    final english = await dictionary.translate('වතුර', 'si', 'en');
    expect(english.first.wordsFor('en'), ['water']);
    expect(english.first.pos, 'noun');
    final sinhala = await dictionary.translate(' Water. ', 'en', 'si');
    expect(sinhala.first.wordsFor('si'), ['වතුර', 'ජලය']);
    expect((await dictionary.translate('ජලය', 'si', 'ta')).first.wordsFor('ta').first, 'தண்ணீர்');
    expect(online.calls, 0);
  });

  test('Singlish spellings translate without the internet', () async {
    for (final typed in ['Watura ', 'wathura', 'vathuraa']) {
      final found = await dictionary.translate(typed, 'si', 'en');
      expect(found.first.wordsFor('en'), ['water'], reason: typed);
    }
    expect(online.calls, 0);
  });

  test('a near miss gives the closest word', () async {
    final singlish = await dictionary.translate('watur', 'si', 'en');
    expect(singlish.first.wordsFor('en'), ['water']);
    expect(dictionary.isExact(singlish.first, 'watur', 'si'), isFalse);
    online.offline = true;
    final typo = await dictionary.translate('watr', 'en', 'si');
    expect(typo.first.wordsFor('si').first, 'වතුර');
  });

  test('slang synonyms and examples are left out of online results', () async {
    final client = MockClient((request) async {
      final body = request.url.host == 'api.dictionaryapi.dev'
          ? [
              {
                'meanings': [
                  {
                    'partOfSpeech': 'noun',
                    'synonyms': ['bubble bath', 'camelopard'],
                    'definitions': [
                      {'definition': 'An animal.', 'synonyms': []},
                      {'definition': 'A laugh.', 'example': 'Are you having a giraffe?'},
                    ],
                  },
                ],
              },
            ]
          : {
              'responseStatus': 200,
              'responseData': {'translatedText': 'Giraffe'},
            };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final found = await FreeOnlineTranslator(client).lookup('ජිරාෆ්', 'si', 'en');
    expect(found.single.wordsFor('en'), ['Giraffe']);
    expect(found.single.examples, isEmpty);
    expect(found.single.pos, 'noun');
  });

  test('every phrasebook word is built in', () {
    for (final topic in phrasebook) {
      for (final word in topic.words) {
        expect(dictionary.builtinFor(word, 'en', 'en'), isNotEmpty,
            reason: '${topic.name}: $word');
      }
    }
  });

  test('built-in sentences pass the word rules in every language', () {
    final sentences = Dictionary.parseBuiltin(builtin).where((e) => e.pos == 'phrase');
    for (final entry in sentences) {
      for (final language in languages) {
        final text = entry.wordsFor(language.code).join(', ');
        expect(checkWords(text, language.code), isNull, reason: '${language.code}: $text');
      }
    }
  });

  testWidgets('the phrasebook lists a topic in the chosen languages', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.tap(find.text('Phrasebook'));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('I am hungry'), findsOneWidget);
    expect(find.text('water'), findsOneWidget);
    expect(find.text('වතුර'), findsOneWidget);
    expect(find.text('hello'), findsNothing);
    await tester.tap(find.byTooltip('Report wrong').first);
    await tester.pumpAndSettle();
    expect(find.text('මට බඩගිනියි → I am hungry'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(online.calls, 0);
  });

  test('history keeps the newest once, and favourites survive a restart', () async {
    const water = Lookup(from: 'si', to: 'en', source: 'වතුර', target: 'water');
    const rice = Lookup(from: 'si', to: 'en', source: 'බත්', target: 'rice');
    await dictionary.addHistory(water);
    await dictionary.addHistory(rice);
    await dictionary.addHistory(water);
    await dictionary.toggleFavourite(rice);
    final again = await open();
    expect(again.history.map((i) => i.target), ['water', 'rice']);
    expect(again.favourites.single.target, 'rice');
    await again.toggleFavourite(rice);
    await again.clearHistory();
    expect((await open()).favourites, isEmpty);
    expect((await open()).history, isEmpty);
  });

  testWidgets('a translation can be starred and reopened', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'වතුර');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add to favourites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History and favourites'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('වතුර → water'));
    await tester.pumpAndSettle();
    expect(find.text('water'), findsOneWidget);
    expect(dictionary.history, hasLength(1));
  });

  test('a report link carries the word and the correction', () {
    const item = Lookup(from: 'si', to: 'en', source: 'වතුර', target: 'water');
    final uri = reportUri(item, online: false, correction: 'aqua & ice');
    expect(uri.host, 'github.com');
    expect(uri.path, '/nipuna05/translator/issues/new');
    expect(uri.queryParameters['title'], 'Wrong translation: වතුර → water');
    expect(uri.queryParameters['body'], contains('Should be: aqua & ice'));
  });

  testWidgets('a wrong translation can be reported by copying', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'වතුර');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report wrong'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'What should it be? (optional)'), 'liquid');
    await tester.tap(find.text('Copy report'));
    await tester.pumpAndSettle();
    expect(copied, contains('Should be: liquid'));
    expect(find.text('Report wrong translation'), findsNothing);
  });

  testWidgets('a spoken word is filled in and translated', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary, voice: voice));
    await tester.tap(find.byTooltip('Speak'));
    await tester.pump();
    expect(voice.lang, 'si');
    expect(find.textContaining('Listening'), findsOneWidget);
    voice.say('වතුර', true);
    await tester.pumpAndSettle();
    expect(find.text('water'), findsOneWidget);
    expect(find.textContaining('Listening'), findsNothing);
  });

  testWidgets('a voice problem is explained', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary, voice: voice));
    await tester.tap(find.byTooltip('Speak'));
    await tester.pump();
    voice.end('I did not hear a word. Try again.');
    await tester.pumpAndSettle();
    expect(find.text('I did not hear a word. Try again.'), findsOneWidget);
    expect(find.byTooltip('Speak'), findsOneWidget);
  });

  testWidgets('a result can be shared', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? shared;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      shared = (call.arguments as Map)['text'] as String?;
      return 'ok';
    });
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'වතුර');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(shared, 'වතුර → water');
  });

  testWidgets('typing Singlish shows the English word', (tester) async {
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'Watura');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    expect(find.text('water'), findsOneWidget);
  });

  test('a Sinhala word shows its Japanese translation and how to say it', () async {
    final found = await dictionary.translate('වතුර', 'si', 'ja');
    expect(found.first.wordsFor('ja').first, isNotEmpty);
    expect(pronunciation(found.first, 'ja'), 'mizu');
    expect(online.calls, 0);
    // Every built-in word has every language.
    for (final entry in Dictionary.parseBuiltin(builtin)) {
      expect(entry.words.length, languages.length, reason: entry.wordsFor('en').first);
    }
  });

  test('a user word without Japanese is bridged through its English', () async {
    await dictionary.saveUserWord(Entry(words: {'si': ['දිය'], 'en': ['liquid']}));
    final found = await dictionary.translate('දිය', 'si', 'ja');
    expect(found.single.wordsFor('ja'), ['result']);
    expect(found.single.wordsFor('si'), ['දිය']);
    expect(online.calls, 1);
  });

  test('invisible joiners do not stop a Sinhala match', () {
    expect(dictionary.findLocal('ප්රශ්නය', 'si', 'en'), isNotEmpty);
  });

  test('a missing word is fetched once, then works offline after restart', () async {
    await dictionary.translate('zebra', 'en', 'si');
    online.offline = true;
    final again = await (await open()).translate('zebra', 'en', 'si');
    expect(again.first.wordsFor('si'), ['result']);
    expect(online.calls, 1);
  });

  test('a missing word while offline reports the problem', () {
    online.offline = true;
    expect(dictionary.translate('zebra', 'en', 'si'), throwsA(isA<OnlineException>()));
  });

  test('user words come first, can be edited, deleted and restored', () async {
    final entry = Entry(words: {'en': ['water'], 'si': ['දිය']});
    await dictionary.saveUserWord(entry);
    expect(dictionary.findLocal('water', 'en', 'si').first.wordsFor('si'), ['දිය']);
    expect((await open()).userWords, hasLength(1));

    final backup = dictionary.exportUserWords();
    await dictionary.deleteUserWord(entry.id);
    expect(dictionary.userWords, isEmpty);
    expect(await dictionary.importUserWords(backup), 1);
    expect(await dictionary.importUserWords(backup), 1);
    expect(dictionary.userWords, hasLength(1));
  });

  test('a bad import changes nothing', () async {
    await expectLater(dictionary.importUserWords('not json'), throwsFormatException);
    expect(dictionary.userWords, isEmpty);
  });

  test('online answers drop echoes and weak matches', () {
    final body = {
      'responseData': {'translatedText': 'ජලය'},
      'matches': [
        {'segment': 'water', 'translation': 'වතුර', 'match': 0.98},
        {'segment': 'water', 'translation': 'water', 'match': 1},
        {'segment': 'water tank', 'translation': 'ටැංකිය', 'match': 0.99},
        {'segment': 'water', 'translation': '', 'match': 1},
      ],
    };
    expect(FreeOnlineTranslator.parseTranslations(body, 'water'), ['ජලය', 'වතුර']);
  });

  testWidgets('typing a Sinhala word and pressing Generate shows English', (tester) async {
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'වතුර');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    expect(find.text('water'), findsOneWidget);
    expect(find.text('noun'), findsOneWidget);
    expect(find.textContaining('English voice to be installed'), findsOneWidget);
  });

  testWidgets('a translation can be added from the output button', (tester) async {
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'අලුත් වචනයක්');
    await tester.pump();
    await tester.tap(find.text('Add English translation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'English'), 'a new word');
    await tester.tap(find.text('Save on this device'));
    await tester.pumpAndSettle();
    expect(find.text('a new word'), findsOneWidget);
    expect(find.text('My word'), findsOneWidget);
  });

  testWidgets('Singlish saved with a word finds it again', (tester) async {
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'දිය');
    await tester.pump();
    await tester.tap(find.text('Add English translation'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'English'), 'liquid');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Singlish (optional)'), 'diya');
    await tester.ensureVisible(find.text('Save on this device'));
    await tester.tap(find.text('Save on this device'));
    await tester.pumpAndSettle();
    expect((await open()).userWords.single.singlish, 'diya');
    expect(dictionary.findLocal('diya', 'si', 'en').first.wordsFor('en'), ['liquid']);
  });

  testWidgets('a word can be typed with the Sinhala keyboard', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.tap(find.text('Add Sinhala word'));
    await tester.pumpAndSettle();
    for (final key in ['ග', 'ස']) {
      await tester.tap(find.widgetWithText(OutlinedButton, key));
    }
    await tester.tap(find.widgetWithText(OutlinedButton, '◌්'));
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    expect(find.text('ගස'), findsOneWidget);
  });

  testWidgets('the main box has a Sinhala keyboard', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.tap(find.text('Click here to type with the Sinhala virtual keyboard'));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, 'ග'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'ස'));
    await tester.pump();
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    expect(find.text('tree'), findsOneWidget);
  });

  testWidgets('the Singlish box shows only when From is Sinhala', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (from, to, expected) in [
      ('si', 'en', findsOneWidget),
      ('en', 'si', findsNothing),
    ]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(from),
        home: WordForm(
          dictionary: dictionary,
          from: from,
          to: to,
          entry: Entry(words: {}),
        ),
      ));
      expect(find.text('Singlish (optional)', skipOffstage: false), expected, reason: from);
      if (from == 'si') {
        // It sits above the keyboard, so it can be seen without scrolling.
        expect(tester.getTopLeft(find.text('Singlish (optional)')).dy,
            lessThan(tester.getTopLeft(find.widgetWithText(OutlinedButton, 'ක')).dy));
      }
    }
  });

  testWidgets('a word that is not stored shows a waiting message', (tester) async {
    online.gate = Completer<void>();
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.enterText(find.byType(TextField).first, 'ජිරාෆ්');
    await tester.tap(find.text('Generate'));
    await tester.pump();
    expect(find.textContaining('please wait'), findsOneWidget);
    online.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('please wait'), findsNothing);
    expect(find.text('Found online · please check'), findsOneWidget);
  });

  test('wrong letters and over-long words are rejected', () {
    expect(checkWords('water', 'si'), 'Use Sinhala letters only');
    expect(checkWords('වතුර', 'en'), 'Use English letters only');
    expect(checkWords('123 !!', 'en'), isNotNull);
    expect(checkWords('a' * 61, 'en'), contains('under 60'));
    expect(checkWords('ශ්‍රී ලංකා, ක්‍රම', 'si'), isNull);
    expect(checkWords('コーヒー', 'ja'), isNull);
    expect(checkWords("don't, ice-cream 2", 'en'), isNull);
    // Nothing the app ships with may be rejected.
    for (final entry in Dictionary.parseBuiltin(builtin)) {
      for (final words in entry.words.entries) {
        for (final word in words.value) {
          expect(checkWords(word, words.key), isNull, reason: '${words.key}: $word');
        }
      }
    }
  });

  Future<void> addWord(WidgetTester tester, String sinhala, String english) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    await tester.tap(find.text('Add English translation'));
    await tester.pumpAndSettle();
    final boxes = find.byType(TextFormField);
    await tester.enterText(boxes.first, sinhala);
    await tester.enterText(find.widgetWithText(TextFormField, 'English'), english);
    await tester.tap(find.text('Save on this device'));
    await tester.pumpAndSettle();
  }

  testWidgets('a meaning unlike the built-in one needs confirming', (tester) async {
    await addWord(tester, 'වතුර', 'fire');
    expect(find.textContaining('already has "water"'), findsOneWidget);
    expect(dictionary.userWords, isEmpty);
    await tester.tap(find.text('Save mine'));
    await tester.pumpAndSettle();
    expect(dictionary.userWords.single.wordsFor('en'), ['fire']);
  });

  testWidgets('a repeated word can be merged into the earlier one', (tester) async {
    await dictionary.saveUserWord(Entry(words: {'si': ['දිය'], 'en': ['liquid']}));
    await addWord(tester, 'දිය', 'fluid');
    expect(find.text('Already added'), findsOneWidget);
    await tester.tap(find.text('Edit existing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on this device'));
    await tester.pumpAndSettle();
    expect(dictionary.userWords.single.wordsFor('en'), ['liquid', 'fluid']);
  });

  test('words typed by their sound are found', () async {
    for (final (typed, from) in [
      ('Arigatho', 'ja'),
      ('arigatou', 'ja'),
      ('xiexie', 'zh-CN'),
    ]) {
      final found = await dictionary.translate(typed, from, 'en');
      expect(found.first.wordsFor('en').first, 'thank you', reason: typed);
    }
    expect(online.calls, 0);
  });

  testWidgets('the English-letters box translates Japanese', (tester) async {
    await tester.pumpWidget(TranslatorApp(dictionary: dictionary));
    expect(find.text('Or type it in English letters (optional)'), findsOneWidget);
    await tester.tap(find.byTooltip('Swap languages'));
    await tester.pump();
    // English has no need for the box.
    expect(find.text('Or type it in English letters (optional)'), findsNothing);

    await tester.pumpWidget(TranslatorApp(key: UniqueKey(), dictionary: dictionary));
    await tester.tap(find.text('Sinhala · සිංහල'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Japanese · 日本語').last, 100,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Japanese · 日本語').last);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Or type it in English letters (optional)'),
        'arigatou');
    await tester.tap(find.text('Generate'));
    await tester.pumpAndSettle();
    expect(find.text('thank you'), findsOneWidget);
  });

  testWidgets('choosing a platform changes the download', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DownloadScreen()));
    expect(find.text('Download for Android'), findsOneWidget);
    await tester.tap(find.text('Windows'));
    await tester.pump();
    expect(find.text('Download for Windows'), findsOneWidget);
    await tester.tap(find.text('iPhone / iPad'));
    await tester.pump();
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('Add to Home Screen'), findsOneWidget);
  });
}
