import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';

/// The employer's job posts, live, with applicant counts.
class MyJobsScreen extends ConsumerWidget {
  const MyJobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myJobsViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Jobs')),
      body: AsyncValueView(
        value: state,
        onRetry: () => ref.read(myJobsViewModelProvider.notifier).refresh(),
        data: (posts) => ListView(
          padding: AppSpacing.page,
          children: [
            FilledButton.icon(
              key: const Key('post_new_job'),
              onPressed: () => context.push(Routes.jobPostNew),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Post a new job'),
            ),
            AppSpacing.gapLg,
            if (posts.isEmpty)
              const EmptyView(
                icon: Icons.work_outline_rounded,
                title: 'No job posts yet',
                message: 'Your posts will be listed here.',
              )
            else
              for (final (job, count) in posts)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: JobPostCard(
                    job: job,
                    applicants: count,
                    onTap: () => context.push(Routes.jobPostDetails(job.jobId)),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
