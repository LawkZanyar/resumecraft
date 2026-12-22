import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../chat/presentation/widgets/start_chat_button.dart';
import '../../../resume/presentation/templates/resume_document.dart';
import '../viewmodels/job_post_view_models.dart';
import '../widgets/employer_widgets.dart';

/// One applicant: the resume they sent (a snapshot taken when applying),
/// the status and the employer's notes. The job seeker's tracker updates live.
class ApplicantDetailsScreen extends ConsumerStatefulWidget {
  const ApplicantDetailsScreen({super.key, required this.applicationId, this.embedded = false});

  final String applicationId;

  /// Shown next to the applicants list (wide screens): no back button.
  final bool embedded;

  @override
  ConsumerState<ApplicantDetailsScreen> createState() => _ApplicantDetailsScreenState();
}

class _ApplicantDetailsScreenState extends ConsumerState<ApplicantDetailsScreen> {
  final _notes = TextEditingController();
  ApplicationStatus? _status;
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save(JobApplication a) async {
    setState(() => _saving = true);
    final r = await ref
        .read(applicantDetailsViewModelProvider(widget.applicationId).notifier)
        .update(status: _status ?? a.status, notes: _notes.text);
    if (!mounted) return;
    setState(() => _saving = false);
    showAppSnackBar(
      context,
      r.isOk ? 'Saved. The applicant sees the new status.' : r.failureOrNull!.message,
      error: !r.isOk,
    );
  }

  void _openResume(Resume resume) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          title: Text(resume.personalInformation.fullName),
        ),
        body: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4,
          child: SingleChildScrollView(
            padding: AppSpacing.page,
            child: FittedBox(child: ResumeDocument(resume: resume)),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(applicantDetailsViewModelProvider(widget.applicationId));
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: !widget.embedded, title: const Text('Applicant')),
      body: AsyncValueView<JobApplication?>(
        value: state,
        data: (a) {
          if (a == null) {
            return const EmptyView(icon: Icons.person_off_outlined, title: 'Application not found');
          }
          if (!_loaded) {
            _notes.text = a.employerNotes;
            _status = a.status;
            _loaded = true;
          }
          final snap = a.resumeSnapshot;
          final resume = snap == null ? null : Resume.fromMap(snap);
          final p = resume?.personalInformation;
          return ListView(
            padding: AppSpacing.page,
            children: [
              Text(a.seekerName.isEmpty ? 'Applicant' : a.seekerName, style: text.headlineSmall),
              Text('Applied for ${a.jobSnapshot.title}', style: text.bodyMedium),
              Text(
                'on ${Formatters.date(a.applicationDate ?? a.createdAt)}',
                style: text.bodySmall,
              ),
              AppSpacing.gapMd,
              StartChatButton(
                job: a.jobSnapshot,
                seekerId: a.userId,
                seekerName: a.seekerName,
                applicationId: a.applicationId,
                label: 'Message applicant',
              ),
              const SectionHeader('Resume sent'),
              if (resume == null)
                const AppCard(child: Text('No resume was attached.'))
              else
                AppCard(
                  key: const Key('applicant_resume'),
                  onTap: () => _openResume(resume),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(resume.title, style: text.titleSmall),
                      if (p!.jobTitle.isNotEmpty) Text(p.jobTitle),
                      if (p.email.isNotEmpty || p.location.isNotEmpty)
                        Text(
                          [p.email, p.location].where((s) => s.isNotEmpty).join(' · '),
                          style: text.bodySmall,
                        ),
                      if (p.summary.isNotEmpty) ...[AppSpacing.gapSm, Text(p.summary)],
                      if (resume.skills.isNotEmpty) ...[
                        AppSpacing.gapSm,
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final s in resume.skills)
                              Chip(label: Text(s), visualDensity: VisualDensity.compact),
                          ],
                        ),
                      ],
                      AppSpacing.gapSm,
                      Text('Tap to open the full resume', style: text.labelSmall),
                    ],
                  ),
                ),
              const SectionHeader('Status'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final s in ApplicationStatus.employerChoices)
                    ChoiceChip(
                      key: Key('status_${s.name}'),
                      label: Text(s.employerLabel),
                      selected: (_status ?? a.status) == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                ],
              ),
              AppSpacing.gapSm,
              Row(children: [const Text('Now: '), EmployerStatusPill(a.status)]),
              const SectionHeader('Notes'),
              TextField(
                key: const Key('applicant_notes'),
                controller: _notes,
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(
                  hintText: 'For example: strong portfolio, call on Monday',
                  helperText: 'Stored with the application.',
                ),
              ),
              AppSpacing.gapLg,
              PrimaryButton(
                key: const Key('applicant_save'),
                label: 'Save status and notes',
                loading: _saving,
                onPressed: () => _save(a),
              ),
            ],
          );
        },
      ),
    );
  }
}
