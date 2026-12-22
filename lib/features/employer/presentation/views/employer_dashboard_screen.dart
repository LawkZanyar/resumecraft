import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../applications/presentation/widgets/application_widgets.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';
import '../widgets/recent_chats.dart';

/// Employer home: open jobs, new applicants, applicants by status and the
/// latest activity.
class EmployerDashboardScreen extends ConsumerWidget {
  const EmployerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(employerDashboardViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: AsyncValueView(
        value: state,
        onRetry: () => ref.read(employerDashboardViewModelProvider.notifier).refresh(),
        data: (d) => RefreshIndicator(
          onRefresh: () async => ref.read(employerDashboardViewModelProvider.notifier).refresh(),
          child: ListView(
            padding: AppSpacing.page,
            children: [
              Text(
                d.companyName.isEmpty ? 'Welcome' : d.companyName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('Your hiring at a glance', style: Theme.of(context).textTheme.bodyMedium),
              AppSpacing.gapLg,
              _StatsGrid(dashboard: d),
              SectionHeader(
                'Applicants by status',
                action: TextButton.icon(
                  key: const Key('open_employer_analytics'),
                  onPressed: () => context.push(Routes.employerAnalytics),
                  icon: const Icon(Icons.insights_rounded, size: 18),
                  label: const Text('Analytics'),
                ),
              ),
              AppCard(
                child: Column(
                  children: [
                    for (final e in d.byStatus.entries)
                      _StatusBar(status: e.key, count: e.value, total: d.applicants),
                  ],
                ),
              ),
              SectionHeader(
                'Recent applicants',
                action: TextButton(
                  onPressed: () => context.go(Routes.applicants),
                  child: const Text('See all'),
                ),
              ),
              if (d.recent.isEmpty)
                const AppCard(
                  child: Text('No applicants yet. They appear here when someone applies.'),
                )
              else
                for (final a in d.recent)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ApplicantTile(
                      application: a,
                      onTap: () => context.push(Routes.applicantDetails(a.applicationId)),
                    ),
                  ),
              SectionHeader(
                'Recent messages',
                action: TextButton(
                  onPressed: () => context.go(Routes.messages),
                  child: const Text('All'),
                ),
              ),
              const RecentChats(),
              AppSpacing.gapLg,
              FilledButton.icon(
                key: const Key('dashboard_post_job'),
                onPressed: () => context.push(Routes.jobPostNew),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Post a new job'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.dashboard});

  final EmployerDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final d = dashboard;
    final tiles = [
      StatTile(icon: Icons.work_outline_rounded, label: 'Open jobs', value: '${d.openJobs}'),
      StatTile(
        icon: Icons.fiber_new_outlined,
        label: 'New applicants (7 days)',
        value: '${d.newApplicants}',
      ),
      StatTile(
        icon: Icons.people_outline_rounded,
        label: 'All applicants',
        value: '${d.applicants}',
      ),
      StatTile(icon: Icons.lock_outline_rounded, label: 'Closed jobs', value: '${d.closedJobs}'),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = c.maxWidth > 560 ? 4 : 2;
        final width = (c.maxWidth - AppSpacing.md * (perRow - 1)) / perRow;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.status, required this.count, required this.total});

  final ApplicationStatus status;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(status.employerLabel)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 10,
                color: statusColor(status),
                backgroundColor: statusColor(status).withValues(alpha: 0.12),
              ),
            ),
          ),
          SizedBox(width: 32, child: Text('$count', textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
