import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/connectivity_service.dart';

enum NetworkStatus { online, offline, syncing }

/// ViewModel of the app-wide offline banner: offline, back online while
/// changes made offline are being sent ("syncing"), or online.
class OfflineViewModel extends Notifier<NetworkStatus> {
  StreamSubscription<bool>? _sub;

  @override
  NetworkStatus build() {
    final service = ref.watch(connectivityServiceProvider);
    _sub = service.changes.listen(_onChange);
    ref.onDispose(() => _sub?.cancel());
    service.isOnline().then((on) {
      if (ref.mounted && !on) state = NetworkStatus.offline;
    });
    return NetworkStatus.online;
  }

  Future<void> _onChange(bool online) async {
    if (!online) {
      state = NetworkStatus.offline;
      return;
    }
    if (state != NetworkStatus.offline) return;
    state = NetworkStatus.syncing;
    try {
      await ref.read(waitForSyncProvider)().timeout(const Duration(seconds: 30));
    } catch (_) {
      // Still sending in the background; the banner should not stay forever.
    }
    if (ref.mounted && state == NetworkStatus.syncing) state = NetworkStatus.online;
  }
}

final offlineViewModelProvider = NotifierProvider<OfflineViewModel, NetworkStatus>(
  OfflineViewModel.new,
);
