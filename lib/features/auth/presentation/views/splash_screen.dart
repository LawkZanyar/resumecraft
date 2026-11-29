import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/config/app_config.dart';
import '../viewmodels/session_view_model.dart';
import '../widgets/auth_scaffold.dart';

/// Shows the brand while the session and the account's role are restored,
/// then opens onboarding, sign-in, or the role's home.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _navigated = false;

  void _go(String? target) {
    if (_navigated || target == null) return;
    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    _go(ref.watch(splashDestinationProvider));
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 84),
            AppSpacing.gapLg,
            Text(
              AppConfig.appName,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: scheme.onPrimary),
            ),
            AppSpacing.gapSm,
            Text(
              'Your AI career assistant',
              style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.75)),
            ),
          ],
        ),
      ),
    );
  }
}
