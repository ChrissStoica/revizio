import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/breakpoints.dart';
import '../features/auth/forgot_password_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/register_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/contracts/service_contracts_page.dart';
import '../features/customers/customer_detail_page.dart';
import '../features/customers/customers_page.dart';
import '../features/customers/tracked_service_detail_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/locations/company_locations_page.dart';
import '../features/locations/location_detail_page.dart';
import '../features/marketplace/marketplace_provider_detail_page.dart';
import '../features/marketplace/marketplace_search_page.dart';
import '../features/notifications/notifications_inbox_page.dart';
import '../features/revisions/revisions_page.dart';
import '../features/service_requests/service_requests_inbox_page.dart';
import '../features/settings/settings_page.dart';
import '../providers/auth_providers.dart';
import '../providers/workspace_providers.dart';
import 'app_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

bool _isAuthRoute(String location) {
  return location == '/login' ||
      location == '/register' ||
      location == '/forgot-password';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ref.watch(authRefreshProvider);
  ref.listen<int>(authTickProvider, (_, _) {
    refresh.value = ref.read(authTickProvider);
  });
  ref.listen<WorkspaceMode>(workspaceModeProvider, (_, _) {
    refresh.value = ref.read(authTickProvider);
  });

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final cloud = ref.read(supabaseConfiguredProvider);
      if (!cloud) return null;

      final loggedIn =
          ref.read(authRepositoryProvider).currentSession != null;
      final loc = state.matchedLocation;
      final onAuth = _isAuthRoute(loc);

      if (!loggedIn && !onAuth) return '/login';
      if (loggedIn && onAuth) return '/';

      final mode = ref.read(workspaceModeProvider);
      final canProvider = ref.read(canUseProviderWorkspaceProvider);
      final canBeneficiary = ref.read(canUseBeneficiaryWorkspaceProvider);

      if (mode == WorkspaceMode.beneficiary || !canProvider) {
        if (loc.startsWith('/customers')) {
          return canBeneficiary ? '/locations' : '/';
        }
      }
      if (mode == WorkspaceMode.provider || !canBeneficiary) {
        if (loc == '/locations' || loc.startsWith('/locations/')) {
          // Allow location detail only in beneficiary workspace.
          if (!canBeneficiary || mode != WorkspaceMode.beneficiary) {
            return canProvider ? '/customers' : '/';
          }
        }
        if (loc == '/marketplace' || loc.startsWith('/marketplace/')) {
          return canProvider ? '/customers' : '/';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: LoginPage(),
        ),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: RegisterPage(),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: ForgotPasswordPage(),
        ),
      ),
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
                routes: [
                  GoRoute(
                    path: 'services/:serviceId',
                    pageBuilder: (context, state) {
                      final customerId = state.pathParameters['id']!;
                      final serviceId = state.pathParameters['serviceId']!;
                      return NoTransitionPage(
                        child: TrackedServiceDetailPage(
                          customerId: customerId,
                          serviceId: serviceId,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/locations',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: CompanyLocationsPage(),
            ),
            routes: [
              GoRoute(
                path: ':id',
                pageBuilder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return NoTransitionPage(
                    child: LocationDetailPage(locationId: id),
                  );
                },
                routes: [
                  GoRoute(
                    path: 'services/:serviceId',
                    pageBuilder: (context, state) {
                      final locationId = state.pathParameters['id']!;
                      final serviceId = state.pathParameters['serviceId']!;
                      return NoTransitionPage(
                        child: TrackedServiceDetailPage(
                          locationId: locationId,
                          serviceId: serviceId,
                        ),
                      );
                    },
                  ),
                ],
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
            path: '/contracts',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ServiceContractsPage(),
            ),
          ),
          GoRoute(
            path: '/marketplace',
            pageBuilder: (context, state) {
              final q = state.uri.queryParameters;
              return NoTransitionPage(
                child: MarketplaceSearchPage(
                  trackedServiceId: q['trackedServiceId'],
                  locationId: q['locationId'],
                ),
              );
            },
            routes: [
              GoRoute(
                path: 'providers/:companyId',
                pageBuilder: (context, state) {
                  final companyId = state.pathParameters['companyId']!;
                  final q = state.uri.queryParameters;
                  return NoTransitionPage(
                    child: MarketplaceProviderDetailPage(
                      providerCompanyId: companyId,
                      trackedServiceId: q['trackedServiceId'],
                      locationId: q['locationId'],
                    ),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: '/service-requests',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ServiceRequestsInboxPage(),
            ),
          ),
          GoRoute(
            path: '/notifications',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: NotificationsInboxPage(),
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
});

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

List<NavDestination> navDestinationsFor(WorkspaceMode mode) {
  if (mode == WorkspaceMode.beneficiary) {
    return const [
      NavDestination(
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        path: '/',
      ),
      NavDestination(
        label: 'Locații',
        icon: Icons.place_outlined,
        selectedIcon: Icons.place,
        path: '/locations',
      ),
      NavDestination(
        label: 'Scadențe',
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
        label: 'Contracte',
        icon: Icons.description_outlined,
        selectedIcon: Icons.description,
        path: '/contracts',
      ),
      NavDestination(
        label: 'Setări',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        path: '/settings',
      ),
    ];
  }

  return const [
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
      label: 'Cereri',
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox,
      path: '/service-requests',
    ),
    NavDestination(
      label: 'Contracte',
      icon: Icons.description_outlined,
      selectedIcon: Icons.description,
      path: '/contracts',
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
}

/// Legacy constant for tests / callers that expect a fixed list (provider).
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
    label: 'Cereri',
    icon: Icons.inbox_outlined,
    selectedIcon: Icons.inbox,
    path: '/service-requests',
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

int selectedNavIndex(String location, {WorkspaceMode mode = WorkspaceMode.provider}) {
  final destinations = navDestinationsFor(mode);
  for (var i = 0; i < destinations.length; i++) {
    final path = destinations[i].path;
    if (path == '/') {
      if (location == '/' || location.isEmpty) return i;
      continue;
    }
    if (location == path || location.startsWith('$path/')) return i;
  }
  return 0;
}

String pageTitleForLocation(
  String location, {
  WorkspaceMode mode = WorkspaceMode.provider,
}) {
  if (location.contains('/services/')) return 'Detalii serviciu';
  if (location.startsWith('/locations/')) return 'Detalii locație';
  if (location.startsWith('/locations')) return 'Locații';
  if (location.startsWith('/customers/')) return 'Detalii client';
  if (location.startsWith('/customers')) return 'Clienți';
  if (location.startsWith('/revisions')) {
    return mode == WorkspaceMode.beneficiary ? 'Scadențe' : 'Revizii';
  }
  if (location.startsWith('/calendar')) return 'Calendar';
  if (location.startsWith('/contracts')) return 'Contracte';
  if (location.startsWith('/marketplace')) return 'Marketplace';
  if (location.startsWith('/service-requests')) return 'Cereri servicii';
  if (location.startsWith('/notifications')) return 'Notificări';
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
