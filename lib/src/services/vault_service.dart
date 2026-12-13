import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../models/vault_entry.dart';
import 'prefs_store.dart';

/// Шифрованное хранилище паролей.
///
/// Мастер-пароль никогда не сохраняется: из него по PBKDF2-HMAC-SHA256
/// выводится ключ AES-256-GCM, которым шифруется JSON с записями.
/// В настройках лежат только соль, nonce и шифротекст.
class VaultService {
  VaultService(this._store);

  final PrefsStore _store;

  static const String _saltKey = 'shubka.vault.salt';
  static const String _blobKey = 'shubka.vault.blob';
  static const int _iterations = 120000;

  final AesGcm _cipher = AesGcm.with256bits();

  bool get hasVault => (_store.readRaw(_saltKey) ?? '').isNotEmpty;

  Future<Uint8List> _randomBytes(int length) async {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  Future<SecretKey> _deriveKey(String masterPassword, Uint8List salt) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(masterPassword)),
      nonce: salt,
    );
  }

  /// Создаёт новое хранилище с мастер-паролем.
  Future<void> create(String masterPassword) async {
    final salt = await _randomBytes(16);
    await _store.writeRaw(_saltKey, base64Encode(salt));
    await _encryptAndStore(masterPassword, salt, const <VaultEntry>[]);
  }

  /// Пробует расшифровать хранилище; при неверном пароле вернёт null.
  Future<List<VaultEntry>?> unlock(String masterPassword) async {
    final saltRaw = _store.readRaw(_saltKey);
    final blobRaw = _store.readRaw(_blobKey);
    if (saltRaw == null || saltRaw.isEmpty || blobRaw == null || blobRaw.isEmpty) {
      return null;
    }
    try {
      final salt = base64Decode(saltRaw);
      final payload = jsonDecode(blobRaw) as Map<String, dynamic>;
      final key = await _deriveKey(masterPassword, salt);
      final clear = await _cipher.decrypt(
        SecretBox(
          base64Decode(payload['data'] as String),
          nonce: base64Decode(payload['nonce'] as String),
          mac: Mac(base64Decode(payload['mac'] as String)),
        ),
        secretKey: key,
      );
      final decoded = jsonDecode(utf8.decode(clear)) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(VaultEntry.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _encryptAndStore(
    String masterPassword,
    Uint8List salt,
    List<VaultEntry> entries,
  ) async {
    final key = await _deriveKey(masterPassword, salt);
    final nonce = await _randomBytes(12);
    final clear = utf8.encode(
      jsonEncode(entries.map((entry) => entry.toJson()).toList()),
    );
    final box = await _cipher.encrypt(clear, secretKey: key, nonce: nonce);
    final payload = {
      'v': 1,
      'iterations': _iterations,
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'data': base64Encode(box.cipherText),
    };
    await _store.writeRaw(_blobKey, jsonEncode(payload));
  }

  /// Перешифровывает записи текущим мастер-паролем.
  Future<void> save(String masterPassword, List<VaultEntry> entries) async {
    final saltRaw = _store.readRaw(_saltKey);
    if (saltRaw == null || saltRaw.isEmpty) {
      throw StateError('Хранилище ещё не создано');
    }
    await _encryptAndStore(masterPassword, base64Decode(saltRaw), entries);
  }

  /// Меняет мастер-пароль, сохраняя все записи.
  Future<void> changeMasterPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final entries = await unlock(oldPassword);
    if (entries == null) {
      throw StateError('Неверный текущий пароль');
    }
    final salt = await _randomBytes(16);
    await _store.writeRaw(_saltKey, base64Encode(salt));
    await _encryptAndStore(newPassword, salt, entries);
  }

  Future<void> destroy() async {
    await _store.removeRaw(_saltKey);
    await _store.removeRaw(_blobKey);
  }

  /// Генератор надёжных паролей.
  static String generatePassword({
    int length = 18,
    bool useUppercase = true,
    bool useDigits = true,
    bool useSymbols = true,
  }) {
    const lower = 'abcdefghijkmnopqrstuvwxyz';
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const digits = '23456789';
    const symbols = '!@#\$%^&*()-_=+[]{};:,.?';

    final pools = <String>[lower];
    if (useUppercase) pools.add(upper);
    if (useDigits) pools.add(digits);
    if (useSymbols) pools.add(symbols);

    final random = Random.secure();
    final all = pools.join();
    final chars = <String>[
      for (final pool in pools) pool[random.nextInt(pool.length)],
    ];
    while (chars.length < length) {
      chars.add(all[random.nextInt(all.length)]);
    }
    chars.shuffle(random);
    return chars.join();
  }

  /// Грубая оценка стойкости для индикатора в UI.
  static double strength(String password) {
    var score = 0.0;
    if (password.length >= 8) score += 0.25;
    if (password.length >= 12) score += 0.2;
    if (password.length >= 18) score += 0.15;
    if (RegExp(r'[a-z]').hasMatch(password)) score += 0.1;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 0.1;
    if (RegExp(r'\d').hasMatch(password)) score += 0.1;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score += 0.1;
    return score.clamp(0.0, 1.0);
  }
}
