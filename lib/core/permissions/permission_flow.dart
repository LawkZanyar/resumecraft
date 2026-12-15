import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_spacing.dart';
import 'permission_service.dart';

/// Shared permission flow (Task 3.1):
/// 1. If already granted, continue.
/// 2. Explain why the permission is needed, then ask the system.
/// 3. If it is blocked, explain how to enable it in Settings.
/// Returns true only when the permission is granted. A false result must
/// leave the app usable (every caller offers an alternative).
Future<bool> ensurePermission(BuildContext context, WidgetRef ref, AppPermission permission) async {
  final service = ref.read(permissionServiceProvider);
  final current = await service.status(permission);
  if (current == PermissionStatus.granted) return true;
  if (!context.mounted) return false;

  if (current == PermissionStatus.denied) {
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => PermissionExplanation(
        permission: permission,
        primaryLabel: 'Continue',
        onPrimary: () => Navigator.pop(c, true),
        onSecondary: () => Navigator.pop(c, false),
      ),
    );
    if (proceed != true) return false;
    final result = await service.request(permission);
    if (result == PermissionStatus.granted) return true;
    if (result == PermissionStatus.denied || !context.mounted) return false;
  }

  if (!context.mounted) return false;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => PermissionExplanation(
      permission: permission,
      blocked: true,
      primaryLabel: 'Open settings',
      onPrimary: () {
        Navigator.pop(c);
        service.openSettings();
      },
      onSecondary: () => Navigator.pop(c),
    ),
  );
  return false;
}

/// Explanation shown before asking, or when the permission is blocked.
class PermissionExplanation extends StatelessWidget {
  const PermissionExplanation({
    super.key,
    required this.permission,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onSecondary,
    this.blocked = false,
  });

  final AppPermission permission;
  final bool blocked;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: scheme.secondaryContainer,
                child: Icon(permission.icon, color: scheme.secondary, size: 30),
              ),
              AppSpacing.gapLg,
              Text(
                blocked
                    ? '${permission.title} access is off'
                    : 'Allow ${permission.title.toLowerCase()} access?',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              AppSpacing.gapMd,
              Text(permission.rationale, textAlign: TextAlign.center),
              if (blocked) ...[
                AppSpacing.gapSm,
                Text(
                  'You can turn it on in Settings → Apps → ResumeCraft AI → Permissions. '
                  'Everything else keeps working without it.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              AppSpacing.gapXl,
              FilledButton(
                key: const Key('permission_primary'),
                onPressed: onPrimary,
                child: Text(primaryLabel),
              ),
              TextButton(onPressed: onSecondary, child: const Text('Not now')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Inline message shown in place of a feature when access was refused.
class PermissionDeniedView extends StatelessWidget {
  const PermissionDeniedView({
    super.key,
    required this.permission,
    required this.onRetry,
    this.alternative,
  });

  final AppPermission permission;
  final VoidCallback onRetry;

  /// What the user can do instead, e.g. "Choose a photo from the gallery".
  final Widget? alternative;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(permission.icon, size: 48, color: Theme.of(context).colorScheme.outline),
            AppSpacing.gapMd,
            Text(
              '${permission.title} access is needed for this',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            AppSpacing.gapSm,
            Text(permission.rationale, textAlign: TextAlign.center),
            AppSpacing.gapLg,
            OutlinedButton(onPressed: onRetry, child: const Text('Allow access')),
            if (alternative != null) ...[AppSpacing.gapSm, alternative!],
          ],
        ),
      ),
    );
  }
}
