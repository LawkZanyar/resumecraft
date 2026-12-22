import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../viewmodels/push_view_model.dart';

/// Wraps the whole app: keeps push notifications set up while someone is
/// signed in, and shows a message that arrives while the app is open as a
/// banner at the top (Open / close).
class PushBannerHost extends ConsumerWidget {
  const PushBannerHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banner = ref.watch(pushViewModelProvider.select((s) => s.banner));
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        child,
        if (banner != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Material(
                  key: const Key('push_banner'),
                  elevation: 6,
                  borderRadius: BorderRadius.circular(16),
                  color: scheme.inverseSurface,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => ref.read(pushViewModelProvider.notifier).open(banner),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                      child: Row(
                        children: [
                          Icon(Icons.notifications_active_outlined, color: scheme.onInverseSurface),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  banner.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onInverseSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (banner.body.isNotEmpty)
                                  Text(
                                    banner.body,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: scheme.onInverseSurface),
                                  ),
                              ],
                            ),
                          ),
                          // No tooltip: the banner sits above the navigator, where
                          // there is no overlay to show one. The label keeps it
                          // accessible.
                          Semantics(
                            label: 'Dismiss',
                            button: true,
                            child: IconButton(
                              key: const Key('push_banner_dismiss'),
                              onPressed: () =>
                                  ref.read(pushViewModelProvider.notifier).dismissBanner(),
                              icon: Icon(Icons.close_rounded, color: scheme.onInverseSurface),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
