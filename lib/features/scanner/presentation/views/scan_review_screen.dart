import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/domain/domain.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../ai/presentation/widgets/ai_widgets.dart';
import '../../../ai/presentation/widgets/resume_revision_review.dart';
import '../../../ai_assistant/presentation/widgets/resume_picker.dart';
import '../../../auth/data/account_providers.dart';
import '../viewmodels/scan_view_model.dart';

/// Editable review of a scanned resume. Uncertain fields are highlighted.
/// Nothing is saved until the user chooses "Create" or "Merge".
class ScanReviewScreen extends ConsumerStatefulWidget {
  const ScanReviewScreen({super.key});

  @override
  ConsumerState<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends ConsumerState<ScanReviewScreen> {
  Resume? _draft;
  Resume? _beforeRewrite;
  Set<String> _uncertain = {};
  Resume? _mergeInto;
  int _version = 0; // rebuilds fields after the AI replaces the draft
  bool _busy = false;

  void _init(ParsedResume p) {
    if (_draft != null) return;
    _draft = p.toResume(
      userId: ref.read(currentUserIdProvider) ?? '',
      title: p.personal.fullName.isEmpty ? 'Scanned resume' : '${p.personal.fullName} (scanned)',
    );
    _uncertain = {...p.uncertainFields};
  }

  void _set(Resume Function(Resume r) f, {String? confirmed}) => setState(() {
    _draft = f(_draft!);
    if (confirmed != null) _uncertain.remove(confirmed);
  });

  Future<void> _analyze() async {
    setState(() => _busy = true);
    final r = await ref.read(scanReviewViewModelProvider.notifier).analyze(_draft!);
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(
      ok: (a) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.page,
            child: Column(
              children: [
                if (ref.read(scanReviewViewModelProvider.notifier).isSample) const SampleAiLabel(),
                ScoreGauge(score: a.score),
                AppSpacing.gapMd,
                Text(a.summary, textAlign: TextAlign.center),
                AppSpacing.gapMd,
                RecommendationList(
                  title: 'Suggested improvements',
                  items: [...a.weaknesses, ...a.recommendations],
                  icon: Icons.lightbulb_outline,
                  color: AppColors.secondary,
                ),
                if (a.weaknesses.isNotEmpty || a.recommendations.isNotEmpty)
                  FilledButton.icon(
                    key: const Key('scan_apply_suggestions'),
                    onPressed: () {
                      Navigator.pop(sheet);
                      _applySuggestions([...a.weaknesses, ...a.recommendations]);
                    },
                    icon: const Icon(Icons.auto_fix_high_rounded),
                    label: const Text('Apply these suggestions'),
                  ),
              ],
            ),
          ),
        ),
      ),
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  Future<void> _rewrite() async {
    setState(() => _busy = true);
    final r = await ref.read(scanReviewViewModelProvider.notifier).rewrite(_draft!);
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(
      ok: (rewritten) {
        setState(() {
          _beforeRewrite = _draft;
          _draft = rewritten;
          _version++;
        });
        showAppSnackBar(context, 'Rewritten version applied. Review it below before saving.');
      },
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  /// One AI request, then a review; kept changes go into the draft only.
  /// The draft is saved later through the normal Create/Merge flow.
  Future<void> _applySuggestions(List<String> suggestions) async {
    if (_busy) return;
    setState(() => _busy = true);
    final vm = ref.read(scanReviewViewModelProvider.notifier);
    final out = await vm.applySuggestions(_draft!, suggestions);
    if (!mounted) return;
    setState(() => _busy = false);
    final revision = out.when<ResumeRevision?>(
      ok: (v) => v,
      err: (f) {
        showAppSnackBar(context, f.message, error: true);
        return null;
      },
    );
    if (revision == null) return;
    final kept = await showResumeRevisionReview(context, revision, isSample: vm.isSample);
    if (kept == null || !mounted) return;
    setState(() {
      _beforeRewrite = _draft;
      _draft = kept;
      _version++;
    });
    showAppSnackBar(context, 'Changes applied. Review them below, then save.');
  }

  Future<void> _save() async {
    final draft = _draft!;
    setState(() => _busy = true);
    final target = _mergeInto;
    final r = await ref.read(scanReviewViewModelProvider.notifier).save(draft, mergeInto: target);
    if (!mounted) return;
    setState(() => _busy = false);
    r.when(
      ok: (saved) {
        showAppSnackBar(
          context,
          target == null ? 'Resume created' : 'Merged into "${saved.title}"',
        );
        context.go(Routes.resumeEdit(saved.resumeId));
      },
      err: (f) => showAppSnackBar(context, f.message, error: true),
    );
  }

  Widget _field(
    String key,
    String label,
    String value,
    ValueChanged<String> onChanged, {
    int lines = 1,
  }) {
    final unsure = _uncertain.contains(key);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: TextFormField(
        key: ValueKey('scan_${key}_$_version'),
        initialValue: value,
        maxLines: lines,
        minLines: 1,
        onChanged: (v) => onChanged(v),
        decoration: InputDecoration(
          labelText: label,
          helperText: unsure ? 'Please check: the scan was unsure about this' : null,
          helperStyle: const TextStyle(color: AppColors.warning),
          enabledBorder: unsure
              ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: const BorderSide(color: AppColors.warning, width: 1.6),
                )
              : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final parsed = ref.watch(scanControllerProvider).parsed;
    if (parsed == null && _draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Review scan')),
        body: const EmptyView(icon: Icons.document_scanner_outlined, title: 'Nothing scanned yet'),
      );
    }
    // After saving, the scan session is reset but this screen keeps its draft.
    if (parsed != null) _init(parsed);
    final d = _draft!;
    final p = d.personalInformation;
    void setP(PersonalInfo Function(PersonalInfo p) f, String key) =>
        _set((r) => r.copyWith(personalInformation: f(r.personalInformation)), confirmed: key);
    return Scaffold(
      appBar: AppBar(title: const Text('Review scan')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: AppSpacing.page,
          children: [
            if (_busy) const LinearProgressIndicator(),
            AppCard(
              child: Text(
                _uncertain.isEmpty
                    ? 'Check everything below and correct any reading mistakes.'
                    : '${_uncertain.length} fields are highlighted because the scan was unsure. '
                          'Edit them, then save.',
              ),
            ),
            AppSpacing.gapMd,
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  key: const Key('scan_analyze'),
                  onPressed: _analyze,
                  icon: const Icon(Icons.insights_rounded),
                  label: const Text('AI analysis'),
                ),
                OutlinedButton.icon(
                  key: const Key('scan_rewrite'),
                  onPressed: _rewrite,
                  icon: const Icon(Icons.auto_fix_high_rounded),
                  label: const Text('Rewritten version'),
                ),
                if (_beforeRewrite != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _draft = _beforeRewrite;
                      _beforeRewrite = null;
                      _version++;
                    }),
                    child: const Text('Undo rewrite'),
                  ),
              ],
            ),
            const SectionHeader('Personal information'),
            _field(
              'personal.fullName',
              'Full name',
              p.fullName,
              (v) => setP((x) => x.copyWith(fullName: v), 'personal.fullName'),
            ),
            _field(
              'personal.jobTitle',
              'Job title',
              p.jobTitle,
              (v) => setP((x) => x.copyWith(jobTitle: v), 'personal.jobTitle'),
            ),
            _field(
              'personal.email',
              'Email',
              p.email,
              (v) => setP((x) => x.copyWith(email: v), 'personal.email'),
            ),
            _field(
              'personal.phone',
              'Phone',
              p.phone,
              (v) => setP((x) => x.copyWith(phone: v), 'personal.phone'),
            ),
            _field(
              'personal.location',
              'Location',
              p.location,
              (v) => setP((x) => x.copyWith(location: v), 'personal.location'),
            ),
            _field(
              'personal.summary',
              'Summary',
              p.summary,
              (v) => setP((x) => x.copyWith(summary: v), 'personal.summary'),
              lines: 4,
            ),
            if (d.experience.isNotEmpty) const SectionHeader('Experience'),
            for (final (i, e) in d.experience.indexed)
              AppCard(
                child: Column(
                  children: [
                    _field(
                      'experience.$i.role',
                      'Role',
                      e.role,
                      (v) => _set(
                        (r) => r.copyWith(
                          experience: [...r.experience]..[i] = r.experience[i].copyWith(role: v),
                        ),
                        confirmed: 'experience.$i.role',
                      ),
                    ),
                    _field(
                      'experience.$i.company',
                      'Company',
                      e.company,
                      (v) => _set(
                        (r) => r.copyWith(
                          experience: [...r.experience]..[i] = r.experience[i].copyWith(company: v),
                        ),
                        confirmed: 'experience.$i.company',
                      ),
                    ),
                    Text(
                      [
                        e.startDate,
                        e.isCurrent ? 'Present' : e.endDate,
                      ].where((x) => x.isNotEmpty).join(' – '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    AppSpacing.gapSm,
                    _field(
                      'experience.$i.description',
                      'Description',
                      e.description,
                      (v) => _set(
                        (r) => r.copyWith(
                          experience: [...r.experience]
                            ..[i] = r.experience[i].copyWith(description: v),
                        ),
                      ),
                      lines: 5,
                    ),
                  ],
                ),
              ),
            if (d.education.isNotEmpty) const SectionHeader('Education'),
            for (final (i, e) in d.education.indexed)
              AppCard(
                child: Column(
                  children: [
                    _field(
                      'education.$i.institution',
                      'School',
                      e.institution,
                      (v) => _set(
                        (r) => r.copyWith(
                          education: [...r.education]
                            ..[i] = r.education[i].copyWith(institution: v),
                        ),
                        confirmed: 'education.$i.institution',
                      ),
                    ),
                    _field(
                      'education.$i.degree',
                      'Degree',
                      e.degree,
                      (v) => _set(
                        (r) => r.copyWith(
                          education: [...r.education]..[i] = r.education[i].copyWith(degree: v),
                        ),
                        confirmed: 'education.$i.degree',
                      ),
                    ),
                  ],
                ),
              ),
            if (d.skills.isNotEmpty) ...[
              const SectionHeader('Skills'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in d.skills)
                    InputChip(
                      label: Text(s),
                      onDeleted: () =>
                          _set((r) => r.copyWith(skills: r.skills.where((x) => x != s).toList())),
                    ),
                ],
              ),
            ],
            const SectionHeader('Save'),
            ResumePicker(
              selectedId: _mergeInto?.resumeId,
              allowNone: true,
              label: 'Merge into (None creates a new resume)',
              onChanged: (r) => setState(() => _mergeInto = r),
            ),
            AppSpacing.gapLg,
            PrimaryButton(
              key: const Key('scan_save'),
              label: _mergeInto == null ? 'Create resume' : 'Merge into resume',
              loading: _busy,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
