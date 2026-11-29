import 'job.dart';
import 'map_utils.dart';

/// The six tracker statuses from F7, in pipeline order.
enum ApplicationStatus {
  interested('Interested', 'Interested'),
  applied('Applied', 'Applied'),
  underReview('Under Review', 'Reviewing'),
  interviewScheduled('Interview Scheduled', 'Interview'),
  accepted('Accepted', 'Offer'),
  rejected('Rejected', 'Rejected');

  const ApplicationStatus(this.label, this.employerLabel);

  /// Wording in the job seeker's tracker.
  final String label;

  /// Wording on the employer's side.
  final String employerLabel;

  bool get isClosed => this == accepted || this == rejected;

  /// The statuses an employer can choose for an in-app application.
  static const employerChoices = [applied, underReview, interviewScheduled, accepted, rejected];
}

/// `applications` collection document.
///
/// A seeker either tracks an outside job (no [employerId]) or applies in the
/// app to an employer's post: then [employerId], [resumeId] and
/// [resumeSnapshot] are set and the employer manages the status.
class JobApplication {
  const JobApplication({
    required this.applicationId,
    required this.userId,
    required this.jobId,
    required this.jobSnapshot,
    required this.status,
    required this.createdAt,
    this.applicationDate,
    this.interviewDate,
    this.followUpDate,
    this.notes = '',
    this.matchScore,
    this.employerId,
    this.resumeId,
    this.resumeSnapshot,
    this.seekerName = '',
    this.employerNotes = '',
    this.updatedAt,
    this.firstResponseAt,
  });

  final String applicationId;

  /// The job seeker who owns this application.
  final String userId;
  final String jobId;

  /// Copy of the job at the time it was saved, so the tracker still works if
  /// the listing disappears from the API.
  final Job jobSnapshot;
  final ApplicationStatus status;
  final DateTime? applicationDate;
  final DateTime? interviewDate;
  final DateTime? followUpDate;

  /// The seeker's own notes.
  final String notes;

  /// Latest compatibility score for this job, if the user checked it.
  final int? matchScore;
  final DateTime createdAt;

  /// Owner of the job post for in-app applications; null for tracked outside jobs.
  final String? employerId;

  /// The resume the seeker applied with, and a copy of it (`Resume.toMap()`)
  /// taken at that moment, so later edits do not change what was sent.
  final String? resumeId;
  final Map<String, Object?>? resumeSnapshot;
  final String seekerName;

  /// The employer's notes. Shown to the employer; stored on the application.
  final String employerNotes;
  final DateTime? updatedAt;

  /// When the employer first changed the status (for response-time charts).
  final DateTime? firstResponseAt;

  bool get isInApp => employerId != null;

  JobApplication copyWith({
    ApplicationStatus? status,
    DateTime? applicationDate,
    DateTime? interviewDate,
    DateTime? followUpDate,
    bool clearInterviewDate = false,
    bool clearFollowUpDate = false,
    String? notes,
    int? matchScore,
    String? employerNotes,
    DateTime? updatedAt,
    DateTime? firstResponseAt,
  }) => JobApplication(
    applicationId: applicationId,
    userId: userId,
    jobId: jobId,
    jobSnapshot: jobSnapshot,
    status: status ?? this.status,
    applicationDate: applicationDate ?? this.applicationDate,
    interviewDate: clearInterviewDate ? null : interviewDate ?? this.interviewDate,
    followUpDate: clearFollowUpDate ? null : followUpDate ?? this.followUpDate,
    notes: notes ?? this.notes,
    matchScore: matchScore ?? this.matchScore,
    createdAt: createdAt,
    employerId: employerId,
    resumeId: resumeId,
    resumeSnapshot: resumeSnapshot,
    seekerName: seekerName,
    employerNotes: employerNotes ?? this.employerNotes,
    updatedAt: updatedAt ?? this.updatedAt,
    firstResponseAt: firstResponseAt ?? this.firstResponseAt,
  );

  Map<String, Object?> toMap() => {
    'applicationId': applicationId,
    'userId': userId,
    'jobId': jobId,
    'jobSnapshot': jobSnapshot.toMap(),
    'status': status.name,
    'applicationDate': dateToStr(applicationDate),
    'interviewDate': dateToStr(interviewDate),
    'followUpDate': dateToStr(followUpDate),
    'notes': notes,
    'matchScore': matchScore,
    'createdAt': dateToStr(createdAt),
    'employerId': employerId,
    'resumeId': resumeId,
    'resumeSnapshot': resumeSnapshot,
    'seekerName': seekerName,
    'employerNotes': employerNotes,
    'updatedAt': dateToStr(updatedAt),
    'firstResponseAt': dateToStr(firstResponseAt),
  };

  factory JobApplication.fromMap(Map<String, Object?> m) => JobApplication(
    applicationId: str(m['applicationId']),
    userId: str(m['userId']),
    jobId: str(m['jobId']),
    jobSnapshot: Job.fromMap(asMap(m['jobSnapshot'])),
    status: enumOf(ApplicationStatus.values, m['status'], ApplicationStatus.interested),
    applicationDate: dateOrNull(m['applicationDate']),
    interviewDate: dateOrNull(m['interviewDate']),
    followUpDate: dateOrNull(m['followUpDate']),
    notes: str(m['notes']),
    matchScore: intOrNull(m['matchScore']),
    createdAt: dateOf(m['createdAt']),
    employerId: strOrNull(m['employerId']),
    resumeId: strOrNull(m['resumeId']),
    resumeSnapshot: m['resumeSnapshot'] is Map ? asMap(m['resumeSnapshot']) : null,
    seekerName: str(m['seekerName']),
    employerNotes: str(m['employerNotes']),
    updatedAt: dateOrNull(m['updatedAt']),
    firstResponseAt: dateOrNull(m['firstResponseAt']),
  );
}
