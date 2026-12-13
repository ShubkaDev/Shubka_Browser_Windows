import 'dart:io';

import 'package:flutter/services.dart';

import '../models/vault_entry.dart';

/// Мост приложение ↔ системный AutofillService.
///
/// Зеркалирует записи хранилища паролей в защищённое нативное хранилище
/// (AES-GCM, ключ в Android Keystore), которое читает AutofillService.
/// Это позволяет системе предлагать сохранённые логины в любых приложениях
/// без повторного ввода мастер-пароля (как стандартный менеджер паролей).
class AutofillBridge {
  static const MethodChannel _channel =
      MethodChannel('ru.shubka.browser/autofill');

  static bool get isSupported => Platform.isAndroid;

  /// Получить записи, хранящиеся в нативном зеркале.
  static Future<List<Map<String, String>>> listLogins() async {
    if (!isSupported) return const [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listLogins');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((map) => map.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Записать (или обновить) один логин в нативное зеркало.
  static Future<void> upsert(VaultEntry entry) async {
    if (!isSupported || entry.username.isEmpty || entry.password.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('upsertLogin', {
        if (entry.id.isNotEmpty) 'id': entry.id,
        'domain': _domainOf(entry.url),
        'username': entry.username,
        'password': entry.password,
        'title': entry.title,
      });
    } catch (_) {}
  }

  /// Удалить логин из нативного зеркала.
  static Future<void> delete(VaultEntry entry) async {
    if (!isSupported || entry.id.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('deleteLogin', entry.id);
    } catch (_) {}
  }

  /// Очистить нативное зеркало.
  static Future<void> clearAll() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('clearAll');
    } catch (_) {}
  }

  /// Отложенные записи, сохранённые при заблокированном хранилище.
  static Future<List<Map<String, String>>> listPending() async {
    if (!isSupported) return const [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listPending');
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((map) => map.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Сохранить запись в отложенное хранилище (работает при заблокированном
  /// мастер-хранилище — данные шифруются ключом Android Keystore).
  static Future<void> upsertPending(VaultEntry entry) async {
    if (!isSupported || entry.password.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('upsertPending', {
        if (entry.id.isNotEmpty) 'id': entry.id,
        'domain': _domainOf(entry.url),
        'username': entry.username,
        'password': entry.password,
        'title': entry.title,
      });
    } catch (_) {}
  }

  static Future<void> clearPending() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('clearPending');
    } catch (_) {}
  }

  static Future<void> deletePending(String id) async {
    if (!isSupported || id.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('deletePending', id);
    } catch (_) {}
  }

  static String _domainOf(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host;
      if (host.isEmpty) return url;
      return host.startsWith('www.') ? host.substring(4) : host;
    } catch (_) {
      return url;
    }
  }
}