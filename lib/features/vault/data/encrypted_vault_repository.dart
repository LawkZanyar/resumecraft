import 'dart:convert';
import 'dart:typed_data';

import '../../../shared/domain/domain.dart';
import 'vault_crypto.dart';
import 'vault_storage.dart';

/// Device-only, encrypted resume vault. The index (titles, folders) and
/// every resume version are stored as AES-GCM ciphertext. Nothing is plaintext.
class EncryptedVaultRepository implements VaultRepository {
  EncryptedVaultRepository({
    required BlobStore blobs,
    required VaultCrypto crypto,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _blobs = blobs,
       _crypto = crypto,
       _clock = clock ?? DateTime.now,
       _newId = newId ?? (() => DateTime.now().microsecondsSinceEpoch.toString());

  static const _indexName = 'index.bin';

  final BlobStore _blobs;
  final VaultCrypto _crypto;
  final DateTime Function() _clock;
  final String Function() _newId;

  static Failure _err(Object e) => e is Failure
      ? e
      : Failure(FailureKind.storage, 'The vault could not be read or written.', cause: e);

  Future<List<VaultItem>> _index() async {
    final raw = await _blobs.read(_indexName);
    if (raw == null) return [];
    final list = await _crypto.decryptJson(raw);
    return list is List
        ? list.whereType<Map<String, Object?>>().map(VaultItem.fromMap).toList()
        : <VaultItem>[];
  }

  Future<void> _saveIndex(List<VaultItem> items) async =>
      _blobs.write(_indexName, await _crypto.encryptJson(items.map((i) => i.toMap()).toList()));

  static String _blobName(String id) => 'item_$id.bin';

  @override
  Future<Result<List<VaultItem>>> listItems() => guard(() async {
    final items = await _index();
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }, onError: _err);

  @override
  Future<Result<VaultItem>> saveResume(Resume resume, {required String folder}) => guard(() async {
    final items = await _index();
    final previous = items.where(
      (i) => i.sourceResumeId == resume.resumeId && resume.resumeId.isNotEmpty,
    );
    final version = previous.isEmpty
        ? 1
        : previous.map((i) => i.version).reduce((a, b) => a > b ? a : b) + 1;
    final id = _newId();
    final cipher = await _crypto.encryptJson(resume.toMap());
    await _blobs.write(_blobName(id), cipher);
    final item = VaultItem(
      id: id,
      title: resume.title,
      folder: folder.trim().isEmpty ? 'General' : folder.trim(),
      version: version,
      createdAt: _clock(),
      sourceResumeId: resume.resumeId.isEmpty ? null : resume.resumeId,
      sizeBytes: cipher.length,
    );
    await _saveIndex([...items, item]);
    return item;
  }, onError: _err);

  @override
  Future<Result<Resume>> openItem(String id) => guard(() async {
    final raw = await _blobs.read(_blobName(id));
    if (raw == null) throw const Failure.notFound('This vault item no longer exists.');
    final map = await _crypto.decryptJson(raw);
    if (map is! Map<String, Object?>) throw const Failure.storage('The vault item is damaged.');
    return Resume.fromMap(map);
  }, onError: _err);

  @override
  Future<Result<String>> exportItem(String id) => guard(() async {
    final resume = (await openItem(id)).unwrap();
    final item = (await _index()).firstWhere((i) => i.id == id);
    final safe = item.title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    final bytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(resume.toMap())),
    );
    return _blobs.writeExport('${safe}_v${item.version}.json', bytes);
  }, onError: _err);

  @override
  Future<Result<void>> moveItem(String id, String folder) => guard(() async {
    final items = await _index();
    await _saveIndex([for (final i in items) i.id == id ? i.copyWith(folder: folder) : i]);
  }, onError: _err);

  @override
  Future<Result<void>> deleteItem(String id) => guard(() async {
    await _blobs.delete(_blobName(id));
    final items = await _index();
    await _saveIndex(items.where((i) => i.id != id).toList());
  }, onError: _err);

  @override
  Future<Result<void>> deleteAll() => guard(() async {
    await _blobs.deleteAll();
    await _crypto.destroyKey();
  }, onError: _err);
}
