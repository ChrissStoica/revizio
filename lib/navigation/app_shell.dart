import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_error_mapper.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/breakpoints.dart';
import '../providers/app_providers.dart';
import '../providers/auth_providers.dart';
import '../providers/workspace_providers.dart';
import 'app_router.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.toString();
    final mode = ref.watch(workspaceModeProvider);
    final destinations = navDestinationsFor(mode);
    final selected = selectedNavIndex(location, mode: mode);
    final bp = breakpointOf(context);
    final profile = ref.watch(currentProfileProvider).value;
    final company = ref.watch(currentCompanyProvider).value;
    final canSwitch = ref.watch(canSwitchWorkspaceProvider);
    final userName = profile?.fullName.trim().isNotEmpty == true
        ? profile!.fullName
        : 'Utilizator';
    final companyName = company?.name.trim().isNotEmpty == true
        ? company!.name
        : 'Firma ta';
    final initials = _initialsFor(userName);
    final title = pageTitleForLocation(location, mode: mode);

    switch (bp) {
      case AppBreakpoint.desktop:
        return _DesktopShell(
          selected: selected,
          title: title,
          destinations: destinations,
          userName: userName,
          companyName: companyName,
          initials: initials,
          mode: mode,
          canSwitchWorkspace: canSwitch,
          child: _BusinessBody(child: child),
        );
      case AppBreakpoint.tablet:
        return _TabletShell(
          selected: selected,
          title: title,
          destinations: destinations,
          initials: initials,
          mode: mode,
          canSwitchWorkspace: canSwitch,
          child: _BusinessBody(child: child),
        );
      case AppBreakpoint.mobile:
        return _MobileShell(
          selected: selected,
          title: title,
          destinations: destinations,
          initials: initials,
          mode: mode,
          canSwitchWorkspace: canSwitch,
          child: _BusinessBody(child: child),
        );
    }
  }
}

String _initialsFor(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty || parts.first.isEmpty) return 'R';
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

Future<void> performLogout(WidgetRef ref) async {
  try {
    await ref.read(authRepositoryProvider).signOut();
  } catch (e) {
    // Router still reacts if session clears; surface a soft message if needed.
    debugPrint(mapAuthErrorToMessage(e));
  }
}

void _onNavTap(
  BuildContext context,
  int index,
  List<NavDestination> destinations,
) {
  final path = destinations[index].path;
  if (GoRouterState.of(context).uri.toString() != path) {
    context.go(path);
  }
}

class _BusinessBody extends ConsumerWidget {
  const _BusinessBody({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(businessLoadingProvider);
    final saving = ref.watch(appStateProvider).saving;

    return Column(
      children: [
        if (loading || saving)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(child: child),
      ],
    );
  }
}

class _DesktopShell extends StatelessWidget {
  const _DesktopShell({
    required this.selected,
    required this.title,
    required this.destinations,
    required this.userName,
    required this.companyName,
    required this.initials,
    required this.mode,
    required this.canSwitchWorkspace,
    required this.child,
  });

