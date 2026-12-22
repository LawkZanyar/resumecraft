import '../../../shared/domain/domain.dart';
import 'skill_normalizer.dart';

/// What the matcher knows about a job seeker, taken from one resume.
class SeekerProfile {
  SeekerProfile({required this.skills, required this.text, this.title = '', this.location = ''});

  /// The resume's skills section, normalised.
  final Set<String> skills;

  /// Experience, projects, summary and certifications, where more skills can be
  /// mentioned ("built the app in Flutter").
  final String text;
  final String title;
  final String location;

  factory SeekerProfile.fromResume(Resume r) {
    final p = r.personalInformation;
    return SeekerProfile(
      skills: {for (final s in r.skills) SkillNormalizer.normalize(s)},
      text: [
        p.summary,
        p.jobTitle,
        for (final e in r.experience) '${e.role} ${e.description}',
        for (final x in r.projects) '${x.name} ${x.description}',
        for (final c in r.certifications) c.name,
        for (final e in r.education) '${e.degree} ${e.field} ${e.description}',
      ].join('\n'),
      title: p.jobTitle,
      location: p.location,
    );
  }

  /// The seeker's skills among [wanted]: from the skills section or mentioned
  /// in the rest of the resume. Canonical names.
  Set<String> has(Iterable<String> wanted) {
    final targets = {for (final w in wanted) SkillNormalizer.normalize(w)};
    return {...skills.intersection(targets), ...SkillNormalizer.findIn(text, wanted)};
  }
}

/// How well one job fits a job seeker.
class JobMatch {
  const JobMatch({
    required this.job,
    required this.score,
    required this.matched,
    required this.missing,
    this.matchedNice = const [],
    this.titleMatch = false,
    this.locationMatch = false,
  });

  final Job job;

  /// 0-100.
  final int score;

  /// Required skills the seeker has / lacks, as the job writes them.
  final List<String> matched;
  final List<String> missing;

  /// Nice-to-have skills the seeker has.
  final List<String> matchedNice;
  final bool titleMatch;
  final bool locationMatch;
}

/// Scores jobs against a job seeker. Required skills weigh most, nice-to-have
/// skills less, and a matching job title or city adds a small bonus. Fully
/// testable: no AI, no network.
abstract final class JobMatcher {
  static const requiredWeight = 0.65;
  static const niceWeight = 0.20;
  static const titleBonus = 0.10;
  static const locationBonus = 0.05;

  static const _stop = {'and', 'or', 'the', 'a', 'of', 'in', 'for', 'to', 'with', 'sample'};

  static Set<String> _words(String s) => {
    for (final w in s.toLowerCase().split(RegExp(r'[^a-z0-9+#]+')))
      if (w.length > 1 && !_stop.contains(w)) w,
  };

  static JobMatch match(SeekerProfile seeker, Job job) {
    final has = seeker.has([...job.requirements, ...job.niceToHave]);
    bool ok(String s) => has.contains(SkillNormalizer.normalize(s));
    final matched = [
      for (final s in job.requirements)
        if (ok(s)) s,
    ];
    final missing = [
      for (final s in job.requirements)
        if (!ok(s)) s,
    ];
    final nice = [
      for (final s in job.niceToHave)
        if (ok(s)) s,
    ];

    final req = job.requirements.isEmpty ? null : matched.length / job.requirements.length;
    final niceCov = job.niceToHave.isEmpty ? null : nice.length / job.niceToHave.length;
    // When a job lists only one kind of skill, that kind carries both weights.
    final skills = switch ((req, niceCov)) {
      (null, null) => 0.0,
      (final r?, null) => r * (requiredWeight + niceWeight),
      (null, final n?) => n * (requiredWeight + niceWeight),
      (final r?, final n?) => r * requiredWeight + n * niceWeight,
    };
    final titleMatch = _words(seeker.title).intersection(_words(job.title)).isNotEmpty;
    final city = job.location.split(',').first.trim().toLowerCase();
    final locationMatch = city.isNotEmpty && seeker.location.toLowerCase().contains(city);
    final total =
        skills + (titleMatch ? titleBonus : 0) + (locationMatch && skills > 0 ? locationBonus : 0);
    return JobMatch(
      job: job,
      score: (total * 100).round().clamp(0, 100),
      matched: matched,
      missing: missing,
      matchedNice: nice,
      titleMatch: titleMatch,
      locationMatch: locationMatch,
    );
  }

  /// Open jobs ranked best first; jobs with no overlap at all are left out.
  static List<JobMatch> rank(SeekerProfile seeker, Iterable<Job> jobs, {int? limit}) {
    final seen = <String>{};
    final out =
        [
          for (final j in jobs)
            if (j.isOpen && seen.add(j.jobId)) match(seeker, j),
        ].where((m) => m.matched.isNotEmpty || m.matchedNice.isNotEmpty).toList()..sort((a, b) {
          final c = b.score.compareTo(a.score);
          if (c != 0) return c;
          return (b.job.postedAt ?? DateTime(0)).compareTo(a.job.postedAt ?? DateTime(0));
        });
    return limit == null || out.length <= limit ? out : out.sublist(0, limit);
  }
}
