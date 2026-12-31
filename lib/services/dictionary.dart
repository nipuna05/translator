import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/entry.dart';
import '../models/lookup.dart';
import '../models/pronunciation.dart';
import '../models/singlish.dart';
import '../models/word_check.dart';
import 'online.dart';

/// The directory kept inside the app: built-in words, the user's own words
/// and answers saved from earlier online lookups. The internet is used only
/// when none of these has the word.
class Dictionary extends ChangeNotifier {
  Dictionary._(this._prefs, this._builtin, this._online) {
    _user = _load(_userKey, Origin.user);
    _cache = _load(_cacheKey, Origin.online);
    _history = _loadLookups(_historyKey);
    _favourites = _loadLookups(_favouritesKey);
  }

  static const _userKey = 'user_words';
  // Raise the number to drop answers saved by an older, worse lookup.
  static const _cacheKey = 'online_cache_2';
  static const _cacheLimit = 500;
  static const _historyKey = 'history';
  static const _favouritesKey = 'favourites';
  static const _historyLimit = 50;

  final SharedPreferences _prefs;
  final List<Entry> _builtin;
  final OnlineTranslator _online;
  late List<Entry> _user;
  late List<Entry> _cache;
  late List<Lookup> _history;
  late List<Lookup> _favourites;

  static Future<Dictionary> open(String builtinJson, {OnlineTranslator? online}) async {
    return Dictionary._(
      await SharedPreferences.getInstance(),
      parseBuiltin(builtinJson),
      online ?? FreeOnlineTranslator(),
    );
  }

  /// The bundled file is compact: {"p":"noun","en":"water","si":"a|b"}.
  /// "ja_r" holds how the Japanese word is said.
  static List<Entry> parseBuiltin(String source) => [
        for (final (i, row) in (jsonDecode(source) as List).indexed)
          Entry(
            id: 'builtin-$i',
            pos: (row as Map)['p'] as String,
            origin: Origin.builtin,
            words: {
              for (final e in row.entries)
                if (e.key != 'p' && !(e.key as String).endsWith('_r'))
                  e.key as String: (e.value as String).split('|'),
            },
            readings: {
              for (final e in row.entries)
                if ((e.key as String).endsWith('_r'))
                  (e.key as String).replaceFirst('_r', ''): e.value as String,
            },
          ),
      ];

  List<Entry> get userWords => List.unmodifiable(_user);
  int get builtinCount => _builtin.length;
  int get cacheCount => _cache.length;

  Iterable<Entry> get _all => [..._user, ..._builtin, ..._cache];

  /// English letters typed for a language that has its own, such as Singlish
  /// or "arigatou".
  static bool isRomanized(String text, String from) =>
      !usesLatinLetters(from) && isLatin(text);

  /// The ways an entry's words in [lang] sound, in English letters.
  static List<String> _spellings(Entry entry, String lang) => [
        pronunciation(entry, lang),
        for (final w in entry.wordsFor(lang))
          if (lang == 'si') romanize(w) else if (lang == 'ta') romanizeTamil(w),
        if (lang == 'si') entry.singlish,
      ].where((s) => s.isNotEmpty).toList();

  /// Whether the entry has exactly this word, in its own script or as it sounds.
  bool isExact(Entry entry, String text, String from) {
    if (entry.matches(from, normalize(text))) return true;
    if (!isRomanized(text, from)) return false;
    final key = soundKey(text);
    return key.isNotEmpty && _spellings(entry, from).any((s) => soundKey(s) == key);
  }

  /// Looks only inside the app. The user's own words come first.
  List<Entry> findLocal(String text, String from, String to) {
    if (normalize(text).isEmpty) return const [];
    bool hit(Entry e) => e.wordsFor(to).isNotEmpty && isExact(e, text, from);
    final own = _user.where(hit).toList();
    final shipped = _builtin.where(hit).toList();
    if (own.isNotEmpty || shipped.isNotEmpty) return [...own, ...shipped];
    return _cache.where(hit).toList();
  }

  /// The closest words in the app, for when there is no exact one.
  List<Entry> findSimilar(String text, String from, String to, {int limit = 3}) {
    final sounds = isRomanized(text, from);
    String form(String word) => sounds ? soundKey(word) : normalize(word);
    final query = form(text);
    if (query.length < 3) return const [];
    final allowed = query.length > 5 ? 2 : 1;
    final found = <(int, Entry)>[];
    for (final entry in _all) {
      if (entry.wordsFor(to).isEmpty) continue;
      var best = allowed + 1;
      for (final word in sounds ? _spellings(entry, from) : entry.wordsFor(from)) {
        final distance = editDistance(query, form(word));
        if (distance < best) best = distance;
      }
      if (best <= allowed) found.add((best, entry));
    }
    // Stable by distance, so the user's words stay first among equals.
    return [
      for (var d = 0; d <= allowed; d++)
        for (final (distance, entry) in found)
          if (distance == d) entry,
    ].take(limit).toList();
  }

