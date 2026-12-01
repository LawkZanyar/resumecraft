import 'package:go_router/go_router.dart';

import 'views/edit_profile_screen.dart';
import 'views/settings_screen.dart';

/// Sub-routes of the Profile tab (`/profile/...`), shared by both roles.
final profileRoutes = <RouteBase>[
  GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen()),
  GoRoute(path: 'settings', builder: (_, _) => const SettingsScreen()),
];
