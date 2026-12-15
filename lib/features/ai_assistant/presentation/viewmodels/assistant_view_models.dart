import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/domain/domain.dart';
import '../../../ai/data/ai_providers.dart';
import '../../../ai/domain/ai_models.dart';
import '../../../resume/data/resume_providers.dart';

/// True when the offline sample engine answers (results show "Sample AI result").
final aiIsSampleProvider = Provider<bool>((ref) => ref.watch(aiServiceProvider).isSample);

AsyncValue<T> _async<T>(Result<T> r) =>
    r.when(ok: AsyncData.new, err: (f) => AsyncError(f, StackTrace.current));

// ---------------------------------------------------------------- Analysis

class AnalysisState {
  const AnalysisState({this.resume, this.result, this.applying = false});

  final Resume? resume;
  final AsyncValue<ResumeAnalysis>? result;
  final bool applying;

  AnalysisState copyWith({
    Resume? resume,
    AsyncValue<ResumeAnalysis>? result,
    bool clearResult = false,
    bool? applying,
  }) => AnalysisState(
    resume: resume ?? this.resume,
    result: clearResult ? null : result ?? this.result,
    applying: applying ?? this.applying,
  );
}

/// ViewModel of the 100-point resume analysis, the saved score and
/// "Apply these suggestions".
class AnalysisViewModel extends Notifier<AnalysisState> {
  @override
  AnalysisState build() => const AnalysisState();

  void select(Resume? r) => state = AnalysisState(resume: r);

  Future<void> analyze() async {
    final r = state.resume;
    if (r == null) return;
    state = state.copyWith(result: const AsyncLoading());
    final out = await ref.read(aiServiceProvider).analyzeResume(r);
    if (!ref.mounted) return;
    state = state.copyWith(result: _async(out));
  }

  /// Saves the score on the resume (shown on Home and My Resumes).
  Future<Result<Resume>> saveScore(ResumeAnalysis a) async {
    final r = state.resume;
    if (r == null) return const Result.err(Failure.notFound());
    final saved = await ref.read(resumeRepositoryProvider).saveResume(r.copyWith(aiScore: a.score));
    if (ref.mounted && saved.isOk) state = state.copyWith(resume: saved.unwrap());
    return saved;
  }

  /// One AI request per tap: the AI applies its own suggestions; the View
  /// shows the revision for review.
  Future<Result<ResumeRevision>> applySuggestions(ResumeAnalysis a) async {
    final r = state.resume;
    if (r == null || state.applying) return const Result.err(Failure.validation('Busy.'));
    state = state.copyWith(applying: true);
    final out = await ref.read(aiServiceProvider).applySuggestions(r, [
      ...a.weaknesses,
      ...a.recommendations,
    ]);
    if (ref.mounted) state = state.copyWith(applying: false);
    return out;
  }

  /// Saves the fields the user kept from a revision.
  Future<Result<Resume>> keep(Resume kept) async {
    final saved = await ref.read(resumeRepositoryProvider).saveResume(kept);
    if (ref.mounted && saved.isOk) state = state.copyWith(resume: saved.unwrap());
    return saved;
  }
}

final analysisViewModelProvider = NotifierProvider.autoDispose<AnalysisViewModel, AnalysisState>(
  AnalysisViewModel.new,
);

// ---------------------------------------------------------------- Improve

/// One piece of resume text the AI can improve.
class ImproveItem {
  const ImproveItem({
    required this.key,
    required this.label,
    required this.text,
    required this.apply,
    this.role = '',
    this.company = '',
  });

  final String key;
  final String label;
  final String text;
  final Resume Function(Resume resume, String newText) apply;
  final String role;
  final String company;

  bool get isExperience => role.isNotEmpty || company.isNotEmpty;
}

