import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/vault_entry.dart';
import '../services/autofill_bridge.dart';
import '../services/vault_service.dart';

/// Состояние хранилища паролей: разблокировка, записи, автоблокировка.
class VaultController extends ChangeNotifier {
  VaultController(this._service);

  final VaultService _service;

  final List<VaultEntry> entries = <VaultEntry>[];
  bool unlocked = false;
  String? error;
  String? _masterPassword;
  DateTime? _unlockedAt;
  Timer? _lockTimer;

  bool get hasVault => _service.hasVault;
  bool get hasEntries => entries.isNotEmpty;

  int _autoLockMinutes = 5;

  void configureAutoLock(int minutes) {
    _autoLockMinutes = minutes;
    if (unlocked) _scheduleLock();
  }

  /// Фиксирует активность пользователя, сдвигая автоблокировку.
  void touch() {
    if (unlocked) _scheduleLock();
  }

  void _scheduleLock() {
    _lockTimer?.cancel();
    if (_autoLockMinutes <= 0) return;
    _lockTimer = Timer(Duration(minutes: _autoLockMinutes), lock);
  }

  Future<bool> createVault(String masterPassword) async {
    try {
      await _service.create(masterPassword);
      _masterPassword = masterPassword;
      entries
        ..clear();
      unlocked = true;
      error = null;
      _unlockedAt = DateTime.now();
      _scheduleLock();
      notifyListeners();
      return true;
    } catch (e) {
      error = 'Не удалось создать хранилище: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> unlock(String masterPassword) async {
    final loaded = await _service.unlock(masterPassword);
    if (loaded == null) {
      error = 'Неверный мастер-пароль';
      notifyListeners();
      return false;
    }
    _masterPassword = masterPassword;
    entries
      ..clear()
      ..addAll(loaded);
    unlocked = true;
    error = null;
    _unlockedAt = DateTime.now();
    _scheduleLock();
    notifyListeners();
    await _mergePending();
    return true;
  }

  /// Переносит отложенные записи (сохранённые при заблокированном хранилище)
  /// в основное хранилище после разблокировки.
  Future<void> _mergePending() async {
    if (!unlocked || _masterPassword == null) return;
    try {
      final pending = await AutofillBridge.listPending();
      if (pending.isEmpty) return;
      var added = false;
      for (final item in pending) {
        final username = item['username'] ?? '';
        final password = item['password'] ?? '';
        final domain = item['domain'] ?? '';
        final title = item['title'] ?? '';
        if (password.isEmpty) continue;
        final duplicate = entries.any(
          (e) => e.username == username && e.password == password,
        );
        if (duplicate) continue;
        entries.insert(
          0,
          VaultEntry(
            id: (item['id'] ?? '').isNotEmpty
                ? item['id']!
                : DateTime.now().microsecondsSinceEpoch.toString(),
            title: title.isEmpty ? domain : title,
            url: domain,
            username: username,
            password: password,
          ),
        );
        added = true;
      }
      if (added) {
        await _persist();
        await AutofillBridge.clearPending();
        notifyListeners();
      } else {
        await AutofillBridge.clearPending();
      }
    } catch (_) {
      // при ошибке отложенные записи остаются на месте
    }
  }

  /// Сохраняет пароль, даже если хранилище заблокировано или ещё не создано.
  /// На Android пишет в защищённое Keystore-хранилище отложенных записей.
  Future<bool> saveCredentialWhileLocked(VaultEntry entry) async {
    if (unlocked && _masterPassword != null) {
      return addEntry(entry);
    }
    await AutofillBridge.upsertPending(entry);
    return true;
  }

  void lock() {
    _lockTimer?.cancel();
    _masterPassword = null;
    unlocked = false;
    entries.clear();
    _unlockedAt = null;
    notifyListeners();
  }

  Duration? get unlockedFor => _unlockedAt == null
      ? null
      : DateTime.now().difference(_unlockedAt!);

  Future<bool> _persist() async {
    final password = _masterPassword;
    if (password == null) return false;
    try {
      await _service.save(password, entries);
      error = null;
      // синхронизируем записи в нативное зеркало автозаполнения
      await AutofillBridge.clearAll();
      for (final entry in entries.where((e) =>
          e.username.trim().isNotEmpty && e.password.trim().isNotEmpty)) {
        await AutofillBridge.upsert(entry);
      }
      return true;
    } catch (e) {
      error = 'Не удалось сохранить: $e';
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<bool> addEntry(VaultEntry entry) async {
    entries.insert(0, entry);
    final ok = await _persist();
    if (!ok) entries.remove(entry);
    return ok;
  }

  Future<bool> updateEntry(VaultEntry updated) async {
    final index = entries.indexWhere((item) => item.id == updated.id);
    if (index < 0) return false;
    final previous = entries[index];
    updated.updatedAt = DateTime.now();
    entries[index] = updated;
    final ok = await _persist();
    if (!ok) entries[index] = previous;
    return ok;
  }

  Future<bool> deleteEntry(VaultEntry entry) async {
    final index = entries.indexOf(entry);
    if (index < 0) return false;
    entries.removeAt(index);
    final ok = await _persist();
    if (!ok) entries.insert(index, entry);
    return ok;
  }

  Future<bool> changeMasterPassword(String oldPassword, String newPassword) async {
    try {
      await _service.changeMasterPassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
      );
      _masterPassword = newPassword;
      error = null;
      notifyListeners();
      return true;
    } catch (e) {
      error = '$e';
      notifyListeners();
      return false;
    }
  }

  Future<void> destroyVault() async {
    await _service.destroy();
    await AutofillBridge.clearAll();
    lock();
  }

  List<VaultEntry> search(String query) {
    if (query.trim().isEmpty) return List<VaultEntry>.unmodifiable(entries);
    final q = query.toLowerCase();
    return entries
        .where((entry) =>
            entry.title.toLowerCase().contains(q) ||
            entry.username.toLowerCase().contains(q) ||
            entry.url.toLowerCase().contains(q))
        .toList();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }
}
