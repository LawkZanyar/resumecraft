import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../features/offline/presentation/widgets/offline_banner.dart';
import '../features/push/presentation/widgets/push_banner_host.dart';
import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode_controller.dart';

class ResumeCraftApp extends ConsumerWidget {
  const ResumeCraftApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      // Above every screen: the offline banner, and push notifications (set up
      // while signed in; foreground messages show as a banner).
      builder: (context, child) =>
          PushBannerHost(child: OfflineBanner(child: child ?? const SizedBox.shrink())),
    );
  }
}
