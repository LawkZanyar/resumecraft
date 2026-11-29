import '../shared/domain/entities/user_profile.dart';

/// Route paths for every screen, shared by all members.
/// Features register their screens for these paths in their own route files.
abstract final class Routes {
  // Access.
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const resetPassword = '/reset-password';

  // Job seeker tabs.
  static const home = '/home';
  static const resumes = '/resumes';
  static const assistant = '/assistant';
  static const jobs = '/jobs';

  // Employer tabs.
  static const dashboard = '/dashboard';
  static const myJobs = '/my-jobs';
  static const applicants = '/applicants';
  static const messages = '/messages';

  // Shared tab: both roles.
  static const profile = '/profile';

  // My Resumes (Pasha).
  static const resumeNew = '/resumes/new';
  static const templates = '/resumes/templates';
  static const scanner = '/resumes/scan';
  static const scanReview = '/resumes/scan/review';
  static String resumeEdit(String id) => '/resumes/$id/edit';
  static String resumePreview(String id) => '/resumes/$id/preview';
  static String resumeCustomize(String id) => '/resumes/$id/customize';
  static String resumePdf(String id) => '/resumes/$id/pdf';

  // AI Career Assistant (Hananeh).
  static const aiConsent = '/assistant/consent';
  static const improveResume = '/assistant/improve';
  static const analysis = '/assistant/analysis';
  static const skills = '/assistant/skills';
  static const voice = '/assistant/voice';
  static const voiceReview = '/assistant/voice/review';
  static const interview = '/assistant/interview';
  static const interviewSession = '/assistant/interview/session';
  static const interviewReport = '/assistant/interview/report';
  static const interviewHistory = '/assistant/interview/history';

  // Jobs and tracker (Fatemeh).
  static const jobSearch = '/jobs/search';
  static const savedJobs = '/jobs/saved';
  static const nearbyJobs = '/jobs/nearby';
  static const jobDeck = '/jobs/deck';
  static const recommendedJobs = '/jobs/recommended';
  static const tracker = '/jobs/tracker';
  static const trackerStats = '/jobs/tracker/stats';
  static String jobDetails(String id) => '/jobs/view/$id';
  static String compatibility(String id) => '/jobs/view/$id/compatibility';
  static String applicationDetails(String id) => '/jobs/tracker/$id';

  // Employer (Fatemeh).
  static const jobPostNew = '/my-jobs/new';
  static String jobPostDetails(String id) => '/my-jobs/$id';
  static String jobPostEdit(String id) => '/my-jobs/$id/edit';
  static String applicantDetails(String id) => '/applicants/$id';
  static const employerAnalytics = '/dashboard/analytics';

  // Profile (Hananeh; company details by Fatemeh).
  static const editProfile = '/profile/edit';
  static const settings = '/profile/settings';
  static const companyProfile = '/profile/company';

  // Chat (Lawk). Job seekers open their inbox from Home and applications.
  static const inbox = '/inbox';
  static String chat(String conversationId) => '/chat/$conversationId';

  // Account, notifications and vault (Lawk).
  static const deleteAccount = '/account/delete';
  static const notificationSettings = '/notifications/settings';
  static const reminders = '/notifications/reminders';
  static const vault = '/vault';
  static const biometricSettings = '/vault/biometrics';
  static String vaultItem(String id) => '/vault/item/$id';

  /// Routes reachable without signing in.
  static const public = {splash, onboarding, login, register, resetPassword};

  /// Areas only one role may open. Everything else is shared.
  static const seekerOnly = [home, resumes, assistant, jobs, inbox];
  static const employerOnly = [dashboard, myJobs, applicants, messages];

  /// The first screen after sign-in for each role.
  static String homeFor(UserRole role) => role == UserRole.employer ? dashboard : home;

  static bool _under(String location, List<String> roots) =>
      roots.any((r) => location == r || location.startsWith('$r/'));

  static bool isSeekerOnly(String location) => _under(location, seekerOnly);
  static bool isEmployerOnly(String location) => _under(location, employerOnly);
}
