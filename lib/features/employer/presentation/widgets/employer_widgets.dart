import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/labels.dart';
import '../../../../shared/domain/domain.dart';
import '../../../applications/presentation/widgets/application_widgets.dart';

/// Status chip with the employer's wording (Applied, Reviewing, Interview,
/// Offer, Rejected).
class EmployerStatusPill extends StatelessWidget {
  const EmployerStatusPill(this.status, {super.key});

  final ApplicationStatus status;

  @override
  Widget build(BuildContext context) =>
      Pill(text: status.employerLabel, color: statusColor(status));
}

/// A job post in the employer's list.
class JobPostCard extends StatelessWidget {
  const JobPostCard({
    super.key,
    required this.job,
    required this.applicants,
    this.onTap,
    this.onLongPress,
  });

  final Job job;
  final int applicants;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(job.title, style: text.titleMedium)),
              Pill(
                text: job.status.label,
                color: job.isOpen ? scheme.primary : scheme.outline,
                icon: job.isOpen ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
              ),
            ],
          ),
          AppSpacing.gapXs,
          Text('${job.location} · ${job.employmentType}', style: text.bodySmall),
          AppSpacing.gapSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill(
                text: '$applicants applicant${applicants == 1 ? '' : 's'}',
                color: scheme.secondary,
                icon: Icons.people_outline_rounded,
              ),
              if (job.postedAt != null)
                Text('Posted ${Formatters.relative(job.postedAt!)}', style: text.bodySmall),
              if (job.isSample) const SampleBadge(),
            ],
          ),
        ],
      ),
    );
  }
}

/// One applicant in the employer's list.
class ApplicantTile extends StatelessWidget {
  const ApplicantTile({
    super.key,
    required this.application,
    this.onTap,
    this.trailing,
    this.below,
  });

  final JobApplication application;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Extra content under the name, for example matched skills.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final a = application;
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(child: Text(Formatters.initials(a.seekerName))),
          AppSpacing.gapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.seekerName.isEmpty ? 'Applicant' : a.seekerName, style: text.titleSmall),
                Text(a.jobSnapshot.title, style: text.bodySmall),
                Text('Applied ${Formatters.relative(a.createdAt)}', style: text.bodySmall),
                if (below != null) ...[AppSpacing.gapXs, below!],
              ],
            ),
          ),
          trailing ?? EmployerStatusPill(a.status),
        ],
      ),
    );
  }
}
