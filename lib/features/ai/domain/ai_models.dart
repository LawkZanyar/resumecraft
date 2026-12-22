import '../../../shared/domain/domain.dart';

/// A word or phrase in AI output that did not appear in the user's input,
/// such as a name, date, employer, degree or number.
class FabricationFlag {
  const FabricationFlag({required this.text, required this.reason});

  final String text;
  final String reason;
}

/// AI-proposed text. Must be reviewed (accept, edit or reject) before saving.
class TextSuggestion {
  const TextSuggestion({
    required this.original,
    required this.suggestion,
    this.flags = const [],
    this.notes,
  });

  final String original;
  final String suggestion;
  final List<FabricationFlag> flags;

  /// Questions or gaps the user should fill in, e.g. "[add a measurable result]".
  final String? notes;

  bool get changed => original.trim() != suggestion.trim();

  TextSuggestion withFlags(List<FabricationFlag> flags) =>
      TextSuggestion(original: original, suggestion: suggestion, flags: flags, notes: notes);
}

/// A skill the AI found evidence for in the user's own words.
class SkillSuggestion {
  const SkillSuggestion({required this.skill, required this.evidence});

  final String skill;

  /// The user's text that supports this skill.
  final String evidence;
}

/// The 100-point resume analysis.
class ResumeAnalysis {
  const ResumeAnalysis({
    required this.score,
    required this.summary,
    this.sectionScores = const {},
    this.strengths = const [],
    this.weaknesses = const [],
    this.recommendations = const [],
  });

  final int score;
  final String summary;
  final Map<String, int> sectionScores;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> recommendations;
}

/// Resume sections organized from a spoken (or typed) description.
class VoiceResumeDraft {
  const VoiceResumeDraft({
    required this.transcript,
    this.summary = '',
    this.experience = const [],
    this.education = const [],
    this.skills = const [],
    this.needsConfirmation = const [],
  });

  final String transcript;
  final String summary;
  final List<Experience> experience;
  final List<Education> education;
  final List<String> skills;

  /// Wording the user must confirm because they did not say it explicitly.
  final List<String> needsConfirmation;

  bool get isEmpty => summary.isEmpty && experience.isEmpty && education.isEmpty && skills.isEmpty;

  VoiceResumeDraft copyWith({
    String? summary,
    List<Experience>? experience,
    List<Education>? education,
    List<String>? skills,
    List<String>? needsConfirmation,
  }) => VoiceResumeDraft(
    transcript: transcript,
    summary: summary ?? this.summary,
    experience: experience ?? this.experience,
    education: education ?? this.education,
    skills: skills ?? this.skills,
    needsConfirmation: needsConfirmation ?? this.needsConfirmation,
  );
}

/// How well a resume fits a job. Missing skills are only ever taken from the
/// job's own requirements, and matches only from the resume's own text.
class CompatibilityResult {
  const CompatibilityResult({
    required this.score,
    required this.summary,
    this.matchedSkills = const [],
    this.missingSkills = const [],
    this.tips = const [],
  });

  final int score;
  final String summary;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final List<String> tips;
}

/// Resume data organized from scanned (OCR) text. Fields the parser was
/// unsure about are listed in [uncertainFields] so the review screen can
/// highlight them, using keys such as `personal.fullName` or `experience.0.role`.
class ParsedResume {
  const ParsedResume({
    required this.rawText,
    this.personal = const PersonalInfo(),
    this.experience = const [],
    this.education = const [],
    this.skills = const [],
    this.certifications = const [],
    this.projects = const [],
    this.languages = const [],
    this.uncertainFields = const {},
  });

  final String rawText;
  final PersonalInfo personal;
  final List<Experience> experience;
  final List<Education> education;
  final List<String> skills;
  final List<Certification> certifications;
  final List<ResumeProject> projects;
  final List<LanguageSkill> languages;
  final Set<String> uncertainFields;

  bool get isEmpty =>
      personal.fullName.isEmpty &&
      personal.email.isEmpty &&
      experience.isEmpty &&
      education.isEmpty &&
      skills.isEmpty;

