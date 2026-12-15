import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/sprint_label.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/profile_view_models.dart';
import '../widgets/profile_avatar.dart';

/// Profile tab for both roles: account details, settings, privacy, sign-out.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    await ref.read(profileViewModelProvider.notifier).signOut();
    if (context.mounted) context.go(Routes.login);
  }

  ListTile _link(BuildContext context, IconData icon, String title, String route, {String? sub}) =>
      ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: sub == null ? null : Text(sub),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(route),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileViewModelProvider);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: AsyncValueView(
        value: profile,
        onRetry: () => ref.read(profileViewModelProvider.notifier).retry(),
        data: (p) {
          final employer = p?.isEmployer ?? false;
          return ListView(
            padding: AppSpacing.page,
            children: [
              AppCard(
                key: const Key('profile_header'),
                onTap: () => context.push(Routes.editProfile),
                child: Row(
                  children: [
                    ProfileAvatar(name: p?.fullName ?? '', image: p?.profileImage, radius: 32),
                    AppSpacing.gapLg,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (p?.fullName.isNotEmpty ?? false) ? p!.fullName : 'Your name',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(p?.email ?? '', style: Theme.of(context).textTheme.bodySmall),
                          if (p?.location != null)
                            Text(p!.location!, style: Theme.of(context).textTheme.bodySmall),
                          AppSpacing.gapXs,
                          Pill(
                            text: (p?.role ?? UserRole.seeker).label,
                            color: scheme.primary,
                            icon: employer
                                ? Icons.business_center_outlined
                                : Icons.person_search_outlined,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_outlined),
                  ],
                ),
              ),
              if (employer) ...[
                const SectionHeader('Company'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: _link(
                    context,
                    Icons.apartment_rounded,
                    'Company details',
                    Routes.companyProfile,
                    sub: p!.companyName.isEmpty ? 'Add your company name' : p.companyName,
                  ),
                ),
              ],
              const SectionHeader('Security'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _link(context, Icons.lock_outline_rounded, 'Secure vault', Routes.vault),
                    const SprintLockedTile(
                      sprint: 3,
                      title: 'Biometric settings',
                      icon: Icons.fingerprint_rounded,
                    ),
                  ],
                ),
              ),
              const SectionHeader('Preferences'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _link(
                      context,
                      Icons.palette_outlined,
                      'Appearance',
                      Routes.settings,
                      sub: 'Light, dark or system theme',
                    ),
                    _link(
                      context,
                      Icons.notifications_outlined,
                      'Notifications',
                      Routes.notificationSettings,
                    ),
                  ],
                ),
              ),
              const SectionHeader('Privacy'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (!employer)
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: const Text('AI data consent'),
                        subtitle: Text(
                          p?.aiConsentAt == null
                              ? 'Not given. You will be asked before any AI feature runs.'
                              : 'Given on ${Formatters.date(p!.aiConsentAt)}',
                        ),
                        trailing: p?.aiConsentAt == null
                            ? null
                            : TextButton(
                                onPressed: () =>
                                    ref.read(profileViewModelProvider.notifier).withdrawAiConsent(),
                                child: const Text('Withdraw'),
                              ),
                      ),
                    ListTile(
                      key: const Key('delete_account_tile'),
                      leading: const Icon(Icons.delete_forever_outlined, color: AppColors.error),
                      title: const Text('Delete account and data'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(Routes.deleteAccount),
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXl,
              OutlinedButton.icon(
                key: const Key('sign_out'),
                onPressed: () => _signOut(context, ref),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ],
          );
        },
      ),
    );
  }
}
