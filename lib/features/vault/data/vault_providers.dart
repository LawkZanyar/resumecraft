import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../../shared/domain/domain.dart';
import '../../auth/data/account_providers.dart';
import 'biometric_service.dart';
import 'encrypted_vault_repository.dart';
import 'vault_crypto.dart';
import 'vault_storage.dart';

/// The vault is a device feature: it always uses real secure storage and
/// encrypted files, in both run modes. Tests override these providers.
final secretStoreProvider = Provider<SecretStore>((ref) => SecureSecretStore());

final _vaultScopeProvider = Provider<String>(
  (ref) => ref.watch(currentUserIdProvider) ?? 'signed-out',
);

final blobStoreProvider = Provider<BlobStore>(
  (ref) => FileBlobStore(ref.watch(_vaultScopeProvider)),
);

final vaultCryptoProvider = Provider<VaultCrypto>(
  (ref) => VaultCrypto(ref.watch(secretStoreProvider), scope: ref.watch(_vaultScopeProvider)),
);

final vaultPinProvider = Provider<VaultPin>(
  (ref) => VaultPin(ref.watch(secretStoreProvider), scope: ref.watch(_vaultScopeProvider)),
);

final vaultRepositoryProvider = Provider<VaultRepository>(
  (ref) => EncryptedVaultRepository(
    blobs: ref.watch(blobStoreProvider),
    crypto: ref.watch(vaultCryptoProvider),
    newId: () => ref.read(uuidProvider).v4(),
  ),
);

final biometricServiceProvider = Provider<BiometricService>((ref) => DeviceBiometricService());

final unlockCapabilityProvider = FutureProvider<UnlockCapability>(
  (ref) => ref.watch(biometricServiceProvider).capability(),
);

/// Whether the user wants the system biometric prompt (default) or the
/// vault PIN only.
class BiometricPreference extends Notifier<bool> {
  static const _key = 'vault_use_biometrics';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> set(bool value) async {
    state = value;
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
  }
}

final biometricPreferenceProvider = NotifierProvider<BiometricPreference, bool>(
  BiometricPreference.new,
);

/// True while the vault is unlocked. Locks again when the user leaves the
/// vault section or the app goes to the background.
class VaultLock extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(currentUserIdProvider); // signing out locks the vault
    return false;
  }

  void unlock() => state = true;

  void lock() {
    // The auto-lock may run after sign-out has already disposed the vault.
    if (ref.mounted) state = false;
  }
}

final vaultUnlockedProvider = NotifierProvider<VaultLock, bool>(VaultLock.new);

/// Vault items, refreshed after every change.
final vaultItemsProvider = FutureProvider.autoDispose<List<VaultItem>>((ref) async {
  return (await ref.watch(vaultRepositoryProvider).listItems()).unwrap();
});
