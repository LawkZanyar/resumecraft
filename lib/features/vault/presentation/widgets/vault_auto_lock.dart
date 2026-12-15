import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/vault_providers.dart';

/// Locks the vault when the app is hidden or paused, and optionally when
/// this widget leaves the screen (the user left the vault section).
class VaultAutoLock extends ConsumerStatefulWidget {
  const VaultAutoLock({super.key, required this.child, this.lockOnDispose = false});

  final Widget child;
  final bool lockOnDispose;

  @override
  ConsumerState<VaultAutoLock> createState() => _VaultAutoLockState();
}

class _VaultAutoLockState extends ConsumerState<VaultAutoLock> {
  late final AppLifecycleListener _listener;
  late final VaultLock _lock;

  @override
  void initState() {
    super.initState();
    _lock = ref.read(vaultUnlockedProvider.notifier);
    _listener = AppLifecycleListener(onHide: _lock.lock, onPause: _lock.lock);
  }

  @override
  void dispose() {
    _listener.dispose();
    if (widget.lockOnDispose) {
      // Defer: providers cannot be changed while the tree is being torn down.
      final lock = _lock;
      Future.microtask(lock.lock);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
