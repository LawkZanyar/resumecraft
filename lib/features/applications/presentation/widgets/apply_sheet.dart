import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../resume/presentation/viewmodels/resume_list_view_model.dart';
import '../viewmodels/apply_view_model.dart';

/// Bottom sheet: choose one of your resumes and apply in the app.
Future<void> showApplySheet(BuildContext context, Job job) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ApplySheet(job: job),
);

class _ApplySheet extends ConsumerStatefulWidget {
  const _ApplySheet({required this.job});

  final Job job;

  @override
  ConsumerState<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends ConsumerState<_ApplySheet> {
  String? _resumeId;

  Future<void> _send(List<Resume> resumes) async {
    final resume = resumes.where((r) => r.resumeId == _resumeId).firstOrNull;
    if (resume == null) return;
    final app = await ref.read(applyViewModelProvider.notifier).apply(widget.job, resume);
    if (!mounted || app == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Application sent to ${widget.job.company}'),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => router.go(Routes.applicationDetails(app.applicationId)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resumes = ref.watch(userResumesProvider);
    final busy = ref.watch(applyViewModelProvider).isLoading;
    ref.listen(applyViewModelProvider, (_, next) {
      if (next is AsyncError) {
        showAppSnackBar(context, ErrorView.messageFor(next.error), error: true);
      }
    });
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: AsyncValueView<List<Resume>>(
          value: resumes,
          data: (list) {
            if (list.isEmpty) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Create a resume first, then apply with it.'),
                  AppSpacing.gapMd,
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push(Routes.resumeNew);
                    },
                    child: const Text('Create resume'),
                  ),
                ],
              );
            }
            _resumeId ??= list.first.resumeId;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Apply to ${widget.job.title}', style: text.titleMedium),
                Text(
                  '${widget.job.company} receives a copy of the resume you choose.',
                  style: text.bodySmall,
                ),
                AppSpacing.gapMd,
                Flexible(
                  child: RadioGroup<String>(
                    groupValue: _resumeId,
                    onChanged: (v) => setState(() => _resumeId = v),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final r in list)
                          RadioListTile<String>(
                            key: Key('apply_resume_${r.resumeId}'),
                            value: r.resumeId,
                            title: Text(r.title),
                            subtitle: Text(r.personalInformation.jobTitle),
                          ),
                      ],
                    ),
                  ),
                ),
                AppSpacing.gapMd,
                PrimaryButton(
                  key: const Key('apply_send'),
                  label: 'Send application',
                  icon: Icons.send_rounded,
                  loading: busy,
                  onPressed: () => _send(list),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
