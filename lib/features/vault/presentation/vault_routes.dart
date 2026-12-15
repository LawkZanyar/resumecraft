import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import 'views/biometric_settings_screen.dart';
import 'views/vault_item_screen.dart';
import 'views/vault_screen.dart';

/// Secure resume vault (Lawk): full-screen routes for both roles.
final vaultRoutes = <RouteBase>[
  GoRoute(
    path: Routes.vault,
    builder: (_, _) => const VaultScreen(),
    routes: [
      GoRoute(
        path: 'item/:id',
        builder: (_, s) => VaultItemScreen(itemId: s.pathParameters['id']!),
      ),
      GoRoute(path: 'biometrics', builder: (_, _) => const BiometricSettingsScreen()),
    ],
  ),
];
