import 'package:go_router/go_router.dart';

import '../../analytics/presentation/views/employer_analytics_screen.dart';
import 'views/applicant_details_screen.dart';
import 'views/job_post_details_screen.dart';
import 'views/job_post_form_screen.dart';

/// Sub-routes of the employer tabs (Fatemeh).
/// `/dashboard/analytics`.
final employerDashboardRoutes = <RouteBase>[
  GoRoute(path: 'analytics', builder: (_, _) => const EmployerAnalyticsScreen()),
];

/// `/my-jobs/new`, `/my-jobs/:id`, `/my-jobs/:id/edit`.
final myJobsRoutes = <RouteBase>[
  GoRoute(path: 'new', builder: (_, _) => const JobPostFormScreen()),
  GoRoute(
    path: ':id',
    builder: (_, s) => JobPostDetailsScreen(jobId: s.pathParameters['id']!),
    routes: [
      GoRoute(
        path: 'edit',
        builder: (_, s) => JobPostFormScreen(jobId: s.pathParameters['id']!),
      ),
    ],
  ),
];

/// `/applicants/:id`.
final applicantsRoutes = <RouteBase>[
  GoRoute(
    path: ':id',
    builder: (_, s) => ApplicantDetailsScreen(applicationId: s.pathParameters['id']!),
  ),
];
