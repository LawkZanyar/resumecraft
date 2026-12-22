import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../auth/data/account_providers.dart';
import '../../../resume/data/resume_providers.dart';
import '../../data/biometric_service.dart';
import '../../data/vault_providers.dart';

/// How the vault will be unlocked on this device.
enum VaultUnlockMethod { biometrics, screenLock, pin }

/// Which unlock method the locked vault offers, from the device's capability
/// and the user's preference. Null while the capability is being checked.
final vaultUnlockMethodProvider = Provider<VaultUnlockMethod?>((ref) {
  final capability = ref.watch(unlockCapabilityProvider).value;
  if (capability == null) return null;
  if (!ref.watch(biometricPreferenceProvider) || capability == UnlockCapability.none) {
    return VaultUnlockMethod.pin;
  }
  return capability == UnlockCapability.biometrics
      ? VaultUnlockMethod.biometrics
      : VaultUnlockMethod.screenLock;
});

/// ViewModel of the secure vault: unlocking (system biometrics or the vault
/// PIN), locking, and saving, moving, restoring and deleting encrypted
/// resume versions. The views only show dialogs and messages.
class VaultViewModel extends Notifier<void> {
  @override
  void build() {}

  VaultRepository get _repo => ref.read(vaultRepositoryProvider);

  /// Tries the system prompt (fingerprint, face or screen lock). Returns null
  /// when the user prefers the vault PIN or the device has no screen lock.
  Future<UnlockResult?> unlockWithSystem() async {
    final capability = await ref.read(unlockCapabilityProvider.future);
    if (!ref.read(biometricPreferenceProvider) || capability == UnlockCapability.none) {
      return null;
    }
    final r = await ref.read(biometricServiceProvider).authenticate('Unlock your resume vault');
    if (r == UnlockResult.success) ref.read(vaultUnlockedProvider.notifier).unlock();
    return r;
  }

  /// True when a vault PIN has been created on this device.
  Future<bool> hasPin() => ref.read(vaultPinProvider).isSet;

  /// Creates the PIN ([creating]) or checks it. Unlocks on success.
  Future<bool> unlockWithPin(String pin, {required bool creating}) async {
    final store = ref.read(vaultPinProvider);
    if (creating) {
      await store.set(pin);
    } else if (!await store.verify(pin)) {
      return false;
    }
    ref.read(vaultUnlockedProvider.notifier).unlock();
    return true;
  }

  Future<void> setPin(String pin) => ref.read(vaultPinProvider).set(pin);

  Future<void> setUseBiometrics(bool value) =>
      ref.read(biometricPreferenceProvider.notifier).set(value);

  void lock() => ref.read(vaultUnlockedProvider.notifier).lock();

  Future<Result<VaultItem>> saveResume(Resume resume, String folder) async {
    final r = await _repo.saveResume(resume, folder: folder);
    ref.invalidate(vaultItemsProvider);
    return r;
  }

  Future<Result<String>> export(String itemId) => _repo.exportItem(itemId);

  Future<Result<void>> move(String itemId, String folder) async {
    final r = await _repo.moveItem(itemId, folder);
    ref.invalidate(vaultItemsProvider);
    return r;
  }

  Future<Result<void>> delete(String itemId) async {
    final r = await _repo.deleteItem(itemId);
    ref.invalidate(vaultItemsProvider);
    return r;
  }

  /// Copies a vault version back to My Resumes as a new resume.
  Future<Result<Resume>> restore(Resume r) {
    final now = DateTime.now();
    return ref
        .read(resumeRepositoryProvider)
        .saveResume(
          r.copyWith(
            resumeId: '',
            userId: ref.read(currentUserIdProvider),
            title: '${r.title} (from vault)',
            isSample: false,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }
}

final vaultViewModelProvider = NotifierProvider<VaultViewModel, void>(VaultViewModel.new);

/// One decrypted vault version, opened while the vault is unlocked.
final vaultResumeProvider = FutureProvider.autoDispose.family<Resume, String>(
  (ref, id) async => (await ref.watch(vaultRepositoryProvider).openItem(id)).unwrap(),
);
