import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/state_views.dart';
import '../../data/biometric_service.dart';
import '../viewmodels/vault_view_model.dart';

/// Unlocks the vault with the safest method available:
/// system biometrics (with device PIN fallback) when possible, otherwise the
/// app's vault PIN. Returns true when unlocked.
Future<bool> unlockVault(BuildContext context, WidgetRef ref) async {
  final r = await ref.read(vaultViewModelProvider.notifier).unlockWithSystem();
  if (r != null) {
    if (!context.mounted) return false;
    switch (r) {
      case UnlockResult.success:
        return true;
      case UnlockResult.cancelled:
        return false;
      case UnlockResult.lockedOut:
        showAppSnackBar(context, 'Too many attempts. Use your vault PIN instead.', error: true);
      case UnlockResult.unavailable:
      case UnlockResult.failed:
        showAppSnackBar(context, 'Biometric unlock is not available. Use your vault PIN.');
    }
  }
  if (!context.mounted) return false;
  return _unlockWithPin(context, ref);
}

Future<bool> _unlockWithPin(BuildContext context, WidgetRef ref) async {
  final vm = ref.read(vaultViewModelProvider.notifier);
  final creating = !await vm.hasPin();
  if (!context.mounted) return false;
  final entered = await showPinDialog(context, creating: creating);
  if (entered == null) return false;
  final ok = await vm.unlockWithPin(entered, creating: creating);
  if (!ok && context.mounted) showAppSnackBar(context, 'Wrong PIN.', error: true);
  return ok;
}

/// Asks for a 4 to 8 digit PIN. When [creating], asks twice.
Future<String?> showPinDialog(BuildContext context, {required bool creating}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PinDialog(creating: creating),
  );
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.creating});

  final bool creating;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final p = _pin.text;
    if (!RegExp(r'^\d{4,8}$').hasMatch(p)) {
      setState(() => _error = 'Use 4 to 8 digits');
      return;
    }
    if (widget.creating && p != _confirm.text) {
      setState(() => _error = 'The PINs do not match');
      return;
    }
    Navigator.pop(context, p);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(labelText: label, counterText: '');
    final fmt = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      title: Text(widget.creating ? 'Create a vault PIN' : 'Enter your vault PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.creating)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'This device has no fingerprint or screen lock, so the vault uses its own PIN.',
              ),
            ),
          TextField(
            key: const Key('vault_pin'),
            controller: _pin,
            autofocus: true,
            obscureText: true,
            maxLength: 8,
            keyboardType: TextInputType.number,
            inputFormatters: fmt,
            decoration: deco('PIN'),
            onSubmitted: (_) => widget.creating ? null : _submit(),
          ),
          if (widget.creating)
            TextField(
              key: const Key('vault_pin_confirm'),
              controller: _confirm,
              obscureText: true,
              maxLength: 8,
              keyboardType: TextInputType.number,
              inputFormatters: fmt,
              decoration: deco('Confirm PIN'),
              onSubmitted: (_) => _submit(),
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('vault_pin_ok'),
          onPressed: _submit,
          child: const Text('Unlock'),
        ),
      ],
    );
  }
}