  /// Local first; goes online only for a word the app does not have, then
  /// keeps the answer so the next time works offline. When there is no exact
  /// answer, the closest words in the app are returned instead.
  Future<List<Entry>> translate(String text, String from, String to) async {
    final local = findLocal(text, from, to);
    if (local.isNotEmpty) return local;
    // Between two other languages, going through English is far more
    // accurate, and a word the app knows already has its English.
    final viaEnglish = from != 'en' && to != 'en';
    final known = viaEnglish ? findLocal(text, from, 'en') : const <Entry>[];
    // The online service does not read words spelled by their sound.
    if (known.isEmpty && isRomanized(text, from)) {
      return findSimilar(text, from, to);
    }
    final List<Entry> found;
    try {
      found = viaEnglish
          ? await _lookupViaEnglish(text.trim(), from, to, known.firstOrNull)
          : await _online.lookup(text.trim(), from, to);
    } on OnlineException {
      final similar = findSimilar(text, from, to);
      if (similar.isEmpty) rethrow;
      return similar;
    }
    if (found.isEmpty) return findSimilar(text, from, to);
    _cache = [...found, ..._cache].take(_cacheLimit).toList();
    await _save(_cacheKey, _cache);
    notifyListeners();
    return found;
  }

  Future<List<Entry>> _lookupViaEnglish(
      String text, String from, String to, Entry? known) async {
    final first = known ?? (await _online.lookup(text, from, 'en')).firstOrNull;
    if (first == null) return const [];
    final second =
        (await _online.lookup(first.wordsFor('en').first, 'en', to)).firstOrNull;
    if (second == null) return const [];
    return [
      Entry(
        pos: known?.pos ?? second.pos,
        origin: Origin.online,
        words: {
          from: known?.wordsFor(from) ?? [text],
          'en': first.wordsFor('en'),
          to: second.wordsFor(to),
        },
      ),
    ];
  }

  /// Words the app already knows that start with what is being typed.
  List<String> suggest(String text, String from, {int limit = 6}) {
    final query = normalize(text);
    if (query.isEmpty) return const [];
    final key = isRomanized(text, from) ? soundKey(text) : '';
    final found = <String>{};
    for (final entry in _all) {
      final sounds = key.length > 1 &&
          _spellings(entry, from).any((s) => soundKey(s).startsWith(key));
      for (final word in entry.wordsFor(from)) {
        if (normalize(word).startsWith(query) || sounds) found.add(word);
        if (found.length >= limit) return found.toList();
      }
    }
    return found.toList();
  }

  /// The built-in entries for [word], to warn before saving something else.
  List<Entry> builtinFor(String word, String from, String to) => _builtin
      .where((e) => e.matches(from, normalize(word)) && e.wordsFor(to).isNotEmpty)
      .toList();

  /// The user's earlier entry for [word], other than the one being edited.
  Entry? userEntryFor(String word, String from, {required String except}) => _user
      .where((e) => e.id != except && e.matches(from, normalize(word)))
      .firstOrNull;

  /// Adds a new word, or replaces the user's word with the same id.
  Future<void> saveUserWord(Entry entry) async {
    final i = _user.indexWhere((e) => e.id == entry.id);
    i < 0 ? _user.insert(0, entry) : _user[i] = entry;
    await _save(_userKey, _user);
    notifyListeners();
  }

  Future<void> deleteUserWord(String id) async {
    _user.removeWhere((e) => e.id == id);
    await _save(_userKey, _user);
    notifyListeners();
  }

  Future<void> clearCache() async {
    _cache = [];
    await _prefs.remove(_cacheKey);
    notifyListeners();
  }

  String exportUserWords() => jsonEncode([for (final e in _user) e.toJson()]);

  /// Returns how many words were added or updated. Nothing is changed if the
  /// text is not a valid export.
  Future<int> importUserWords(String source) async {
    final List<Entry> incoming;
    try {
      incoming = [
        for (final row in jsonDecode(source) as List)
          Entry.fromJson(row as Map<String, dynamic>, Origin.user),
      ];
    } catch (_) {
      throw const FormatException('This is not a word list exported from the app.');
    }
    final byId = {for (final e in _user) e.id: e};
    for (final e in incoming) {
      byId[e.id] = e;
    }
    _user = byId.values.toList();
    await _save(_userKey, _user);
    notifyListeners();
    return incoming.length;
  }

  /// Newest first.
  List<Lookup> get history => List.unmodifiable(_history);
  List<Lookup> get favourites => List.unmodifiable(_favourites);

  bool isFavourite(Lookup item) => _favourites.any((f) => f.key == item.key);

  Future<void> addHistory(Lookup item) async {
    _history = [item, ..._history.where((h) => h.key != item.key)]
        .take(_historyLimit)
        .toList();
    await _saveLookups(_historyKey, _history);
  }

  Future<void> clearHistory() async {
    _history = [];
    await _saveLookups(_historyKey, _history);
  }

  Future<void> toggleFavourite(Lookup item) async {
    _favourites = isFavourite(item)
        ? _favourites.where((f) => f.key != item.key).toList()
        : [item, ..._favourites];
    await _saveLookups(_favouritesKey, _favourites);
  }

  List<Lookup> _loadLookups(String key) {
    try {
      return [
        for (final row in jsonDecode(_prefs.getString(key) ?? '[]') as List)
          Lookup.fromJson(row as Map<String, dynamic>),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLookups(String key, List<Lookup> items) async {
    notifyListeners();
    await _prefs.setString(key, jsonEncode([for (final i in items) i.toJson()]));
  }

  List<Entry> _load(String key, Origin origin) {
    try {
      return [
        for (final row in jsonDecode(_prefs.getString(key) ?? '[]') as List)
          Entry.fromJson(row as Map<String, dynamic>, origin),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(String key, List<Entry> entries) =>
      _prefs.setString(key, jsonEncode([for (final e in entries) e.toJson()]));
}
