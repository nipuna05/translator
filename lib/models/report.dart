import 'language.dart';
import 'lookup.dart';

const _issues = '/nipuna05/translator/issues/new';

/// The text of a report about a wrong translation.
String reportText(Lookup item,
    {required bool online, String correction = '', String comment = ''}) {
  String name(String code) => languageOf(code).name;
  return [
    'From: ${name(item.from)}',
    'To: ${name(item.to)}',
    'Word: ${item.source}',
    'Shown: ${item.target}',
    'Came from: ${online ? 'online service' : 'built-in dictionary'}',
    'Should be: ${correction.trim()}',
    'Comment: ${comment.trim()}',
  ].join('\n');
}

/// A new GitHub issue with the report already filled in.
Uri reportUri(Lookup item,
        {required bool online, String correction = '', String comment = ''}) =>
    Uri.https('github.com', _issues, {
      'title': 'Wrong translation: ${item.source} → ${item.target}',
      'body': reportText(item,
          online: online, correction: correction, comment: comment),
    });
