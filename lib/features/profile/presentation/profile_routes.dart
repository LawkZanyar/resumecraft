import 'package:go_router/go_router.dart';

import '../../employer/presentation/views/company_profile_screen.dart';
import 'views/edit_profile_screen.dart';
import 'views/settings_screen.dart';

/// Sub-routes of the Profile tab (`/profile/...`), shared by both roles.
final profileRoutes = <RouteBase>[
  GoRoute(path: 'edit', builder: (_, _) => const EditProfileScreen()),
  GoRoute(path: 'settings', builder: (_, _) => const SettingsScreen()),
  // Company details for employers (Fatemeh).
  GoRoute(path: 'company', builder: (_, _) => const CompanyProfileScreen()),
];
