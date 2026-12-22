import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';

/// Create / scan / templates shortcuts at the top of My Resumes.
class ResumeEntryActions extends StatelessWidget {
  const ResumeEntryActions({super.key});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Action(
              icon: Icons.note_add_outlined,
              label: 'Create',
              onTap: () => context.push(Routes.resumeNew),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: _Action(
              icon: Icons.document_scanner_outlined,
              label: 'Scan paper resume',
              onTap: () => context.push(Routes.scanner),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: _Action(
              icon: Icons.dashboard_customize_outlined,
              label: 'Templates',
              onTap: () => context.push(Routes.templates),
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: scheme.secondary),
          AppSpacing.gapSm,
          Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}
