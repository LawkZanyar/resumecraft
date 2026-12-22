import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../domain/geo.dart';
import '../viewmodels/job_details_view_model.dart';
import 'job_location_screen.dart';
import '../widgets/in_app_apply_card.dart';
import '../widgets/job_card.dart';

/// Job details, company information and the application link.
class JobDetailsScreen extends ConsumerWidget {
  const JobDetailsScreen({super.key, required this.jobId});

  final String jobId;

  Future<void> _toggleSave(BuildContext context, WidgetRef ref, Job job) async {
    final r = await ref.read(jobDetailsViewModelProvider.notifier).toggleSave(job);
    if (context.mounted && !r.isOk) {
      showAppSnackBar(context, 'Could not update saved jobs.', error: true);
    }
  }

  /// Opens the listing in the browser (HTTPS links only).
  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    final ok =
        uri != null &&
        uri.scheme == 'https' &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showAppSnackBar(context, 'Could not open the link. Use "Copy link" instead.', error: true);
    }
  }

  Future<void> _track(BuildContext context, WidgetRef ref, Job job) async {
    final r = await ref.read(jobDetailsViewModelProvider.notifier).track(job);
    if (!context.mounted) return;
    r.when(
      ok: (a) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Added to your tracker'),
          action: SnackBarAction(
            label: 'Open',
            // `go`, not `push`: the snack bar can still show over a full-screen page.
            onPressed: () => context.go(Routes.applicationDetails(a.applicationId)),
          ),
        ),
      ),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(jobByIdProvider(jobId));
    final saved = ref.watch(isJobSavedProvider(jobId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Job details'),
        actions: [
          if (job.value case final j?)
            IconButton(
              key: const Key('save_job'),
              tooltip: saved ? 'Remove from saved' : 'Save job',
              icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded),
              onPressed: () => _toggleSave(context, ref, j),
            ),
        ],
      ),
      body: AsyncValueView<Job>(
        value: job,
        onRetry: () => ref.invalidate(jobByIdProvider(jobId)),
        data: (j) {
          final text = Theme.of(context).textTheme;
          return ListView(
            padding: AppSpacing.page,
            children: [
              Text(j.title, style: text.headlineSmall),
              AppSpacing.gapXs,
              Text(j.company, style: text.titleMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  JobSourceLabel(job: j),
                  Text(j.location, style: text.bodyMedium),
                  if (j.hasPosition)
                    TextButton.icon(
                      key: const Key('job_show_map'),
                      onPressed: () =>
                          showJobLocation(context, GeoPoint(j.latitude!, j.longitude!), j.title),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: const Text('Map'),
                    ),
                  if (j.employmentType.isNotEmpty)
                    Text('· ${j.employmentType}', style: text.bodyMedium),
                ],
              ),
              if (j.salaryText != null) ...[
                AppSpacing.gapSm,
                Text(j.salaryText!, style: text.titleSmall),
              ],
              if (j.postedAt != null)
                Text('Posted ${Formatters.date(j.postedAt)}', style: text.bodySmall),
              const SectionHeader('About the role'),
              Text(j.description.isEmpty ? 'No description provided.' : j.description),
              if (j.requirements.isNotEmpty) ...[
                SectionHeader(j.isEmployerPost ? 'Required skills' : 'Requirements'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final r in j.requirements) Chip(label: Text(r))],
                ),
              ],
              if (j.niceToHave.isNotEmpty) ...[
                const SectionHeader('Nice to have'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final r in j.niceToHave) Chip(label: Text(r))],
                ),
              ],
              if (j.isEmployerPost) ...[
                const SectionHeader('Apply in the app'),
                InAppApplyCard(job: j),
              ],
              const SectionHeader('Company'),
              AppCard(
                child: Text(
                  j.isSample
                      ? '${j.company} is a fictional company in the sample data.'
                      : j.isEmployerPost
                      ? 'Posted in ResumeCraft by ${j.company}.'
                      : 'Listed by ${j.company}. Company details come from the job listing.',
                ),
              ),
              AppSpacing.gapXl,
              FilledButton.tonalIcon(
                key: const Key('open_compatibility'),
                onPressed: () => context.push(Routes.compatibility(j.jobId)),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Check compatibility with my resume'),
              ),
              AppSpacing.gapMd,
              OutlinedButton.icon(
                key: const Key('add_to_tracker'),
                onPressed: () => _track(context, ref, j),
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text('Add to application tracker'),
              ),
              if (!j.isEmployerPost) ...[
                AppSpacing.gapMd,
                FilledButton.icon(
                  key: const Key('open_application_link'),
                  onPressed: j.applicationUrl.isEmpty
                      ? null
                      : () => _openLink(context, j.applicationUrl),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(
                    j.isSample ? 'Open sample application page' : 'Apply on the employer site',
                  ),
                ),
                TextButton.icon(
                  onPressed: j.applicationUrl.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: j.applicationUrl));
                          if (context.mounted) showAppSnackBar(context, 'Link copied');
                        },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy link'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