  /// Builds an editable resume from the parsed sections.
  Resume toResume({required String userId, required String title, DateTime? now}) {
    final t = now ?? DateTime.now();
    return Resume(
      resumeId: '',
      userId: userId,
      title: title,
      createdAt: t,
      updatedAt: t,
      personalInformation: personal,
      experience: experience,
      education: education,
      skills: skills,
      certifications: certifications,
      projects: projects,
      languages: languages,
    );
  }
}

/// Interview categories the simulator offers.
enum InterviewCategory {
  general('General'),
  software('Software and IT'),
  design('Design'),
  marketing('Marketing and sales'),
  business('Business and admin'),
  healthcare('Healthcare');

  const InterviewCategory(this.label);
  final String label;
}

/// One resume text field the AI changed, shown before and after for review.
class RevisedField {
  const RevisedField({required this.key, required this.label, required this.change});

  /// 'summary', 'exp-{id}' or 'proj-{id}'.
  final String key;
  final String label;

  /// Original and revised text, with fact-check flags.
  final TextSuggestion change;
}

/// The AI's revision of a whole resume. Nothing is saved until the user
/// picks which fields to keep with [apply].
class ResumeRevision {
  const ResumeRevision({required this.original, required this.revised, this.flags = const {}});

  final Resume original;

  /// Same sections, entries and order as [original]; only text is changed.
  final Resume revised;

  /// Details not found in [original], per field key.
  final Map<String, List<FabricationFlag>> flags;

  ResumeRevision withFlags(Map<String, List<FabricationFlag>> flags) =>
      ResumeRevision(original: original, revised: revised, flags: flags);

  /// The fields whose text changed, in resume order.
  List<RevisedField> get changes {
    final o = original, r = revised;
    final out = <RevisedField>[];
    void add(String key, String label, String before, String after) {
      if (before.trim() == after.trim()) return;
      out.add(
        RevisedField(
          key: key,
          label: label,
          change: TextSuggestion(original: before, suggestion: after, flags: flags[key] ?? []),
        ),
      );
    }

    add(
      'summary',
      'Professional summary',
      o.personalInformation.summary,
      r.personalInformation.summary,
    );
    for (final (i, e) in o.experience.indexed) {
      final label = [e.role, e.company].where((s) => s.isNotEmpty).join(' at ');
      add('exp-${e.id}', label, e.description, r.experience[i].description);
    }
    for (final (i, p) in o.projects.indexed) {
      add('proj-${p.id}', 'Project: ${p.name}', p.description, r.projects[i].description);
    }
    return out;
  }

  /// [original] with only the fields in [keys] replaced by the revised text.
  Resume apply(Set<String> keys) => original.copyWith(
    personalInformation: keys.contains('summary')
        ? original.personalInformation.copyWith(summary: revised.personalInformation.summary)
        : original.personalInformation,
    experience: [
      for (final (i, e) in original.experience.indexed)
        keys.contains('exp-${e.id}')
            ? e.copyWith(description: revised.experience[i].description)
            : e,
    ],
    projects: [
      for (final (i, p) in original.projects.indexed)
        keys.contains('proj-${p.id}')
            ? p.copyWith(description: revised.projects[i].description)
            : p,
    ],
  );
}

/// One job to explain: the job and what the matcher found (no AI involved).
typedef MatchToExplain = ({Job job, List<String> matched, List<String> missing});

/// AI explanation of a recommended job (top 3 only), checked against the
/// resume and the job.
class MatchExplanation {
  const MatchExplanation({
    required this.jobId,
    required this.why,
    required this.learnNext,
    this.flags = const [],
  });

  final String jobId;

  /// "Why this fits you": only facts from the resume and the job.
  final String why;

  /// "What to learn next": the missing skills worth working on.
  final String learnNext;
  final List<FabricationFlag> flags;

  MatchExplanation withFlags(List<FabricationFlag> f) =>
      MatchExplanation(jobId: jobId, why: why, learnNext: learnNext, flags: f);

  Map<String, Object?> toMap() => {'jobId': jobId, 'why': why, 'learnNext': learnNext};

  factory MatchExplanation.fromMap(Map<String, Object?> m) => MatchExplanation(
    jobId: '${m['jobId'] ?? ''}',
    why: '${m['why'] ?? ''}',
    learnNext: '${m['learnNext'] ?? ''}',
  );
}
