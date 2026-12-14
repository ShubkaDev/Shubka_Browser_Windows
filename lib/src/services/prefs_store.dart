import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/browser_settings.dart';
import '../models/download_item.dart';
import '../models/library_items.dart';
import '../models/tile_shortcut.dart';

/// Локальное хранилище Shubka Browser: настройки, закладки, история, загрузки.
class PrefsStore {
  PrefsStore._(this._prefs);

  final SharedPreferences _prefs;

  static const String _settingsKey = 'shubka.settings.v1';
  static const String _bookmarksKey = 'shubka.bookmarks.v1';
  static const String _historyKey = 'shubka.history.v1';
  static const String _downloadsKey = 'shubka.downloads.v1';
  static const String _sessionKey = 'shubka.session.v1';
  static const String _onboardedKey = 'shubka.onboarded.v1';
  static const String _notesKey = 'shubka.notes.v1';
  static const String _readingKey = 'shubka.reading.v1';
  static const String _collectionsKey = 'shubka.collections.v1';
  static const String _shortcutsKey = 'shubka.shortcuts.v1';
  static const String _pinnedExtensionsKey = 'shubka.pinnedExtensions.v1';

  static Future<PrefsStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsStore._(prefs);
  }

  Map<String, dynamic> _readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  BrowserSettings loadSettings() {
    final map = _readMap(_settingsKey);
    if (map.isEmpty) return const BrowserSettings();
    return BrowserSettings.fromJson(map);
  }

  Future<void> saveSettings(BrowserSettings settings) =>
      _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));

  List<Bookmark> loadBookmarks() =>
      _readList(_bookmarksKey).map(Bookmark.fromJson).toList();

  Future<void> saveBookmarks(List<Bookmark> bookmarks) => _prefs.setString(
        _bookmarksKey,
        jsonEncode(bookmarks.map((item) => item.toJson()).toList()),
      );

  List<HistoryEntry> loadHistory() =>
      _readList(_historyKey).map(HistoryEntry.fromJson).toList();

  Future<void> saveHistory(List<HistoryEntry> history) => _prefs.setString(
        _historyKey,
        jsonEncode(history.map((item) => item.toJson()).toList()),
      );

  List<DownloadItem> loadDownloads() =>
      _readList(_downloadsKey).map(DownloadItem.fromJson).toList();

  List<Note> loadNotes() => _readList(_notesKey).map(Note.fromJson).toList();

  Future<void> saveNotes(List<Note> notes) => _prefs.setString(
        _notesKey,
        jsonEncode(notes.map((item) => item.toJson()).toList()),
      );

  List<ReadingItem> loadReading() =>
      _readList(_readingKey).map(ReadingItem.fromJson).toList();

  Future<void> saveReading(List<ReadingItem> items) => _prefs.setString(
        _readingKey,
        jsonEncode(items.map((item) => item.toJson()).toList()),
      );

  List<LinkCollection> loadCollections() =>
      _readList(_collectionsKey).map(LinkCollection.fromJson).toList();

  Future<void> saveCollections(List<LinkCollection> collections) =>
      _prefs.setString(
        _collectionsKey,
        jsonEncode(collections.map((item) => item.toJson()).toList()),
      );

  List<TileShortcut> loadShortcuts() =>
      _readList(_shortcutsKey).map(TileShortcut.fromJson).toList();

  List<String> loadPinnedExtensions() {
    final raw = _prefs.getString(_pinnedExtensionsKey);
    if (raw == null) return <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.whereType<String>().toList();
    } catch (_) {
      // повреждённые данные — начинаем с пустого списка
    }
    return <String>[];
  }

  Future<void> savePinnedExtensions(List<String> ids) =>
      _prefs.setString(_pinnedExtensionsKey, jsonEncode(ids));

  Future<void> saveShortcuts(List<TileShortcut> shortcuts) => _prefs.setString(
        _shortcutsKey,
        jsonEncode(shortcuts.map((item) => item.toJson()).toList()),
      );

  Future<void> saveDownloads(List<DownloadItem> downloads) => _prefs.setString(
        _downloadsKey,
        jsonEncode(downloads.map((item) => item.toJson()).toList()),
      );

  List<String> loadSessionTabs() {
    final raw = _prefs.getStringList(_sessionKey);
    return raw ?? const <String>[];
  }

  Future<void> saveSessionTabs(List<String> urls) =>
      _prefs.setStringList(_sessionKey, urls);

  Future<void> clearSession() => _prefs.remove(_sessionKey);

  bool get isOnboarded => _prefs.getBool(_onboardedKey) ?? false;

  Future<void> setOnboarded() => _prefs.setBool(_onboardedKey, true);

  /// Низкоуровневый доступ для шифрованного хранилища паролей.
  String? readRaw(String key) => _prefs.getString(key);

  Future<void> writeRaw(String key, String value) => _prefs.setString(key, value);

  Future<void> removeRaw(String key) => _prefs.remove(key);
}
