import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';

/// Whether the phone has any network, and when that changes.
abstract interface class ConnectivityService {
  Future<bool> isOnline();
  Stream<bool> get changes;
}

class DeviceConnectivityService implements ConnectivityService {
  final _c = Connectivity();

  static bool _online(List<ConnectivityResult> r) => r.any((c) => c != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async => _online(await _c.checkConnectivity());

  @override
  Stream<bool> get changes => _c.onConnectivityChanged.map(_online).distinct();
}

/// Always online (sample mode and tests).
class AlwaysOnline implements ConnectivityService {
  @override
  Future<bool> isOnline() async => true;

  @override
  Stream<bool> get changes => const Stream.empty();
}

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => AppConfig.useFakes ? AlwaysOnline() : DeviceConnectivityService(),
);

/// Completes when Firestore has sent every change made offline.
typedef WaitForSync = Future<void> Function();

final waitForSyncProvider = Provider<WaitForSync>(
  (ref) =>
      AppConfig.useFakes ? () async {} : () => FirebaseFirestore.instance.waitForPendingWrites(),
);
