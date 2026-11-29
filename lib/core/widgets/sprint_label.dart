import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'labels.dart';
import 'state_views.dart';

/// "Available in Sprint N" label for controls that a later sprint finishes.
/// Every use is removed by the end of Sprint 4.
class SprintLabel extends StatelessWidget {
  const SprintLabel(this.sprint, {super.key});

  final int sprint;

  @override
  Widget build(BuildContext context) => Pill(
    text: 'Available in Sprint $sprint',
    color: AppColors.secondary,
    icon: Icons.schedule_rounded,
  );
}

/// A visibly labeled list tile that explains why it is not active yet, so no
/// button silently does nothing.
class SprintLockedTile extends StatelessWidget {
  const SprintLockedTile({
    super.key,
    required this.sprint,
    required this.title,
    required this.icon,
    this.subtitle,
  });

  final int sprint;
  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: SprintLabel(sprint),
    onTap: () => showAppSnackBar(context, '$title is available in Sprint $sprint.'),
  );
}

/// A full-width button that is shown but not active yet, with its label.
class SprintLockedButton extends StatelessWidget {
  const SprintLockedButton({
    super.key,
    required this.sprint,
    required this.label,
    required this.icon,
  });

  final int sprint;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: () => showAppSnackBar(context, '$label is available in Sprint $sprint.'),
        icon: Icon(icon),
        label: Text(label),
      ),
      const SizedBox(height: 4),
      Center(child: SprintLabel(sprint)),
    ],
  );
}

/// Placeholder for a whole tab or screen that a later sprint builds.
class SprintPlaceholderScreen extends StatelessWidget {
  const SprintPlaceholderScreen({
    super.key,
    required this.title,
    required this.sprint,
    required this.icon,
    this.message,
  });

  final String title;
  final int sprint;
  final IconData icon;
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: EmptyView(
      icon: icon,
      title: '$title is coming',
      message: message ?? 'This part of the app is built in Sprint $sprint.',
      action: SprintLabel(sprint),
    ),
  );
}