  final int selected;
  final String title;
  final List<NavDestination> destinations;
  final String userName;
  final String companyName;
  final String initials;
  final WorkspaceMode mode;
  final bool canSwitchWorkspace;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            selected: selected,
            destinations: destinations,
            extended: true,
            userName: userName,
            companyName: companyName,
            initials: initials,
          ),
          Expanded(
            child: Column(
              children: [
                _TopBar(
                  title: title,
                  initials: initials,
                  mode: mode,
                  canSwitchWorkspace: canSwitchWorkspace,
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletShell extends StatelessWidget {
  const _TabletShell({
    required this.selected,
    required this.title,
    required this.destinations,
    required this.initials,
    required this.mode,
    required this.canSwitchWorkspace,
    required this.child,
  });

  final int selected;
  final String title;
  final List<NavDestination> destinations;
  final String initials;
  final WorkspaceMode mode;
  final bool canSwitchWorkspace;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selected,
            onDestinationSelected: (i) =>
                _onNavTap(context, i, destinations),
            backgroundColor: AppColors.sidebarBg,
            indicatorColor: AppColors.sidebarActive.withValues(alpha: 0.2),
            selectedIconTheme:
                const IconThemeData(color: AppColors.sidebarActive),
            unselectedIconTheme:
                const IconThemeData(color: AppColors.sidebarText),
            selectedLabelTextStyle: const TextStyle(
              color: AppColors.sidebarActive,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelTextStyle: const TextStyle(
              color: AppColors.sidebarText,
              fontSize: 12,
            ),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: _BrandMark(compact: true),
            ),
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: Text(d.label),
                ),
            ],
          ),
          Expanded(
            child: Column(
              children: [
                _TopBar(
                  title: title,
                  initials: initials,
                  mode: mode,
                  canSwitchWorkspace: canSwitchWorkspace,
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileShell extends StatelessWidget {
  const _MobileShell({
    required this.selected,
    required this.title,
    required this.destinations,
    required this.initials,
    required this.mode,
    required this.canSwitchWorkspace,
    required this.child,
  });

  final int selected;
  final String title;
  final List<NavDestination> destinations;
  final String initials;
  final WorkspaceMode mode;
  final bool canSwitchWorkspace;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (canSwitchWorkspace)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _WorkspaceSwitch(mode: mode, compact: true),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) => _onNavTap(context, i, destinations),
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.selected,
    required this.destinations,
    required this.extended,
    required this.userName,
    required this.companyName,
    required this.initials,
  });

  final int selected;
  final List<NavDestination> destinations;
  final bool extended;
  final String userName;
  final String companyName;
  final String initials;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cloud = ref.watch(supabaseConfiguredProvider);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: extended ? 260 : 80,
      color: AppColors.sidebarBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: _BrandMark(compact: false),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final d = destinations[index];
                  final isSelected = index == selected;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: isSelected
                          ? AppColors.sidebarActive.withValues(alpha: 0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _onNavTap(context, index, destinations),
                        hoverColor: Colors.white.withValues(alpha: 0.06),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isSelected ? d.selectedIcon : d.icon,
                                color: isSelected
                                    ? AppColors.sidebarActive
                                    : AppColors.sidebarText,
                                size: 22,
                              ),
                              if (extended) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    d.label,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.sidebarText,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: AppColors.primaryLight,
                          child: Text(
                            initials,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                companyName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.sidebarText,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (cloud && extended) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => performLogout(ref),
                          icon: const Icon(Icons.logout, size: 16),
                          label: const Text('Deconectare'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.sidebarActive,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: const Text(
          'R',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      );
    }

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.sidebarActive,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: const Text(
            'R',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Revizio',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Text(
              'Gestionare revizii',
              style: TextStyle(
                color: AppColors.sidebarText,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.initials,
    required this.mode,
    required this.canSwitchWorkspace,
  });

  final String title;
  final String initials;
  final WorkspaceMode mode;
  final bool canSwitchWorkspace;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          if (canSwitchWorkspace) ...[
            _WorkspaceSwitch(mode: mode, compact: false),
            const SizedBox(width: 12),
          ],
          IconButton(
            tooltip: 'Căutare',
            onPressed: () {},
            icon: const Icon(Icons.search, color: AppColors.textSecondary),
          ),
          IconButton(
            tooltip: 'Notificări',
            onPressed: () {},
            icon: const Icon(
              Icons.notifications_outlined,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primary,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceSwitch extends ConsumerWidget {
  const _WorkspaceSwitch({
    required this.mode,
    required this.compact,
  });

  final WorkspaceMode mode;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SegmentedButton<WorkspaceMode>(
      segments: [
        ButtonSegment(
          value: WorkspaceMode.provider,
          label: compact ? null : const Text('Prestator'),
          icon: const Icon(Icons.handshake_outlined, size: 18),
          tooltip: 'Spațiu prestator',
        ),
        ButtonSegment(
          value: WorkspaceMode.beneficiary,
          label: compact ? null : const Text('Beneficiar'),
          icon: const Icon(Icons.business_outlined, size: 18),
          tooltip: 'Spațiu beneficiar',
        ),
      ],
      selected: {mode},
      onSelectionChanged: (set) async {
        final next = set.first;
        await ref.read(workspaceModeProvider.notifier).setMode(next);
        if (!context.mounted) return;
        context.go(next == WorkspaceMode.beneficiary ? '/locations' : '/customers');
      },
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
