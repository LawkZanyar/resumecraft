import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import '../config/app_config.dart';

/// True when the app talks to the local Emulator Suite: a `demo-` project,
/// or any project run with `--dart-define=USE_EMULATORS=true`.
bool get isDemoFirebaseProject =>
    Firebase.apps.isNotEmpty &&
    (AppConfig.useEmulators || Firebase.app().options.projectId.startsWith('demo-'));

/// Initializes Firebase for the live mode (`USE_FAKES=false`).
///
/// - `demo-*` project or `USE_EMULATORS=true`: connects Auth and Firestore to
///   the Emulator Suite (nothing reaches the real project's data).
/// - Real project: activates App Check, which protects the AI quota.
Future<void> initFirebase() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Offline cache so recent data stays visible without a connection.
  // Set before connecting to the emulator, which adjusts the host setting.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  if (isDemoFirebaseProject) {
    await FirebaseAuth.instance.useAuthEmulator(AppConfig.emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(AppConfig.emulatorHost, 8080);
  } else {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kReleaseMode
          ? const AndroidPlayIntegrityProvider()
          : const AndroidDebugProvider(),
      providerApple: kReleaseMode ? const AppleAppAttestProvider() : const AppleDebugProvider(),
    );
  }
}
