import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../analytics/presentation/viewmodels/analytics_view_models.dart';
import '../../../analytics/presentation/widgets/charts.dart';
import '../viewmodels/tracker_view_model.dart';
import '../widgets/application_widgets.dart';

/// Application statistics with charts (status breakdown, applications per
/// week, response rate, days to the first answer), trends and upcoming events.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(applicationStatsProvider);
    final charts = ref.watch(seekerAnalyticsViewModelProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Application statistics')),
      body: AsyncValueView<ApplicationStats>(
        value: stats,
        data: (s) => ListView(
          padding: AppSpacing.page,
          children: [
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.work_outline_rounded,
                    label: 'Total',
                    value: '${s.total}',
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: StatTile(
                    icon: Icons.pending_actions_rounded,
                    label: 'Active',
                    value: '${s.active}',
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: StatTile(
                    icon: Icons.trending_up_rounded,
                    label: 'Interview rate',
                    value: '${s.interviewRate}%',
                  ),
                ),
              ],
            ),
            if (charts != null) ...[
              AppSpacing.gapMd,
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.mark_email_read_outlined,
                      label: 'Response rate',
                      value: '${charts.responseRate}%',
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: StatTile(
                      icon: Icons.timer_outlined,
                      label: 'Days to first answer',
                      value: charts.averageDaysToResponse == null
                          ? '—'
                          : charts.averageDaysToResponse!.toStringAsFixed(1),
                    ),
                  ),
                ],
              ),
              const SectionHeader('Trends'),
              AppCard(child: TrendSummary(lines: charts.summary)),
              const SectionHeader('Applications per week'),
              AppCard(
                child: WeeklyChart(weeks: charts.weekly, label: 'applications sent per week'),
              ),
            ],
            const SectionHeader('By status'),
            if (s.total > 0)
              AppCard(
                child: ShareRing(
                  items: [
                    for (final st in ApplicationStatus.values)
                      (st.label, s.count(st), statusColor(st)),
                  ],
                ),
              ),
            AppSpacing.gapSm,
            AppCard(
              child: Column(
                children: [
                  for (final st in ApplicationStatus.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(width: 140, child: StatusPill(st)),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: s.total == 0 ? 0 : s.count(st) / s.total,
                                minHeight: 10,
                                color: statusColor(st),
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerHighest,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 32,
                            child: Text('${s.count(st)}', textAlign: TextAlign.end),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SectionHeader('Upcoming interviews and deadlines'),
            if (s.upcoming.isEmpty)
              const EmptyView(icon: Icons.event_busy_outlined, title: 'Nothing scheduled')
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [for (final e in s.upcoming) UpcomingEventTile(event: e)]),
              ),
          ],
        ),
      ),
    );
  }
}
