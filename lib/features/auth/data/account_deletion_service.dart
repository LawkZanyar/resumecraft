import '../../../shared/domain/domain.dart';

/// Deletes everything that belongs to a user: cloud data in every collection,
/// then the profile, then the authentication account.
class AccountDeletionService {
  AccountDeletionService({
    required this.auth,
    required this.profiles,
    required this.resumes,
    required this.applications,
    required this.jobs,
    required this.interviews,
    this.extraSteps = const [],
  });

  final AuthRepository auth;
  final ProfileRepository profiles;
  final ResumeRepository resumes;
  final ApplicationRepository applications;
  final JobRepository jobs;
  final InterviewRepository interviews;

  /// Additional cleanup added by later phases (vault files, reminders).
  final List<Future<Result<void>> Function(String userId)> extraSteps;

  /// [password] confirms the user's identity before anything is deleted.
  Future<Result<void>> deleteEverything(String password) async {
    final user = auth.currentUser;
    if (user == null) return const Result.err(Failure.auth('Not signed in.'));
    final reauth = await auth.reauthenticate(password);
    if (!reauth.isOk) return reauth;

    final steps = <Future<Result<void>> Function()>[
      () => resumes.deleteAllForUser(user.uid),
      () => applications.deleteAllForUser(user.uid),
      () => jobs.deleteAllForUser(user.uid),
      () => interviews.deleteAllForUser(user.uid),
      for (final extra in extraSteps) () => extra(user.uid),
      () => profiles.deleteProfile(user.uid),
    ];
    for (final step in steps) {
      final r = await step();
      if (!r.isOk) return r;
    }
    return auth.deleteAccount();
  }
}
