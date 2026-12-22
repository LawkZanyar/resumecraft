import 'package:firebase_ai/firebase_ai.dart';

/// Structured-output schemas requested from Gemini, one per prompt.
abstract final class AiSchemas {
  static final _strings = Schema.array(items: Schema.string());

  static final textSuggestion = Schema.object(
    properties: {'text': Schema.string(), 'notes': Schema.string()},
    optionalProperties: ['notes'],
  );

  static final analysis = Schema.object(
    properties: {
      'score': Schema.integer(minimum: 0, maximum: 100),
      'summary': Schema.string(),
      'sectionScores': Schema.object(
        properties: {
          for (final k in [
            'Contact',
            'Summary',
            'Experience',
            'Education',
            'Skills',
            'Extras',
            'Writing',
          ])
            k: Schema.integer(),
        },
      ),
      'strengths': _strings,
      'weaknesses': _strings,
      'recommendations': _strings,
    },
  );

  static final skills = Schema.object(
    properties: {
      'skills': Schema.array(
        items: Schema.object(properties: {'skill': Schema.string(), 'evidence': Schema.string()}),
      ),
    },
  );

  static final voice = Schema.object(
    properties: {
      'summary': Schema.string(),
      'experience': Schema.array(
        items: Schema.object(
          properties: {
            'company': Schema.string(),
            'role': Schema.string(),
            'description': Schema.string(),
          },
        ),
      ),
      'education': Schema.array(
        items: Schema.object(
          properties: {'institution': Schema.string(), 'field': Schema.string()},
        ),
      ),
      'skills': _strings,
      'needsConfirmation': _strings,
    },
    optionalProperties: ['summary'],
  );

  static final questions = Schema.object(
    properties: {
      'questions': Schema.array(
        items: Schema.object(
          properties: {
            'text': Schema.string(),
            'type': Schema.enumString(enumValues: ['behavioral', 'technical', 'general']),
          },
        ),
      ),
    },
  );

  static final evaluation = Schema.object(
    properties: {
      'relevance': Schema.integer(minimum: 0, maximum: 10),
      'clarity': Schema.integer(minimum: 0, maximum: 10),
      'confidence': Schema.integer(minimum: 0, maximum: 10),
      'completeness': Schema.integer(minimum: 0, maximum: 10),
      'score': Schema.integer(minimum: 0, maximum: 100),
      'wentWell': _strings,
      'toImprove': _strings,
      'strongerAnswer': Schema.string(),
    },
  );

  static final report = Schema.object(
    properties: {'summary': Schema.string(), 'strengths': _strings, 'improvements': _strings},
  );

  static final _personal = Schema.object(
    properties: {
      for (final k in ['fullName', 'jobTitle', 'email', 'phone', 'location', 'website', 'summary'])
        k: Schema.string(),
    },
  );

  static final parsedResume = Schema.object(
    properties: {
      'personal': _personal,
      'experience': Schema.array(
        items: Schema.object(
          properties: {
            for (final k in ['role', 'company', 'location', 'startDate', 'endDate', 'description'])
              k: Schema.string(),
          },
        ),
      ),
      'education': Schema.array(
        items: Schema.object(
          properties: {
            for (final k in ['institution', 'degree', 'field', 'startDate', 'endDate'])
              k: Schema.string(),
          },
        ),
      ),
      'skills': _strings,
      'languages': _strings,
      'certifications': _strings,
      'uncertainFields': _strings,
    },
  );

  /// One item per job or project, matched by "index"; bullets as a list, so
  /// multi-line descriptions cannot shift entries (rewriteResume, applySuggestions).
  static final _revisedEntries = Schema.array(
    items: Schema.object(properties: {'index': Schema.integer(), 'bullets': _strings}),
  );

  static final revisedResume = Schema.object(
    properties: {
      'summary': Schema.string(),
      'experience': _revisedEntries,
      'projects': _revisedEntries,
    },
  );

  static final followUp = Schema.object(properties: {'text': Schema.string()});

  static final explanations = Schema.object(
    properties: {
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'jobId': Schema.string(),
            'why': Schema.string(),
            'learnNext': Schema.string(),
          },
        ),
      ),
    },
  );

  static final compatibility = Schema.object(
    properties: {
      'score': Schema.integer(minimum: 0, maximum: 100),
      'summary': Schema.string(),
      'matchedSkills': _strings,
      'missingSkills': _strings,
      'tips': _strings,
    },
  );
}
