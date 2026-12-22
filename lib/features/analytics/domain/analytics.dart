import '../../../shared/domain/domain.dart';

/// Applications per week, oldest first.
class WeekCount {
  const WeekCount(this.weekStart, this.count);

  /// Monday of the week.
  final DateTime weekStart;
  final int count;
}

DateTime _monday(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

/// The last [weeks] weeks up to [now], counting [dates] in each.
List<WeekCount> weeklyCounts(Iterable<DateTime> dates, DateTime now, {int weeks = 8}) {
  final first = _monday(now).subtract(Duration(days: 7 * (weeks - 1)));
  final counts = List<int>.filled(weeks, 0);
  for (final d in dates) {
    final i = _monday(d).difference(first).inDays ~/ 7;
    if (i >= 0 && i < weeks) counts[i]++;
  }
  return [for (var i = 0; i < weeks; i++) WeekCount(first.add(Duration(days: 7 * i)), counts[i])];
}

double? _averageDays(Iterable<(DateTime, DateTime)> pairs) {
  final days = [for (final (a, b) in pairs) b.difference(a).inHours / 24].where((d) => d >= 0);
  if (days.isEmpty) return null;
  return days.reduce((x, y) => x + y) / days.length;
}

/// Compares the last 4 weeks with the 4 before them, in words.
String _trend(List<WeekCount> weeks, String noun) {
  final recent = weeks.skip(weeks.length - 4).fold<int>(0, (s, w) => s + w.count);
  final before = weeks.take(weeks.length - 4).fold<int>(0, (s, w) => s + w.count);
  if (recent == 0 && before == 0) return 'No $noun in the last 8 weeks.';
  if (recent > before) {
    return 'More $noun in the last 4 weeks ($recent) than the 4 before ($before).';
  }
  if (recent < before) {
    return 'Fewer $noun in the last 4 weeks ($recent) than the 4 before ($before).';
  }
  return 'About the same number of $noun as the 4 weeks before ($recent).';
}

/// Job seeker statistics (Task 4.5): status breakdown, applications over
/// time, response rate and average days to the first response.
class SeekerAnalytics {
  const SeekerAnalytics({
    required this.byStatus,
    required this.weekly,
    required this.submitted,
    required this.responded,
    required this.averageDaysToResponse,
    required this.summary,
  });

  final Map<ApplicationStatus, int> byStatus;
  final List<WeekCount> weekly;

  /// Applications actually sent (not only "Interested").
  final int submitted;

  /// Sent applications that got any answer from the employer.
  final int responded;
  final double? averageDaysToResponse;

  /// Short text about trends, shown under the charts.
  final List<String> summary;

  int get total => byStatus.values.fold(0, (s, n) => s + n);

  /// 0-100.
  int get responseRate => submitted == 0 ? 0 : (responded * 100 / submitted).round();

  static bool _responded(JobApplication a) =>
      a.firstResponseAt != null ||
      const {
        ApplicationStatus.underReview,
        ApplicationStatus.interviewScheduled,
        ApplicationStatus.accepted,
        ApplicationStatus.rejected,
      }.contains(a.status);

  static SeekerAnalytics from(List<JobApplication> apps, DateTime now) {
    final by = <ApplicationStatus, int>{};
    for (final a in apps) {
      by[a.status] = (by[a.status] ?? 0) + 1;
    }
    final sent = apps.where((a) => a.status != ApplicationStatus.interested).toList();
    final weekly = weeklyCounts([for (final a in sent) a.applicationDate ?? a.createdAt], now);
    final responded = sent.where(_responded).length;
    final avg = _averageDays([
      for (final a in sent)
        if (a.firstResponseAt != null) (a.applicationDate ?? a.createdAt, a.firstResponseAt!),
    ]);
    final rate = sent.isEmpty ? 0 : (responded * 100 / sent.length).round();
    final summary = <String>[
      if (apps.isEmpty) 'Add jobs to the tracker to see your statistics here.',
      if (apps.isNotEmpty) _trend(weekly, 'applications'),
      if (sent.isNotEmpty) 'Employers answered $responded of ${sent.length} applications ($rate%).',
      if (avg != null) 'The first answer came after ${avg.toStringAsFixed(1)} days on average.',
      if ((by[ApplicationStatus.interviewScheduled] ?? 0) > 0)
        '${by[ApplicationStatus.interviewScheduled]} application(s) reached the interview stage.',
    ];
    return SeekerAnalytics(
      byStatus: by,
      weekly: weekly,
      submitted: sent.length,
      responded: responded,
      averageDaysToResponse: avg,
      summary: summary,
    );
  }
}

/// One step of the hiring funnel.
class FunnelStep {
  const FunnelStep(this.label, this.count);

  final String label;
  final int count;
}

/// Employer statistics (Task 4.5): applicants per job, status funnel, new
/// applicants per week and time to the first response.
class EmployerAnalytics {
  const EmployerAnalytics({
    required this.perJob,
    required this.funnel,
    required this.weekly,
    required this.averageDaysToResponse,
    required this.waiting,
    required this.summary,
  });

  /// Job title and number of applicants, most first.
  final List<(String, int)> perJob;
  final List<FunnelStep> funnel;
  final List<WeekCount> weekly;
  final double? averageDaysToResponse;

  /// Applicants still at "Applied" (nobody has answered yet).
  final int waiting;
  final List<String> summary;

  static EmployerAnalytics from(List<Job> posts, List<JobApplication> apps, DateTime now) {
    final perJob = [for (final j in posts) (j.title, apps.where((a) => a.jobId == j.jobId).length)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    int atLeast(Set<ApplicationStatus> s) => apps.where((a) => s.contains(a.status)).length;
    const reviewed = {
      ApplicationStatus.underReview,
      ApplicationStatus.interviewScheduled,
      ApplicationStatus.accepted,
      ApplicationStatus.rejected,
    };
    final funnel = [
      FunnelStep('Applied', apps.length),
      FunnelStep('Reviewed', atLeast(reviewed)),
      FunnelStep(
        'Interview',
        atLeast({ApplicationStatus.interviewScheduled, ApplicationStatus.accepted}),
      ),
      FunnelStep('Offer', atLeast({ApplicationStatus.accepted})),
    ];
    final weekly = weeklyCounts([for (final a in apps) a.createdAt], now);
    final avg = _averageDays([
      for (final a in apps)
        if (a.firstResponseAt != null) (a.createdAt, a.firstResponseAt!),
    ]);
    final waiting = apps.where((a) => a.status == ApplicationStatus.applied).length;
    final busiest = perJob.isEmpty || perJob.first.$2 == 0 ? null : perJob.first;
    return EmployerAnalytics(
      perJob: perJob,
      funnel: funnel,
      weekly: weekly,
      averageDaysToResponse: avg,
      waiting: waiting,
      summary: [
        if (apps.isEmpty) 'No applicants yet. Share your posts to get the first ones.',
        if (apps.isNotEmpty) _trend(weekly, 'applicants'),
        if (busiest != null) '"${busiest.$1}" has the most applicants (${busiest.$2}).',
        if (avg != null) 'You answer after ${avg.toStringAsFixed(1)} days on average.',
        if (waiting > 0) '$waiting applicant(s) are still waiting for a first answer.',
      ],
    );
  }
}
