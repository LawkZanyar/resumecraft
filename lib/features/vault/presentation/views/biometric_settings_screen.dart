import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../data/biometric_service.dart';
import '../../data/vault_providers.dart';
import '../widgets/vault_unlock.dart';
import '../viewmodels/vault_view_model.dart';

/// Biometric settings: device capability, preferred unlock method and the
/// fallback vault PIN.
class BiometricSettingsScreen extends ConsumerWidget {
  const BiometricSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capability = ref.watch(unlockCapabilityProvider);
    final useBiometrics = ref.watch(biometricPreferenceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Biometric settings')),
      body: ListView(
        padding: AppSpacing.page,
        children: [
          AppCard(
            child: capability.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => const Text('Could not check this device.'),
              data: (c) => Row(
                children: [
                  Icon(switch (c) {
                    UnlockCapability.biometrics => Icons.fingerprint_rounded,
                    UnlockCapability.deviceCredential => Icons.lock_outline_rounded,
                    UnlockCapability.none => Icons.no_encryption_gmailerrorred_outlined,
                  }),
                  AppSpacing.gapMd,
                  Expanded(
                    child: Text(switch (c) {
                      UnlockCapability.biometrics =>
                        'Fingerprint or face unlock is available on this device.',
                      UnlockCapability.deviceCredential =>
                        'No fingerprint or face is enrolled. Your screen lock will be used instead.',
                      UnlockCapability.none =>
                        'This device has no secure screen lock. The vault uses its own PIN.',
                    }),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader('Vault unlock'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('use_biometrics'),
                  title: const Text('Use fingerprint, face or screen lock'),
                  subtitle: const Text('Turn off to always use the vault PIN'),
                  value: useBiometrics && capability.value != UnlockCapability.none,
                  onChanged: capability.value == UnlockCapability.none
                      ? null
                      : (v) => ref.read(vaultViewModelProvider.notifier).setUseBiometrics(v),
                ),
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: const Text('Set or change vault PIN'),
                  onTap: () async {
                    final pin = await showPinDialog(context, creating: true);
                    if (pin == null) return;
                    await ref.read(vaultViewModelProvider.notifier).setPin(pin);
                    if (context.mounted) showAppSnackBar(context, 'Vault PIN saved');
                  },
                ),
              ],
            ),
          ),
          AppSpacing.gapLg,
          Text(
            'The vault locks automatically when you leave it or switch apps. Its files are '
            'encrypted with AES-256 and the key is kept in this device\'s secure storage.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
