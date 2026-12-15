import 'package:go_router/go_router.dart';

import 'views/applicant_details_screen.dart';
import 'views/job_post_details_screen.dart';
import 'views/job_post_form_screen.dart';

/// Sub-routes of the employer tabs (Fatemeh). Employer analytics are added
/// in Sprint 4.
final employerDashboardRoutes = <RouteBase>[];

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
