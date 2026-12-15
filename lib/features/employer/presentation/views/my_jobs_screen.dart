import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/sprint_label.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';

/// The employer's job posts. Creating and editing posts is Sprint 2.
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
            const SprintLockedButton(sprint: 2, label: 'Post a new job', icon: Icons.add_rounded),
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
                  child: JobPostCard(job: job, applicants: count),
                ),
          ],
        ),
      ),
    );
  }
}
