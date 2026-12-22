import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../viewmodels/offline_view_model.dart';

/// Wraps the whole app: a strip at the top while the phone is offline (and
/// briefly while changes made offline are synced), above every screen.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(offlineViewModelProvider);
    if (status == NetworkStatus.online) return child;
    final scheme = Theme.of(context).colorScheme;
    final offline = status == NetworkStatus.offline;
    return Column(
      children: [
        Material(
          key: const Key('offline_banner'),
          color: offline ? scheme.inverseSurface : scheme.secondaryContainer,
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      offline ? Icons.cloud_off_rounded : Icons.cloud_sync_rounded,
                      size: 18,
                      color: offline ? scheme.onInverseSurface : scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        offline
                            ? "You're offline. Saved resumes and jobs still open; changes are sent "
                                  'when you are back online. AI and sign-in need a connection.'
                            : 'Back online. Sending your changes…',
                        style: TextStyle(
                          color: offline ? scheme.onInverseSurface : scheme.onSecondaryContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // The banner already covers the status bar.
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
        ),
      ],
    );
  }
}
