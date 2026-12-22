import 'dart:convert';

import '../../../shared/domain/domain.dart';
import '../../../shared/domain/entities/map_utils.dart' show enumOf;
import '../domain/ai_models.dart';

/// Thrown when the model's reply is missing, malformed or out of range.
const invalidAiResponse = Failure(
  FailureKind.invalidResponse,
  'The AI reply could not be understood. Please try again.',
);

const emptyAiResponse = Failure(
  FailureKind.emptyResponse,
  'The AI did not return a result. Please try again.',
);

/// Parses and validates JSON returned by the model before anything is shown.
abstract final class AiJson {
  static Map<String, Object?> decode(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) throw emptyAiResponse;
    // Tolerate a fenced code block around the JSON.
    final cleaned = text.replaceAll(RegExp(r'^```(json)?\s*|\s*```$'), '');
    try {
      final v = jsonDecode(cleaned);
      if (v is Map<String, Object?>) return v;
    } on FormatException {
      throw invalidAiResponse;
    }
    throw invalidAiResponse;
  }

  static String _str(Map<String, Object?> m, String k, {bool required = true}) {
    final v = m[k];
    if (v is String && (v.trim().isNotEmpty || !required)) return v.trim();
    if (!required && v == null) return '';
    throw invalidAiResponse;
  }

  static int _int(Map<String, Object?> m, String k, int min, int max) {
    final v = m[k];
    if (v is num && v >= min && v <= max) return v.round();
    throw invalidAiResponse;
  }

  static List<String> _list(Map<String, Object?> m, String k) {
    final v = m[k];
    if (v == null) return const [];
    if (v is! List) throw invalidAiResponse;
    return v.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  static List<Map<String, Object?>> _objects(Map<String, Object?> m, String k) {
    final v = m[k];
    if (v == null) return const [];
    if (v is! List) throw invalidAiResponse;
    return v.whereType<Map<String, Object?>>().toList();
  }

  /// Explanations for the jobs in [jobIds] only; others are ignored.
  static List<MatchExplanation> explanations(Map<String, Object?> m, Set<String> jobIds) => [
    for (final o in _objects(m, 'items'))
      if (o['jobId'] is String && jobIds.contains(o['jobId']) && o['why'] is String)
        MatchExplanation(
          jobId: o['jobId']! as String,
          why: (o['why']! as String).trim(),
          learnNext: (o['learnNext'] is String ? o['learnNext']! as String : '').trim(),
        ),
  ];

  static TextSuggestion suggestion(String original, Map<String, Object?> m) {
    final notes = _str(m, 'notes', required: false);
    return TextSuggestion(
      original: original,
      suggestion: _str(m, 'text'),
      notes: notes.isEmpty ? null : notes,
    );
  }

  static ResumeAnalysis analysis(Map<String, Object?> m) {
    final sections = m['sectionScores'];
    return ResumeAnalysis(
      score: _int(m, 'score', 0, 100),
      summary: _str(m, 'summary'),
      sectionScores: sections is Map<String, Object?>
          ? {
              for (final e in sections.entries)
                if (e.value is num) e.key: (e.value! as num).round(),
            }
          : const {},
      strengths: _list(m, 'strengths'),
      weaknesses: _list(m, 'weaknesses'),
      recommendations: _list(m, 'recommendations'),
    );
  }

  static List<SkillSuggestion> skills(Map<String, Object?> m) => [
    for (final o in _objects(m, 'skills'))
      if (o['skill'] is String && o['evidence'] is String)
        SkillSuggestion(
          skill: (o['skill']! as String).trim(),
          evidence: (o['evidence']! as String).trim(),
        ),
  ];

  static VoiceResumeDraft voice(String transcript, Map<String, Object?> m) {
    var i = 0;
    return VoiceResumeDraft(
      transcript: transcript,
      summary: _str(m, 'summary', required: false),
      experience: [
        for (final o in _objects(m, 'experience'))
          Experience(
            id: 'voice-exp-${++i}',
            company: (o['company'] as String?)?.trim() ?? '',
            role: (o['role'] as String?)?.trim() ?? '',
            description: (o['description'] as String?)?.trim() ?? '',
          ),
      ],
      education: [
        for (final o in _objects(m, 'education'))
          Education(
            id: 'voice-edu-${++i}',
            institution: (o['institution'] as String?)?.trim() ?? '',
            field: (o['field'] as String?)?.trim() ?? '',
          ),
      ],
      skills: _list(m, 'skills'),
      needsConfirmation: _list(m, 'needsConfirmation'),
    );
  }

  static List<InterviewQuestion> questions(Map<String, Object?> m) {
    var i = 0;
    final out = [
      for (final o in _objects(m, 'questions'))
        if (o['text'] is String && (o['text']! as String).trim().isNotEmpty)
          InterviewQuestion(
            id: 'q${++i}',
            text: (o['text']! as String).trim(),
            type: enumOf(InterviewQuestionType.values, o['type'], InterviewQuestionType.general),
          ),
    ];
    if (out.isEmpty) throw emptyAiResponse;
    return out;
  }

  static AnswerEvaluation evaluation(Map<String, Object?> m) => AnswerEvaluation(
    relevance: _int(m, 'relevance', 0, 10),
    clarity: _int(m, 'clarity', 0, 10),
    confidence: _int(m, 'confidence', 0, 10),
    completeness: _int(m, 'completeness', 0, 10),
    score: _int(m, 'score', 0, 100),
    wentWell: _list(m, 'wentWell'),
    toImprove: _list(m, 'toImprove'),
    strongerAnswer: _str(m, 'strongerAnswer', required: false),
  );

  static InterviewReport report(Map<String, Object?> m) => InterviewReport(
    summary: _str(m, 'summary'),
    strengths: _list(m, 'strengths'),
    improvements: _list(m, 'improvements'),
  );

  static ParsedResume parsed(String raw, Map<String, Object?> m) {
    final p = m['personal'] is Map<String, Object?>
        ? m['personal']! as Map<String, Object?>
        : const <String, Object?>{};
    String s(Map<String, Object?> o, String k) => (o[k] as String?)?.trim() ?? '';
    var i = 0;
    return ParsedResume(
      rawText: raw,
      personal: PersonalInfo(
        fullName: s(p, 'fullName'),
        jobTitle: s(p, 'jobTitle'),
        email: s(p, 'email'),
        phone: s(p, 'phone'),
        location: s(p, 'location'),
        website: s(p, 'website'),
        summary: s(p, 'summary'),
      ),
      experience: [
        for (final o in _objects(m, 'experience'))
          Experience(
            id: 'scan-exp-${i++}',
            role: s(o, 'role'),
            company: s(o, 'company'),
            location: s(o, 'location'),
            startDate: s(o, 'startDate'),
            endDate: s(o, 'endDate'),
            description: s(o, 'description'),
          ),
      ],
      education: [
        for (final o in _objects(m, 'education'))
          Education(
            id: 'scan-edu-${i++}',
            institution: s(o, 'institution'),
            degree: s(o, 'degree'),
            field: s(o, 'field'),
            startDate: s(o, 'startDate'),
            endDate: s(o, 'endDate'),
          ),
      ],
      skills: _list(m, 'skills'),
      languages: [
        for (final l in _list(m, 'languages')) LanguageSkill(id: 'scan-lang-${i++}', name: l),
      ],
      certifications: [
        for (final c in _list(m, 'certifications')) Certification(id: 'scan-cert-${i++}', name: c),
      ],
      uncertainFields: _list(m, 'uncertainFields').toSet(),
    );
  }

  /// Applies an index-matched revision (AiSchemas.revisedResume) to a copy of
  /// [r]. Entries the AI skipped or mis-numbered stay unchanged, so the result
  /// always has the same entries in the same order.
  static Resume revised(Resume r, Map<String, Object?> m) {
    var matched = 0;
    Map<int, String> byIndex(String key, int count) {
      final out = <int, String>{};
      final v = m[key];
      if (v is! List) return out;
      for (final item in v) {
        if (item is! Map) continue;
        final i = (item['index'] as num?)?.toInt();
        final bullets = item['bullets'];
        if (i == null || i < 0 || i >= count || bullets is! List) continue;
        final text = [
          for (final b in bullets.whereType<String>())
            if (b.trim().isNotEmpty) b.trim().replaceFirst(RegExp(r'^[-•*]\s*'), ''),
        ].join('\n');
        if (text.isNotEmpty) out[i] = text;
      }
      matched += out.length;
      return out;
    }

    final exp = byIndex('experience', r.experience.length);
    final proj = byIndex('projects', r.projects.length);
    final summary = _str(m, 'summary', required: false);
    if (summary.isEmpty && matched == 0) {
      throw const Failure(
        FailureKind.invalidResponse,
        'The AI reply did not match the sections of this resume, so nothing was changed. '
        'Please try again.',
      );
    }
    return r.copyWith(
      personalInformation: r.personalInformation.copyWith(
        summary: summary.isEmpty ? r.personalInformation.summary : summary,
      ),
      experience: [
        for (final (i, e) in r.experience.indexed) e.copyWith(description: exp[i] ?? e.description),
      ],
      projects: [
        for (final (i, p) in r.projects.indexed) p.copyWith(description: proj[i] ?? p.description),
      ],
    );
  }

  /// Keeps only skills that really appear in the job's requirement list.
  static CompatibilityResult compatibility(Map<String, Object?> m, Job job) {
    final reqs = {for (final r in job.requirements) r.toLowerCase(): r};
    List<String> fromJob(String k) => [
      for (final s in _list(m, k))
        if (reqs.containsKey(s.toLowerCase())) reqs[s.toLowerCase()]!,
    ];
    return CompatibilityResult(
      score: _int(m, 'score', 0, 100),
      summary: _str(m, 'summary'),
      matchedSkills: fromJob('matchedSkills'),
      missingSkills: fromJob('missingSkills'),
      tips: _list(m, 'tips'),
    );
  }
}
