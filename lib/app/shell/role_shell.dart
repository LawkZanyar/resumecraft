import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/responsive.dart';
import '../../features/auth/data/account_providers.dart';
import '../../features/chat/presentation/viewmodels/chat_view_models.dart';
import '../../shared/domain/domain.dart';

/// One tab of a role's bottom navigation, pointing at a router branch.
class ShellTab {
  const ShellTab(
    this.branch,
    this.icon,
    this.selectedIcon,
    this.label, {
    this.tooltip,
    this.showUnread = false,
  });

  final int branch;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String? tooltip;

  /// Shows the number of unread chat messages on this tab.
  final bool showUnread;
}

/// Chooses the navigation shell for the signed-in user's role. The router
/// has one branch per tab of both roles (see router.dart for the order).
class RoleShell extends ConsumerWidget {
  const RoleShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Signing out: remove the tabs at once (the router then shows the login
    // screen), so their screens do not rebuild for a user who is gone.
    if (ref.watch(currentUserIdProvider) == null) return const SizedBox.shrink();
    final role = ref.watch(currentRoleProvider);
    return role == UserRole.employer
        ? EmployerShell(navigationShell: navigationShell)
        : SeekerShell(navigationShell: navigationShell);
  }
}

/// Job seeker: Home, My Resumes, AI Assistant, Jobs, Profile.
class SeekerShell extends StatelessWidget {
  const SeekerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const tabs = [
    ShellTab(0, Icons.home_outlined, Icons.home_rounded, 'Home'),
    ShellTab(
      1,
      Icons.description_outlined,
      Icons.description_rounded,
      'Resumes',
      tooltip: 'My Resumes',
    ),
    ShellTab(2, Icons.auto_awesome_outlined, Icons.auto_awesome, 'Assistant'),
    ShellTab(3, Icons.work_outline_rounded, Icons.work_rounded, 'Jobs'),
    ShellTab(4, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) => TabShell(navigationShell: navigationShell, tabs: tabs);
}

/// Employer: Dashboard, My Jobs, Applicants, Messages, Profile.
class EmployerShell extends StatelessWidget {
  const EmployerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const tabs = [
    ShellTab(5, Icons.dashboard_outlined, Icons.dashboard_rounded, 'Dashboard'),
    ShellTab(6, Icons.work_outline_rounded, Icons.work_rounded, 'My Jobs'),
    ShellTab(7, Icons.people_outline_rounded, Icons.people_rounded, 'Applicants'),
    ShellTab(8, Icons.forum_outlined, Icons.forum_rounded, 'Messages', showUnread: true),
    ShellTab(4, Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) => TabShell(navigationShell: navigationShell, tabs: tabs);
}

/// Bottom navigation over a set of [tabs]. Each tab keeps its own stack.
class TabShell extends ConsumerWidget {
  const TabShell({super.key, required this.navigationShell, required this.tabs});

  final StatefulNavigationShell navigationShell;
  final List<ShellTab> tabs;

  Widget _icon(IconData icon, bool showUnread, int unread) => showUnread && unread > 0
      ? Badge(label: Text(unread > 99 ? '99+' : '$unread'), child: Icon(icon))
      : Icon(icon);

  void _select(int i) {
    final branch = tabs[i].branch;
    navigationShell.goBranch(branch, initialLocation: branch == navigationShell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider);
    final current = tabs.indexWhere((t) => t.branch == navigationShell.currentIndex);
    final selected = current < 0 ? 0 : current;
    // Landscape phones and tablets: the tabs move to a rail on the left, so
    // the content keeps the full height.
    if (useSideNavigation(context)) {
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: NavigationRail(
                key: const Key('shell_rail'),
                selectedIndex: selected,
                labelType: NavigationRailLabelType.all,
                groupAlignment: 0,
                destinations: [
                  for (final t in tabs)
                    NavigationRailDestination(
                      icon: Tooltip(
                        message: t.tooltip ?? t.label,
                        child: _icon(t.icon, t.showUnread, unread),
                      ),
                      selectedIcon: _icon(t.selectedIcon, t.showUnread, unread),
                      label: Text(t.label),
                    ),
                ],
                onDestinationSelected: _select,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        key: const Key('shell_bottom_bar'),
        selectedIndex: selected,
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: _icon(t.icon, t.showUnread, unread),
              selectedIcon: _icon(t.selectedIcon, t.showUnread, unread),
              label: t.label,
              tooltip: t.tooltip,
            ),
        ],
        onDestinationSelected: _select,
      ),
    );
  }
}
