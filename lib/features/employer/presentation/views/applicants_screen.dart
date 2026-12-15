import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/sprint_label.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';

/// Everyone who applied to the employer's jobs, filterable by job.
/// Reviewing an applicant and changing the status is Sprint 2.
class ApplicantsScreen extends ConsumerWidget {
  const ApplicantsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(applicantsViewModelProvider);
    final posts = ref.watch(employerPostsProvider).value ?? const [];
    final filter = ref.watch(applicantsFilterProvider);
    final choices = <(String?, String)>[
      (null, 'All jobs'),
      for (final j in posts) (j.jobId, j.title),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Applicants')),
      body: Column(
        children: [
          if (posts.isNotEmpty)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                children: [
                  for (final (id, label) in choices)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm, top: AppSpacing.sm),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: filter == id,
                        onSelected: (_) => ref.read(applicantsFilterProvider.notifier).select(id),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: AsyncValueView(
              value: state,
              onRetry: () => ref.read(applicantsViewModelProvider.notifier).refresh(),
              data: (apps) => apps.isEmpty
                  ? const EmptyView(
                      icon: Icons.people_outline_rounded,
                      title: 'No applicants yet',
                      message: 'When job seekers apply in the app, they appear here.',
                    )
                  : ListView(
                      padding: AppSpacing.page,
                      children: [
                        const Center(child: SprintLabel(2)),
                        AppSpacing.gapSm,
                        Text(
                          'Opening an applicant and changing the status is built in Sprint 2.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        AppSpacing.gapMd,
                        for (final a in apps)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: ApplicantTile(application: a),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
