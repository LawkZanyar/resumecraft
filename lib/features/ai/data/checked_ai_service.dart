import '../../../shared/domain/domain.dart';
import '../domain/ai_models.dart';
import '../domain/ai_service.dart';
import '../domain/fabrication_checker.dart';

/// Wraps any [AiService] and runs the fabrication check on its output, so
/// both the sample engine and Gemini go through the same safety net.
class CheckedAiService implements AiService {
  CheckedAiService(this._inner);

  final AiService _inner;

  @override
  bool get isSample => _inner.isSample;

  Future<Result<TextSuggestion>> _checked(
    Future<Result<TextSuggestion>> call,
    String source,
  ) async => (await call).map((s) => FabricationChecker.apply(s, source));

  @override
  Future<Result<TextSuggestion>> rewriteText(String text, {String context = ''}) =>
      _checked(_inner.rewriteText(text, context: context), '$text\n$context');

  @override
  Future<Result<TextSuggestion>> correctGrammar(String text) =>
      _checked(_inner.correctGrammar(text), text);

  @override
  Future<Result<TextSuggestion>> generateDescription({
    required String role,
    required String company,
    required String notes,
  }) => _checked(
    _inner.generateDescription(role: role, company: company, notes: notes),
    '$role\n$company\n$notes',
  );

  @override
  Future<Result<VoiceResumeDraft>> structureVoiceTranscript(String transcript) async {
    final r = await _inner.structureVoiceTranscript(transcript);
    return r.map((d) {
      final organized = [
        d.summary,
        for (final e in d.experience) '${e.role}\n${e.company}\n${e.description}',
        for (final e in d.education) '${e.field}\n${e.institution}',
      ].join('\n');
      final flags = FabricationChecker.check(source: transcript, output: organized);
      return d.copyWith(
        needsConfirmation: [
          ...d.needsConfirmation,
          for (final f in flags) 'You did not say "${f.text}". Keep it only if it is true.',
        ],
      );
    });
  }

  @override
  Future<Result<ResumeAnalysis>> analyzeResume(Resume resume) => _inner.analyzeResume(resume);

  @override
  Future<Result<List<SkillSuggestion>>> suggestSkills(Resume resume) async {
    final r = await _inner.suggestSkills(resume);
    // Drop suggestions whose evidence is not actually in the resume.
    final text = resume.plainText.toLowerCase();
    return r.map(
      (list) => [
        for (final s in list)
          if (text.contains(s.evidence.toLowerCase().replaceAll(RegExp(r'[."]+$'), '').trim())) s,
      ],
    );
  }

  @override
  Future<Result<List<InterviewQuestion>>> generateInterviewQuestions({
    required String jobTitle,
    required InterviewCategory category,
    Resume? resume,
    Job? job,
    int count = 5,
  }) => _inner.generateInterviewQuestions(
    jobTitle: jobTitle,
    category: category,
    resume: resume,
    job: job,
    count: count,
  );

  @override
  Future<Result<InterviewQuestion?>> generateFollowUpQuestion({
    required InterviewQuestion question,
    required String answer,
    required AnswerEvaluation evaluation,
    required String jobTitle,
  }) => _inner.generateFollowUpQuestion(
    question: question,
    answer: answer,
    evaluation: evaluation,
    jobTitle: jobTitle,
  );

  /// Flags any name, date or number not taken from the application.
  @override
  Future<Result<List<MatchExplanation>>> explainMatches(
    Resume resume,
    List<MatchToExplain> matches,
  ) async {
    final r = await _inner.explainMatches(resume, matches);
    return r.map(
      (list) => [
        for (final e in list)
          () {
            final m = matches.where((x) => x.job.jobId == e.jobId).firstOrNull;
            final source = [
              resume.plainText,
              if (m != null) ...[
                m.job.title,
                m.job.company,
                m.job.location,
                m.job.description,
                ...m.job.requirements,
                ...m.job.niceToHave,
              ],
            ].join('\n');
            return e.withFlags([
              ...FabricationChecker.check(source: source, output: e.why),
              ...FabricationChecker.check(source: source, output: e.learnNext),
            ]);
          }(),
      ],
    );
  }

