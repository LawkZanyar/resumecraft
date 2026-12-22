import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import 'views/notification_settings_screen.dart';
import 'views/reminders_screen.dart';

/// Notification settings and reminders (Lawk): full-screen routes.
final notificationRoutes = <RouteBase>[
  GoRoute(path: Routes.notificationSettings, builder: (_, _) => const NotificationSettingsScreen()),
  GoRoute(path: Routes.reminders, builder: (_, _) => const RemindersScreen()),
];
