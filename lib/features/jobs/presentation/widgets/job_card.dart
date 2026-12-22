import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../viewmodels/job_details_view_model.dart';

/// Shows where a job came from: "Sample" or the live API name.
class JobSourceLabel extends StatelessWidget {
  const JobSourceLabel({super.key, required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) => job.isSample
      ? const SampleBadge()
      : job.isEmployerPost
      ? Pill(
          text: JobSource.employer.label,
          color: Theme.of(context).colorScheme.primary,
          icon: Icons.storefront_outlined,
        )
      : Pill(
          text: 'via ${job.source.label}',
          color: Theme.of(context).colorScheme.secondary,
          icon: Icons.public_rounded,
        );
}

class JobCard extends ConsumerWidget {
  const JobCard({super.key, required this.job, this.distanceKm, this.trailing});

  final Job job;
  final double? distanceKm;
  final Widget? trailing;

  /// Long-press menu: open, save or unsave, add to the tracker.
  Future<void> _actions(BuildContext context, WidgetRef ref) async {
    HapticFeedback.mediumImpact().ignore();
    final saved = ref.read(isJobSavedProvider(job.jobId));
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(title: Text(job.title), subtitle: Text(job.company)),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Open'),
                onTap: () => Navigator.pop(sheet, 'open'),
              ),
              ListTile(
                key: const Key('job_sheet_save'),
                leading: Icon(saved ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined),
                title: Text(saved ? 'Remove from saved' : 'Save'),
                onTap: () => Navigator.pop(sheet, 'save'),
              ),
              ListTile(
                key: const Key('job_sheet_track'),
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('Add to application tracker'),
                onTap: () => Navigator.pop(sheet, 'track'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    final vm = ref.read(jobDetailsViewModelProvider.notifier);
    switch (choice) {
      case 'open':
        await context.push(Routes.jobDetails(job.jobId));
      case 'save':
        final r = await vm.toggleSave(job);
        if (context.mounted) {
          showAppSnackBar(
            context,
            !r.isOk ? 'Could not save the job' : (saved ? 'Removed from saved' : 'Job saved'),
          );
        }
      case 'track':
        final r = await vm.track(job);
        if (context.mounted) {
          showAppSnackBar(context, r.isOk ? 'Added to the tracker' : 'Could not add the job');
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: () => context.push(Routes.jobDetails(job.jobId)),
      onLongPress: () => _actions(context, ref),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: scheme.secondaryContainer,
            child: Text(
              Formatters.initials(job.company),
              style: TextStyle(color: scheme.secondary, fontWeight: FontWeight.w700),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(job.title, style: text.titleSmall),
                Text(job.company, style: text.bodyMedium),
                AppSpacing.gapXs,
                Text(
                  [
                    job.location,
                    if (distanceKm != null) Formatters.distanceKm(distanceKm!),
                    if (job.employmentType.isNotEmpty) job.employmentType,
                  ].join(' · '),
                  style: text.bodySmall,
                ),
                AppSpacing.gapSm,
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    JobSourceLabel(job: job),
                    if (job.category.isNotEmpty)
                      Pill(text: job.category, color: scheme.onSurfaceVariant),
                  ],
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