  @override
  Future<Result<TextSuggestion>> generateFollowUpMessage({
    required JobApplication application,
    required String userName,
  }) async {
    final r = await _inner.generateFollowUpMessage(application: application, userName: userName);
    final j = application.jobSnapshot;
    final d = [application.applicationDate, application.interviewDate]
        .whereType<DateTime>()
        .map(
          (x) =>
              '${x.day} ${x.month} ${x.year} ${x.toIso8601String()} '
              '${const ['january', 'february', 'march', 'april', 'may', 'june', 'july', 'august', 'september', 'october', 'november', 'december'][x.month - 1]}',
        )
        .join(' ');
    final source = [
      j.title,
      j.company,
      j.location,
      application.notes,
      userName,
      d,
      'Dear Hiring Team Subject Following Kind regards Thank',
    ].join('\n');
    return r.map((s) => FabricationChecker.apply(s, source));
  }

  @override
  Future<Result<AnswerEvaluation>> evaluateAnswer({
    required InterviewQuestion question,
    required String answer,
    required String jobTitle,
    Resume? resume,
  }) =>
      _inner.evaluateAnswer(question: question, answer: answer, jobTitle: jobTitle, resume: resume);

  @override
  Future<Result<InterviewReport>> summarizeInterview(InterviewSession session) =>
      _inner.summarizeInterview(session);

  @override
  Future<Result<CompatibilityResult>> analyzeCompatibility(Resume resume, Job job) =>
      _inner.analyzeCompatibility(resume, job);

  /// Any parsed value that is not in the scanned text is marked uncertain.
  @override
  Future<Result<ParsedResume>> parseResumeText(String text) async {
    final r = await _inner.parseResumeText(text);
    return r.map((p) {
      final raw = text.toLowerCase();
      bool missing(String v) => v.trim().isNotEmpty && !raw.contains(v.trim().toLowerCase());
      final extra = <String>{
        if (missing(p.personal.fullName)) 'personal.fullName',
        if (missing(p.personal.email)) 'personal.email',
        for (final (i, e) in p.experience.indexed) ...[
          if (missing(e.role)) 'experience.$i.role',
          if (missing(e.company)) 'experience.$i.company',
        ],
        for (final (i, e) in p.education.indexed) ...[
          if (missing(e.institution)) 'education.$i.institution',
          if (missing(e.degree)) 'education.$i.degree',
        ],
      };
      return ParsedResume(
        rawText: p.rawText,
        personal: p.personal,
        experience: p.experience,
        education: p.education,
        skills: p.skills,
        certifications: p.certifications,
        projects: p.projects,
        languages: p.languages,
        uncertainFields: {...p.uncertainFields, ...extra},
      );
    });
  }

  /// Flags details in each changed field that are not in the resume, so the
  /// review can highlight them (the user decides; nothing is reverted).
  @override
  Future<Result<ResumeRevision>> applySuggestions(Resume resume, List<String> suggestions) async {
    final r = await _inner.applySuggestions(resume, suggestions);
    final source = resume.plainText;
    return r.map(
      (rev) => rev.withFlags({
        for (final c in rev.changes)
          c.key: FabricationChecker.check(source: source, output: c.change.suggestion),
      }),
    );
  }

  /// Rewritten fields that add facts are reverted to the user's original text.
  @override
  Future<Result<Resume>> rewriteResume(Resume resume) async {
    final r = await _inner.rewriteResume(resume);
    final source = resume.plainText;
    String keep(String original, String rewritten) =>
        FabricationChecker.check(source: '$original\n$source', output: rewritten).isEmpty
        ? rewritten
        : original;
    return r.map(
      (n) => n.copyWith(
        personalInformation: n.personalInformation.copyWith(
          summary: keep(resume.personalInformation.summary, n.personalInformation.summary),
        ),
        experience: [
          for (final (i, e) in n.experience.indexed)
            e.copyWith(description: keep(resume.experience[i].description, e.description)),
        ],
        projects: [
          for (final (i, p) in n.projects.indexed)
            p.copyWith(description: keep(resume.projects[i].description, p.description)),
        ],
      ),
    );
  }
}
