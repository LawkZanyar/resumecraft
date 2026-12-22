import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../recommendations/presentation/viewmodels/recommendations_view_model.dart';
import '../../../recommendations/presentation/widgets/match_widgets.dart';
import '../viewmodels/job_post_view_models.dart';
import '../widgets/employer_widgets.dart';

/// One of the employer's posts: details, edit, close/reopen, delete, and the
/// people who applied.
class JobPostDetailsScreen extends ConsumerWidget {
  const JobPostDetailsScreen({super.key, required this.jobId});

  final String jobId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this job?'),
        content: const Text(
          'Job seekers will no longer see it. Applications already sent stay in their trackers.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final r = await ref.read(jobPostDetailsViewModelProvider(jobId).notifier).delete();
    if (!context.mounted) return;
    if (r.isOk) {
      showAppSnackBar(context, 'Job deleted');
      context.pop();
    } else {
      showAppSnackBar(context, r.failureOrNull!.message, error: true);
    }
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref, Job j) async {
    final r = await ref.read(jobPostDetailsViewModelProvider(jobId).notifier).setOpen(!j.isOpen);
    if (context.mounted) {
      showAppSnackBar(
        context,
        r.isOk ? (j.isOpen ? 'Job closed' : 'Job reopened') : r.failureOrNull!.message,
        error: !r.isOk,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = ref.watch(jobPostDetailsViewModelProvider(jobId));
    final applicants = watchPostApplicants(ref, jobId);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Job post'),
        actions: [
          if (post.value != null)
            IconButton(
              key: const Key('post_edit'),
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(Routes.jobPostEdit(jobId)),
            ),
        ],
      ),
      body: AsyncValueView<Job?>(
        value: post,
        data: (j) {
          if (j == null) {
            return const EmptyView(
              icon: Icons.work_off_outlined,
              title: 'This job no longer exists',
            );
          }
          return ListView(
            padding: AppSpacing.page,
            children: [
              Text(j.title, style: text.headlineSmall),
              AppSpacing.gapXs,
              Text('${j.company} · ${j.location} · ${j.employmentType}', style: text.bodyMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Pill(
                    text: j.status.label,
                    color: j.isOpen ? AppColors.success : AppColors.textSecondary,
                  ),
                  if (j.salaryText != null) Text(j.salaryText!, style: text.titleSmall),
                  if (j.postedAt != null)
                    Text('Posted ${Formatters.date(j.postedAt)}', style: text.bodySmall),
                  if (j.isSample) const SampleBadge(),
                ],
              ),
              const SectionHeader('Description'),
              Text(j.description),
              const SectionHeader('Required skills'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final s in j.requirements) Chip(label: Text(s))],
              ),
              if (j.niceToHave.isNotEmpty) ...[
                const SectionHeader('Nice to have'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final s in j.niceToHave) Chip(label: Text(s))],
                ),
              ],
              AppSpacing.gapLg,
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('post_toggle'),
                      onPressed: () => _toggle(context, ref, j),
                      icon: Icon(j.isOpen ? Icons.lock_outline_rounded : Icons.lock_open_rounded),
                      label: Text(j.isOpen ? 'Close job' : 'Reopen job'),
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: TextButton.icon(
                      key: const Key('post_delete'),
                      onPressed: () => _delete(context, ref),
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                      label: const Text('Delete'),
                    ),
                  ),
                ],
              ),
              SectionHeader('Applicants (${applicants.length})'),
              if (applicants.isEmpty)
                const AppCard(child: Text('Nobody has applied yet.'))
              else ...[
                Text(
                  'Best match first: the skills in the resume each person sent, compared with '
                  'this job (the same match score job seekers see).',
                  style: text.bodySmall,
                ),
                AppSpacing.gapSm,
                for (final (a, m) in rankApplicants(j, applicants))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ApplicantTile(
                      key: Key('ranked_${a.applicationId}'),
                      application: a,
                      onTap: () => context.push(Routes.applicantDetails(a.applicationId)),
                      below: SkillChips(matched: m.matched, missing: m.missing, max: 4),
                      trailing: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Pill(
                            text: '${m.score}%',
                            color: AppColors.scoreColor(m.score),
                            icon: Icons.auto_graph_rounded,
                          ),
                          AppSpacing.gapXs,
                          EmployerStatusPill(a.status),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
