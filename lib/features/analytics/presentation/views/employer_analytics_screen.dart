import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/analytics.dart';
import '../viewmodels/analytics_view_models.dart';
import '../widgets/charts.dart';

/// Employer analytics: applicants per job, the hiring funnel, new applicants
/// per week and how fast the employer answers.
class EmployerAnalyticsScreen extends ConsumerWidget {
  const EmployerAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hiring analytics')),
      body: AsyncValueView<EmployerAnalytics>(
        value: ref.watch(employerAnalyticsViewModelProvider),
        data: (a) => MaxWidth(
          child: ListView(
            padding: AppSpacing.page,
            children: [
              AppCard(child: TrendSummary(lines: a.summary)),
              const SectionHeader('Hiring funnel'),
              AppCard(
                child: HorizontalBars(
                  items: [
                    for (final (i, s) in a.funnel.indexed)
                      (
                        s.label,
                        s.count,
                        [
                          scheme.secondary,
                          AppColors.warning,
                          const Color(0xFF7A4CD9),
                          AppColors.success,
                        ][i],
                      ),
                  ],
                ),
              ),
              const SectionHeader('Applicants per job'),
              AppCard(
                child: a.perJob.isEmpty
                    ? const Text('Post a job to see its applicants here.')
                    : HorizontalBars(
                        items: [for (final (title, n) in a.perJob) (title, n, scheme.primary)],
                      ),
              ),
              const SectionHeader('New applicants per week'),
              AppCard(
                child: WeeklyChart(weeks: a.weekly, label: 'new applicants per week'),
              ),
              const SectionHeader('Time to first response'),
              AppCard(
                child: Text(
                  a.averageDaysToResponse == null
                      ? 'You have not answered an applicant yet.'
                      : '${a.averageDaysToResponse!.toStringAsFixed(1)} days on average '
                            'between applying and your first status change.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
