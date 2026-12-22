import 'package:go_router/go_router.dart';

import '../../scanner/presentation/views/scan_review_screen.dart';
import '../../scanner/presentation/views/scanner_screen.dart';
import 'views/customize_screen.dart';
import 'views/pdf_export_screen.dart';
import 'views/resume_editor_screen.dart';
import 'views/resume_preview_screen.dart';
import 'views/template_gallery_screen.dart';

/// Sub-routes of the My Resumes tab (`/resumes/...`).
final resumeRoutes = <RouteBase>[
  GoRoute(path: 'new', builder: (_, _) => const ResumeEditorScreen()),
  GoRoute(path: 'templates', builder: (_, _) => const TemplateGalleryScreen()),
  GoRoute(
    path: 'scan',
    builder: (_, _) => const ScannerScreen(),
    routes: [GoRoute(path: 'review', builder: (_, _) => const ScanReviewScreen())],
  ),
  GoRoute(
    path: ':id/edit',
    builder: (_, s) => ResumeEditorScreen(resumeId: s.pathParameters['id']),
  ),
  GoRoute(
    path: ':id/preview',
    builder: (_, s) => ResumePreviewScreen(resumeId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: ':id/pdf',
    builder: (_, s) => PdfExportScreen(resumeId: s.pathParameters['id']!),
  ),
  GoRoute(
    path: ':id/customize',
    builder: (_, s) => CustomizeScreen(resumeId: s.pathParameters['id']!),
  ),
];
