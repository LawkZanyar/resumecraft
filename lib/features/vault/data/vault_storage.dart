import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Small secret values (encryption key, PIN hash). Backed by the Android
/// Keystore / iOS Keychain through flutter_secure_storage.
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureSecretStore implements SecretStore {
  SecureSecretStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);

  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

/// Encrypted blobs on disk. Only ciphertext ever reaches this layer.
abstract interface class BlobStore {
  Future<Uint8List?> read(String name);
  Future<void> write(String name, Uint8List bytes);
  Future<void> delete(String name);
  Future<void> deleteAll();

  /// Writes a decrypted export the user asked for and returns its path.
  Future<String> writeExport(String fileName, Uint8List bytes);
}

class FileBlobStore implements BlobStore {
  /// [scope] keeps each account's vault in its own folder.
  FileBlobStore(this.scope);

  final String scope;

  Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final safe = scope.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final d = Directory('${base.path}${Platform.pathSeparator}vault${Platform.pathSeparator}$safe');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  Future<File> _file(String name) async =>
      File('${(await _dir()).path}${Platform.pathSeparator}$name');

  @override
  Future<Uint8List?> read(String name) async {
    final f = await _file(name);
    return f.existsSync() ? f.readAsBytes() : null;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async =>
      (await _file(name)).writeAsBytes(bytes, flush: true);

  @override
  Future<void> delete(String name) async {
    final f = await _file(name);
    if (f.existsSync()) await f.delete();
  }

  @override
  Future<void> deleteAll() async {
    final d = await _dir();
    if (d.existsSync()) await d.delete(recursive: true);
  }

  @override
  Future<String> writeExport(String fileName, Uint8List bytes) async {
    final docs = await getApplicationDocumentsDirectory();
    final f = File('${docs.path}${Platform.pathSeparator}$fileName');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }
}

/// In-memory versions for tests and the fake mode.
class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class MemoryBlobStore implements BlobStore {
  final Map<String, Uint8List> blobs = {};
  final Map<String, Uint8List> exports = {};

  @override
  Future<Uint8List?> read(String name) async => blobs[name];

  @override
  Future<void> write(String name, Uint8List bytes) async => blobs[name] = bytes;

  @override
  Future<void> delete(String name) async => blobs.remove(name);

  @override
  Future<void> deleteAll() async => blobs.clear();

  @override
  Future<String> writeExport(String fileName, Uint8List bytes) async {
    exports[fileName] = bytes;
    return 'memory://$fileName';
  }
}
