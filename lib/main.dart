import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/providers/core_providers.dart';
import 'features/notifications/data/notification_providers.dart';
import 'features/notifications/data/notification_service.dart';
import 'features/push/data/push_messaging.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AppConfig.useFakes) {
    await initFirebase();
    // Push messages that arrive while the app is closed.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  final prefs = await SharedPreferences.getInstance();
  final notifications = LocalNotificationService();
  try {
    await notifications.init();
  } catch (e) {
    debugPrint('Notifications are unavailable: $e');
  }
  runApp(
    ProviderScope(
      // Errors are shown to the user with a retry button instead of
      // being retried silently in the background.
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
      child: const ResumeCraftApp(),
    ),
  );
}
