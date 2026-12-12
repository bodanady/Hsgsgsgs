import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class Bookmark {
  final String title;
  final String url;
  const Bookmark(this.title, this.url);
  Map<String, String> toJson() => {'t': title, 'u': url};
  factory Bookmark.fromJson(Map<String, dynamic> j) =>
      Bookmark(j['t'] as String? ?? '', j['u'] as String? ?? '');
}

class HistoryEntry {
  final String title;
  final String url;
  final int time;
  const HistoryEntry(this.title, this.url, this.time);
  Map<String, dynamic> toJson() => {'t': title, 'u': url, 'ts': time};
  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
      j['t'] as String? ?? '', j['u'] as String? ?? '', j['ts'] as int? ?? 0);
}

/// كل بيانات المتصفح المحفوظة: مفضلة، سجل، إعدادات.
class BrowserStore {
  static const _kBookmarks = 'bookmarks';
  static const _kHistory = 'history';
  static const _kEngine = 'search_engine';
  static const _kAdBlock = 'ad_block';
  static const _kDarkPages = 'dark_pages';

  SharedPreferences? _prefs;
  List<Bookmark> bookmarks = [];
  List<HistoryEntry> history = [];
  String searchEngine = 'google'; // google | duckduckgo | bing
  bool adBlock = true;
  bool darkPages = false;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    bookmarks = _decodeList(p.getString(_kBookmarks))
        .map((e) => Bookmark.fromJson(e))
        .toList();
    history = _decodeList(p.getString(_kHistory))
        .map((e) => HistoryEntry.fromJson(e))
        .toList();
    searchEngine = p.getString(_kEngine) ?? 'google';
    adBlock = p.getBool(_kAdBlock) ?? true;
    darkPages = p.getBool(_kDarkPages) ?? false;
  }

  List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveBookmarks() async => _prefs?.setString(
      _kBookmarks, jsonEncode(bookmarks.map((b) => b.toJson()).toList()));

  Future<void> _saveHistory() async => _prefs?.setString(
      _kHistory, jsonEncode(history.map((h) => h.toJson()).toList()));

  bool isBookmarked(String url) => bookmarks.any((b) => b.url == url);

  Future<void> toggleBookmark(String title, String url) async {
    if (isBookmarked(url)) {
      bookmarks.removeWhere((b) => b.url == url);
    } else {
      bookmarks.insert(0, Bookmark(title.isEmpty ? url : title, url));
    }
    await _saveBookmarks();
  }

  Future<void> removeBookmark(String url) async {
    bookmarks.removeWhere((b) => b.url == url);
    await _saveBookmarks();
  }

  Future<void> addHistory(String title, String url) async {
    if (url.isEmpty || url == 'about:blank') return;
    history.removeWhere((h) => h.url == url);
    history.insert(
        0, HistoryEntry(title.isEmpty ? url : title, url,
            DateTime.now().millisecondsSinceEpoch));
    if (history.length > 300) history = history.sublist(0, 300);
    await _saveHistory();
  }

  Future<void> clearHistory() async {
    history = [];
    await _saveHistory();
  }

  Future<void> setSearchEngine(String v) async {
    searchEngine = v;
    await _prefs?.setString(_kEngine, v);
  }

  Future<void> setAdBlock(bool v) async {
    adBlock = v;
    await _prefs?.setBool(_kAdBlock, v);
  }

  Future<void> setDarkPages(bool v) async {
    darkPages = v;
    await _prefs?.setBool(_kDarkPages, v);
  }

  String searchUrl(String query) {
    final q = Uri.encodeQueryComponent(query);
    switch (searchEngine) {
      case 'duckduckgo':
        return 'https://duckduckgo.com/?q=$q';
      case 'bing':
        return 'https://www.bing.com/search?q=$q';
      default:
        return 'https://www.google.com/search?q=$q';
    }
  }

  /// اقتراحات من المفضلة والسجل حسب اللي بيكتبه المستخدم.
  List<({String title, String url})> suggestions(String text) {
    final t = text.trim().toLowerCase();
    if (t.isEmpty) return [];
    final out = <({String title, String url})>[];
    final seen = <String>{};
    for (final b in bookmarks) {
      if ((b.title.toLowerCase().contains(t) ||
              b.url.toLowerCase().contains(t)) &&
          seen.add(b.url)) {
        out.add((title: b.title, url: b.url));
      }
    }
    for (final h in history) {
      if ((h.title.toLowerCase().contains(t) ||
              h.url.toLowerCase().contains(t)) &&
          seen.add(h.url)) {
        out.add((title: h.title, url: h.url));
      }
      if (out.length >= 8) break;
    }
    return out.take(8).toList();
  }
}

/// يحوّل اللي كتبه المستخدم لرابط أو بحث.
String resolveInput(String text, BrowserStore store) {
  final t = text.trim();
  if (t.isEmpty) return '';
  if (t.startsWith('http://') || t.startsWith('https://')) return t;
  final looksLikeDomain =
      !t.contains(' ') && t.contains('.') && !t.endsWith('.');
  if (looksLikeDomain) return 'https://$t';
  return store.searchUrl(t);
}
