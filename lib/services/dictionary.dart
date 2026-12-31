import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/entry.dart';
import 'online.dart';

/// The directory kept inside the app: built-in words, the user's own words
/// and answers saved from earlier online lookups. The internet is used only
/// when none of these has the word.
class Dictionary extends ChangeNotifier {
  Dictionary._(this._prefs, this._builtin, this._online) {
    _user = _load(_userKey, Origin.user);
    _cache = _load(_cacheKey, Origin.online);
  }

  static const _userKey = 'user_words';
  static const _cacheKey = 'online_cache';
  static const _cacheLimit = 500;

  final SharedPreferences _prefs;
  final List<Entry> _builtin;
  final OnlineTranslator _online;
  late List<Entry> _user;
  late List<Entry> _cache;

  static Future<Dictionary> open(String builtinJson, {OnlineTranslator? online}) async {
    return Dictionary._(
      await SharedPreferences.getInstance(),
      parseBuiltin(builtinJson),
      online ?? FreeOnlineTranslator(),
    );
  }

  /// The bundled file is compact: {"p":"noun","en":"water","si":"a|b"}.
  static List<Entry> parseBuiltin(String source) => [
        for (final (i, row) in (jsonDecode(source) as List).indexed)
          Entry(
            id: 'builtin-$i',
            pos: (row as Map)['p'] as String,
            origin: Origin.builtin,
            words: {
              for (final e in row.entries)
                if (e.key != 'p') e.key as String: (e.value as String).split('|'),
            },
          ),
      ];

  List<Entry> get userWords => List.unmodifiable(_user);
  int get builtinCount => _builtin.length;
  int get cacheCount => _cache.length;

  /// Looks only inside the app. The user's own words come first.
  List<Entry> findLocal(String text, String from, String to) {
    final query = normalize(text);
    if (query.isEmpty) return const [];
    bool hit(Entry e) => e.matches(from, query) && e.wordsFor(to).isNotEmpty;
    final own = _user.where(hit).toList();
    final shipped = _builtin.where(hit).toList();
    if (own.isNotEmpty || shipped.isNotEmpty) return [...own, ...shipped];
    return _cache.where(hit).toList();
  }

  /// Local first; goes online only for a word the app does not have, then
  /// keeps the answer so the next time works offline.
  Future<List<Entry>> translate(String text, String from, String to) async {
    final local = findLocal(text, from, to);
    if (local.isNotEmpty) return local;
    final found = await _online.lookup(text.trim(), from, to);
    if (found.isNotEmpty) {
      _cache = [...found, ..._cache].take(_cacheLimit).toList();
      await _save(_cacheKey, _cache);
      notifyListeners();
    }
    return found;
  }

  /// Words the app already knows that start with what is being typed.
  List<String> suggest(String text, String from, {int limit = 6}) {
    final query = normalize(text);
    if (query.isEmpty) return const [];
    final found = <String>{};
    for (final entry in [..._user, ..._builtin, ..._cache]) {
      for (final word in entry.wordsFor(from)) {
        if (normalize(word).startsWith(query)) found.add(word);
        if (found.length >= limit) return found.toList();
      }
    }
    return found.toList();
  }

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
