import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/sprint_label.dart';
import '../features/ai_assistant/presentation/assistant_routes.dart';
import '../features/ai_assistant/presentation/views/assistant_hub_screen.dart';
import '../features/auth/data/account_providers.dart';
import '../features/auth/presentation/auth_routes.dart';
import '../features/employer/presentation/employer_routes.dart';
import '../features/employer/presentation/views/applicants_screen.dart';
import '../features/employer/presentation/views/employer_dashboard_screen.dart';
import '../features/employer/presentation/views/my_jobs_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/jobs/presentation/jobs_routes.dart';
import '../features/jobs/presentation/views/jobs_hub_screen.dart';
import '../features/profile/presentation/profile_routes.dart';
import '../features/profile/presentation/views/notification_settings_screen.dart';
import '../features/profile/presentation/views/profile_screen.dart';
import '../features/resume/presentation/resume_routes.dart';
import '../features/resume/presentation/screens/resume_list_screen.dart';
import '../features/vault/presentation/screens/vault_screen.dart';
import '../shared/domain/domain.dart';
import 'not_found_screen.dart';
import 'routes.dart';
import 'shell/role_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Re-runs route guards whenever the signed-in user or their role changes.
class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    ref.listen(currentUserProvider, (_, _) => notifyListeners());
    ref.listen(currentRoleProvider, (_, _) => notifyListeners());
  }
}

/// Route protection:
/// - private screens need a signed-in user;
/// - signed-in users skip the access screens and land on their role's home;
/// - each role is kept out of the other role's areas.
/// While the role is still loading (or a new account is being created) the
/// router waits instead of guessing.
String? authRedirect({required bool signedIn, required String location, UserRole? role}) {
  final isPublic = Routes.public.contains(location);
  if (location == Routes.splash) return null;
  if (!signedIn) return isPublic ? null : Routes.login;
  if (role == null) return null;
  if (isPublic) return Routes.homeFor(role);
  if (role == UserRole.seeker && Routes.isEmployerOnly(location)) return Routes.home;
  if (role == UserRole.employer && Routes.isSeekerOnly(location)) return Routes.dashboard;
  return null;
}

GoRoute _tab(String path, Widget screen, [List<RouteBase> routes = const []]) =>
    GoRoute(path: path, builder: (_, _) => screen, routes: routes);

/// Placeholder for a tab that is built in [sprint].
Widget _soon(String title, IconData icon, int sprint) =>
    SprintPlaceholderScreen(title: title, sprint: sprint, icon: icon);

/// App router. Branch order is fixed: the role shells map their tabs onto
/// these indexes (see [RoleShell]). Members replace their own tab lines.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SessionRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (_, state) {
      if (ref.read(authStateProvider).isLoading) return null;
      return authRedirect(
        signedIn: ref.read(currentUserProvider) != null,
        location: state.uri.path,
        role: ref.read(currentRoleProvider),
      );
    },
    errorBuilder: (_, state) => NotFoundScreen(location: state.uri.path),
    routes: [
      ...authRoutes,
      // Full-screen routes for both roles. Vault (Lawk) is finished in Sprint 3;
      // notification settings move to Lawk's notifications feature in Sprint 4.
      GoRoute(path: Routes.vault, builder: (_, _) => const VaultScreen()),
      GoRoute(
        path: Routes.notificationSettings,
        builder: (_, _) => const NotificationSettingsScreen(),
      ),
      // Chat (Lawk, Sprint 2): the job seeker's inbox.
      GoRoute(path: Routes.inbox, builder: (_, _) => _soon('Messages', Icons.forum_outlined, 2)),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => RoleShell(navigationShell: shell),
        branches: [
          // 0-3: job seeker tabs.
          StatefulShellBranch(routes: [_tab(Routes.home, const HomeScreen())]),
          // My Resumes: Pasha.
          StatefulShellBranch(
            routes: [_tab(Routes.resumes, const ResumeListScreen(), resumeRoutes)],
          ),
          // AI Career Assistant: Hananeh.
          StatefulShellBranch(
            routes: [_tab(Routes.assistant, const AssistantHubScreen(), assistantRoutes)],
          ),
          // Jobs: Fatemeh.
          StatefulShellBranch(routes: [_tab(Routes.jobs, const JobsHubScreen(), jobsRoutes)]),
          // 4: Profile, both roles (Hananeh).
          StatefulShellBranch(routes: [_tab(Routes.profile, const ProfileScreen(), profileRoutes)]),
          // 5-8: employer tabs (Fatemeh; Messages: Lawk).
          StatefulShellBranch(
            routes: [
              _tab(Routes.dashboard, const EmployerDashboardScreen(), employerDashboardRoutes),
            ],
          ),
          StatefulShellBranch(
            routes: [_tab(Routes.myJobs, const MyJobsScreen(), myJobsRoutes)],
          ),
          StatefulShellBranch(
            routes: [_tab(Routes.applicants, const ApplicantsScreen(), applicantsRoutes)],
          ),
          StatefulShellBranch(
            routes: [_tab(Routes.messages, _soon('Messages', Icons.forum_outlined, 2))],
          ),
        ],
      ),
    ],
  );
});
