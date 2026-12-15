import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../onboarding/presentation/views/onboarding_screen.dart';
import 'views/delete_account_screen.dart';
import 'views/login_screen.dart';
import 'views/register_screen.dart';
import 'views/reset_password_screen.dart';
import 'views/splash_screen.dart';

/// Access screens, plus account deletion (full screen, both roles).
final authRoutes = <RouteBase>[
  GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
  GoRoute(path: Routes.onboarding, builder: (_, _) => const OnboardingScreen()),
  GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
  GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
  GoRoute(path: Routes.resetPassword, builder: (_, _) => const ResetPasswordScreen()),
  GoRoute(path: Routes.deleteAccount, builder: (_, _) => const DeleteAccountScreen()),
];
