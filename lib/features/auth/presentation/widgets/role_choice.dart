import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/domain/domain.dart';

/// Two large cards to choose the account type at registration.
class RoleChoice extends StatelessWidget {
  const RoleChoice({super.key, required this.value, required this.onChanged});

  final UserRole? value;
  final ValueChanged<UserRole> onChanged;

  static const _details = {
    UserRole.seeker: (
      Icons.person_search_outlined,
      'I am looking for a job',
      'Build resumes, get AI help, apply and chat with employers.',
    ),
    UserRole.employer: (
      Icons.business_center_outlined,
      'I am hiring',
      'Post jobs, review applicants and chat with them.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    // IntrinsicHeight gives both cards the height of the taller one.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final role in UserRole.values) ...[
            if (role != UserRole.values.first) AppSpacing.gapMd,
            Expanded(child: _card(context, role)),
          ],
        ],
      ),
    );
  }

  Widget _card(BuildContext context, UserRole role) {
    final scheme = Theme.of(context).colorScheme;
    final selected = value == role;
    final (icon, title, text) = _details[role]!;
    return Semantics(
      selected: selected,
      button: true,
      label: '${role.label}: $title',
      child: InkWell(
        key: Key('role_${role.name}'),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: () => onChanged(role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            color: selected ? scheme.primaryContainer : scheme.surfaceContainerHighest,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: selected ? scheme.primary : scheme.onSurfaceVariant),
                  const Spacer(),
                  if (selected) Icon(Icons.check_circle, color: scheme.primary, size: 20),
                ],
              ),
              AppSpacing.gapSm,
              Text(role.label, style: Theme.of(context).textTheme.titleSmall),
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              AppSpacing.gapXs,
              Text(text, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
