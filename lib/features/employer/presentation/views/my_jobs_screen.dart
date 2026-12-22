import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/swipe_to_delete.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/employer_view_models.dart';
import '../widgets/employer_widgets.dart';

/// The employer's job posts, live, with applicant counts.
class MyJobsScreen extends ConsumerWidget {
  const MyJobsScreen({super.key});

  /// Long-press menu of one post: edit, close or reopen, delete (with Undo).
  Future<void> _actions(BuildContext context, WidgetRef ref, Job job) async {
    HapticFeedback.mediumImpact().ignore();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(title: Text(job.title), subtitle: const Text('Job post actions')),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () => Navigator.pop(sheet, 'edit'),
              ),
              ListTile(
                key: const Key('post_sheet_toggle'),
                leading: Icon(job.isOpen ? Icons.lock_outline_rounded : Icons.lock_open_rounded),
                title: Text(job.isOpen ? 'Close the post' : 'Reopen the post'),
                onTap: () => Navigator.pop(sheet, 'toggle'),
              ),
              ListTile(
                key: const Key('post_sheet_delete'),
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete'),
                onTap: () => Navigator.pop(sheet, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    final vm = ref.read(myJobsViewModelProvider.notifier);
    switch (choice) {
      case 'edit':
        await context.push(Routes.jobPostEdit(job.jobId));
      case 'toggle':
        final r = await vm.setOpen(job, !job.isOpen);
        if (context.mounted && !r.isOk) {
          showAppSnackBar(context, 'Could not change the post.', error: true);
        }
      case 'delete':
        await deleteWithUndo(
          context,
          ref,
          scope: MyJobsViewModel.scope,
          id: job.jobId,
          message: '"${job.title}" deleted',
          delete: () => vm.delete(job.jobId),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(myJobsViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Jobs')),
      body: AsyncValueView(
        value: state,
        onRetry: () => ref.read(myJobsViewModelProvider.notifier).refresh(),
        data: (posts) => RefreshIndicator(
          onRefresh: () => ref.read(myJobsViewModelProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                    child: SwipeToDelete(
                      scope: MyJobsViewModel.scope,
                      id: job.jobId,
                      message: '"${job.title}" deleted',
                      delete: () => ref.read(myJobsViewModelProvider.notifier).delete(job.jobId),
                      child: JobPostCard(
                        job: job,
                        applicants: count,
                        onTap: () => context.push(Routes.jobPostDetails(job.jobId)),
                        onLongPress: () => _actions(context, ref, job),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
