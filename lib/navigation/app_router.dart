import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/breakpoints.dart';
import '../features/calendar/calendar_page.dart';
import '../features/customers/customer_detail_page.dart';
import '../features/customers/customers_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/revisions/revisions_page.dart';
import '../features/settings/settings_page.dart';
import 'app_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: DashboardPage(),
          ),
        ),
        GoRoute(
          path: '/customers',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: CustomersPage(),
          ),
          routes: [
            GoRoute(
              path: ':id',
              pageBuilder: (context, state) {
                final id = state.pathParameters['id']!;
                return NoTransitionPage(
                  child: CustomerDetailPage(customerId: id),
                );
              },
            ),
          ],
        ),
        GoRoute(
          path: '/revisions',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: RevisionsPage(),
          ),
        ),
        GoRoute(
          path: '/calendar',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: CalendarPage(),
          ),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (context, state) => const NoTransitionPage(
            child: SettingsPage(),
          ),
        ),
      ],
    ),
  ],
);

class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
}

const List<NavDestination> navDestinations = [
  NavDestination(
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
    path: '/',
  ),
  NavDestination(
    label: 'Clienți',
    icon: Icons.people_outline,
    selectedIcon: Icons.people,
    path: '/customers',
  ),
  NavDestination(
    label: 'Revizii',
    icon: Icons.fact_check_outlined,
    selectedIcon: Icons.fact_check,
    path: '/revisions',
  ),
  NavDestination(
    label: 'Calendar',
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month,
    path: '/calendar',
  ),
  NavDestination(
    label: 'Setări',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    path: '/settings',
  ),
];

int selectedNavIndex(String location) {
  if (location.startsWith('/customers')) return 1;
  if (location.startsWith('/revisions')) return 2;
  if (location.startsWith('/calendar')) return 3;
  if (location.startsWith('/settings')) return 4;
  return 0;
}

String pageTitleForLocation(String location) {
  if (location.startsWith('/customers/')) return 'Detalii client';
  if (location.startsWith('/customers')) return 'Clienți';
  if (location.startsWith('/revisions')) return 'Revizii';
  if (location.startsWith('/calendar')) return 'Calendar';
  if (location.startsWith('/settings')) return 'Setări';
  return 'Dashboard';
}

double contentPaddingFor(BuildContext context) {
  switch (breakpointOf(context)) {
    case AppBreakpoint.mobile:
      return 16;
    case AppBreakpoint.tablet:
      return 24;
    case AppBreakpoint.desktop:
      return 32;
  }
}

/// Brand color used in shell chrome.
const Color brandAccent = AppColors.primaryLight;
