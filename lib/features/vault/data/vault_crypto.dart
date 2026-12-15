import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'vault_storage.dart';

/// AES-256-GCM encryption for vault files. The key is random, created on
/// first use, and kept only in secure storage (never in a file or the cloud).
class VaultCrypto {
  /// [scope] gives each account its own key.
  VaultCrypto(this._secrets, {String scope = ''}) : keyName = 'vault_key_v1_$scope';

  final String keyName;
  static const _version = 1;

  final SecretStore _secrets;
  final AesGcm _aes = AesGcm.with256bits();
  SecretKey? _key;

  Future<SecretKey> _loadKey() async {
    final cached = _key;
    if (cached != null) return cached;
    final stored = await _secrets.read(keyName);
    if (stored != null) return _key = SecretKey(base64Decode(stored));
    final bytes = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    await _secrets.write(keyName, base64Encode(bytes));
    return _key = SecretKey(bytes);
  }

  /// Output layout: [version][12-byte nonce][ciphertext][16-byte MAC].
  Future<Uint8List> encrypt(List<int> plain) async {
    final box = await _aes.encrypt(plain, secretKey: await _loadKey());
    return Uint8List.fromList([_version, ...box.nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  Future<List<int>> decrypt(Uint8List data) async {
    if (data.length < 1 + 12 + 16 || data.first != _version) {
      throw const FormatException('Unknown vault file format');
    }
    final nonce = data.sublist(1, 13);
    final mac = Mac(data.sublist(data.length - 16));
    final cipher = data.sublist(13, data.length - 16);
    return _aes.decrypt(
      SecretBox(cipher, nonce: nonce, mac: mac),
      secretKey: await _loadKey(),
    );
  }

  Future<Uint8List> encryptJson(Object? value) => encrypt(utf8.encode(jsonEncode(value)));

  Future<Object?> decryptJson(Uint8List data) async => jsonDecode(utf8.decode(await decrypt(data)));

  /// Removes the key, making any remaining vault files unreadable.
  Future<void> destroyKey() async {
    _key = null;
    await _secrets.delete(keyName);
  }
}

/// Fallback unlock PIN for devices without biometrics or a screen lock.
/// Stored as a salted PBKDF2-SHA256 hash, never as the PIN itself.
class VaultPin {
  VaultPin(this._secrets, {String scope = ''})
    : hashName = 'vault_pin_hash_v1_$scope',
      saltName = 'vault_pin_salt_v1_$scope';

  final String hashName;
  final String saltName;

  final SecretStore _secrets;
  final _kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 60000, bits: 256);

  Future<bool> get isSet async => (await _secrets.read(hashName)) != null;

  Future<String> _hash(String pin, List<int> salt) async {
    final key = await _kdf.deriveKeyFromPassword(password: pin, nonce: salt);
    return base64Encode(await key.extractBytes());
  }

  Future<void> set(String pin) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    await _secrets.write(saltName, base64Encode(salt));
    await _secrets.write(hashName, await _hash(pin, salt));
  }

  Future<bool> verify(String pin) async {
    final hash = await _secrets.read(hashName);
    final salt = await _secrets.read(saltName);
    if (hash == null || salt == null) return false;
    return await _hash(pin, base64Decode(salt)) == hash;
  }

  Future<void> clear() async {
    await _secrets.delete(hashName);
    await _secrets.delete(saltName);
  }
}