List<ImproveItem> improveItemsFor(Resume r) => [
  ImproveItem(
    key: 'summary',
    label: 'Professional summary',
    text: r.personalInformation.summary,
    apply: (r, t) => r.copyWith(personalInformation: r.personalInformation.copyWith(summary: t)),
  ),
  for (final e in r.experience)
    ImproveItem(
      key: 'exp-${e.id}',
      label: [e.role, e.company].where((s) => s.isNotEmpty).join(' at '),
      text: e.description,
      role: e.role,
      company: e.company,
      apply: (r, t) => r.copyWith(
        experience: [for (final x in r.experience) x.id == e.id ? x.copyWith(description: t) : x],
      ),
    ),
  for (final p in r.projects)
    ImproveItem(
      key: 'proj-${p.id}',
      label: 'Project: ${p.name}',
      text: p.description,
      apply: (r, t) => r.copyWith(
        projects: [for (final x in r.projects) x.id == p.id ? x.copyWith(description: t) : x],
      ),
    ),
];

enum ImproveAction { rewrite, grammar, generate }

class ImproveState {
  const ImproveState({this.resume, this.results = const {}});

  final Resume? resume;
  final Map<String, AsyncValue<TextSuggestion>> results;
}

/// ViewModel of "Improve resume": rewrite, grammar and description
/// generation per field, each reviewed before it is saved.
class ImproveResumeViewModel extends Notifier<ImproveState> {
  @override
  ImproveState build() => const ImproveState();

  void select(Resume? r) => state = ImproveState(resume: r);

  void _set(String key, AsyncValue<TextSuggestion>? v) {
    final m = {...state.results};
    v == null ? m.remove(key) : m[key] = v;
    state = ImproveState(resume: state.resume, results: m);
  }

  Future<void> run(ImproveItem item, ImproveAction action, {String? notes}) async {
    final ai = ref.read(aiServiceProvider);
    _set(item.key, const AsyncLoading());
    final out = switch (action) {
      ImproveAction.rewrite => await ai.rewriteText(item.text, context: item.label),
      ImproveAction.grammar => await ai.correctGrammar(item.text),
      ImproveAction.generate => await ai.generateDescription(
        role: item.role,
        company: item.company,
        notes: notes ?? item.text,
      ),
    };
    if (ref.mounted) _set(item.key, _async(out));
  }

  void reject(ImproveItem item) => _set(item.key, null);

  /// Saves the accepted text into the resume.
  Future<Result<Resume>> accept(ImproveItem item, String text) async {
    final r = state.resume;
    if (r == null) return const Result.err(Failure.notFound());
    final saved = await ref.read(resumeRepositoryProvider).saveResume(item.apply(r, text));
    if (ref.mounted && saved.isOk) {
      final m = {...state.results}..remove(item.key);
      state = ImproveState(resume: saved.unwrap(), results: m);
    }
    return saved;
  }
}

final improveResumeViewModelProvider =
    NotifierProvider.autoDispose<ImproveResumeViewModel, ImproveState>(ImproveResumeViewModel.new);

// ---------------------------------------------------------------- Skills

class SkillsState {
  const SkillsState({this.resume, this.result, this.added = const {}});

  final Resume? resume;
  final AsyncValue<List<SkillSuggestion>>? result;
  final Set<String> added;
}

/// ViewModel of skill recommendations backed by the user's own text.
class SkillsViewModel extends Notifier<SkillsState> {
  @override
  SkillsState build() => const SkillsState();

  void select(Resume? r) => state = SkillsState(resume: r);

  Future<void> suggest() async {
    final r = state.resume;
    if (r == null) return;
    state = SkillsState(resume: r, result: const AsyncLoading(), added: state.added);
    final out = await ref.read(aiServiceProvider).suggestSkills(r);
    if (!ref.mounted) return;
    state = SkillsState(resume: state.resume, result: _async(out), added: state.added);
  }

  Future<Result<Resume>> add(SkillSuggestion s) async {
    final r = state.resume;
    if (r == null) return const Result.err(Failure.notFound());
    final saved = await ref
        .read(resumeRepositoryProvider)
        .saveResume(r.copyWith(skills: [...r.skills, s.skill]));
    if (ref.mounted && saved.isOk) {
      state = SkillsState(
        resume: saved.unwrap(),
        result: state.result,
        added: {...state.added, s.skill},
      );
    }
    return saved;
  }
}

final skillsViewModelProvider = NotifierProvider.autoDispose<SkillsViewModel, SkillsState>(
  SkillsViewModel.new,
);
