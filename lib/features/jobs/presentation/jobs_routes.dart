import 'package:go_router/go_router.dart';

import '../../ai_assistant/presentation/views/compatibility_screen.dart';
import '../../applications/presentation/views/application_details_screen.dart';
import '../../applications/presentation/views/stats_screen.dart';
import '../../applications/presentation/views/tracker_screen.dart';
import '../../recommendations/presentation/views/recommended_jobs_screen.dart';
import 'views/job_deck_screen.dart';
import 'views/job_details_screen.dart';
import 'views/job_search_screen.dart';
import 'views/nearby_jobs_screen.dart';
import 'views/saved_jobs_screen.dart';

/// Sub-routes of the Jobs tab (`/jobs/...`).
final jobsRoutes = <RouteBase>[
  GoRoute(path: 'search', builder: (_, _) => const JobSearchScreen()),
  GoRoute(path: 'saved', builder: (_, _) => const SavedJobsScreen()),
  GoRoute(path: 'nearby', builder: (_, _) => const NearbyJobsScreen()),
  GoRoute(path: 'deck', builder: (_, _) => const JobDeckScreen()),
  GoRoute(path: 'recommended', builder: (_, _) => const RecommendedJobsScreen()),
  GoRoute(
    path: 'view/:id',
    builder: (_, s) => JobDetailsScreen(jobId: s.pathParameters['id']!),
    routes: [
      GoRoute(
        path: 'compatibility',
        builder: (_, s) => CompatibilityScreen(jobId: s.pathParameters['id']!),
      ),
    ],
  ),
  GoRoute(
    path: 'tracker',
    builder: (_, _) => const TrackerScreen(),
    routes: [
      GoRoute(path: 'stats', builder: (_, _) => const StatsScreen()),
      GoRoute(
        path: ':id',
        builder: (_, s) => ApplicationDetailsScreen(applicationId: s.pathParameters['id']!),
      ),
    ],
  ),
];
