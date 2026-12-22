import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../applications/data/application_providers.dart';
import '../../interview/data/interview_providers.dart';
import '../../jobs/data/jobs_providers.dart';
import '../../notifications/data/notification_providers.dart';
import '../../resume/data/resume_providers.dart';
import '../../vault/data/vault_providers.dart';
import 'account_deletion_service.dart';
import 'account_providers.dart';

/// Deletes the account and all of the user's data (Task 2.5).
final accountDeletionProvider = Provider<AccountDeletionService>(
  (ref) => AccountDeletionService(
    auth: ref.watch(authRepositoryProvider),
    profiles: ref.watch(profileRepositoryProvider),
    resumes: ref.watch(resumeRepositoryProvider),
    applications: ref.watch(applicationRepositoryProvider),
    jobs: ref.watch(jobRepositoryProvider),
    interviews: ref.watch(interviewRepositoryProvider),
    // Local encrypted vault files and key (Task 3.5).
    extraSteps: [
      (_) => ref.read(vaultRepositoryProvider).deleteAll(),
      // Scheduled reminders and their records (Task 4.1).
      (uid) => ref.read(reminderSchedulerProvider).deleteAll(uid),
    ],
  ),
);
