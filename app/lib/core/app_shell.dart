/// Responsive navigation shell for Lexi Loom.
///
/// Wraps the three main tab destinations (A-Z Browse, Categories, Settings)
/// in a [NavigationBar] when the screen is narrower than 600 dp, or in a
/// [NavigationRail] when it is 600 dp or wider. The [child] argument is
/// the currently active route widget provided by go_router's [ShellRoute].
///
/// Architecture position: core layer — used by router.dart's ShellRoute.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';
import 'router.dart';

/// Breakpoint in logical pixels below which the bottom bar is shown.
///
/// At or above this width the navigation rail is shown instead.
const double _kRailBreakpoint = 600.0;

/// Shell widget that hosts the bottom [NavigationBar] or side [NavigationRail]
/// and renders the active tab's content in [child].
class AppShell extends StatelessWidget {
  /// Creates the navigation shell.
  ///
  /// [child] is supplied automatically by go_router's [ShellRoute] and
  /// contains the widget for the currently active tab route.
  const AppShell({required this.child, super.key});

  /// The active tab's screen widget, provided by [ShellRoute].
  final Widget child;

  // Maps the current location string to the tab index used by the
  // NavigationBar / NavigationRail selected-item indicator.
  static int _locationToIndex(String location) {
    if (location.startsWith('/categories')) return 1;
    if (location.startsWith('/settings')) return 2;
    return 0; // /browse is the default
  }

  // Maps a tab index back to its named route for navigation.
  static void _navigate(BuildContext context, int index) {
    switch (index) {
      case 1:
        context.goNamed(kRouteCategories);
      case 2:
        context.goNamed(kRouteSettings);
      default:
        context.goNamed(kRouteBrowse);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String location = GoRouterState.of(context).uri.toString();
    final int selectedIndex = _locationToIndex(location);
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final double width = MediaQuery.sizeOf(context).width;

    // Build the shared list of navigation destinations once so both widgets
    // (bar and rail) use identical labels and icons.
    final List<_Destination> destinations = [
      _Destination(
        icon: const Icon(Icons.sort_by_alpha_outlined),
        selectedIcon: const Icon(Icons.sort_by_alpha),
        label: l10n.navBrowse,
      ),
      _Destination(
        icon: const Icon(Icons.grid_view_outlined),
        selectedIcon: const Icon(Icons.grid_view),
        label: l10n.navCategories,
      ),
      _Destination(
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings),
        label: l10n.navSettings,
      ),
    ];

    if (width < _kRailBreakpoint) {
      // Narrow layout: bottom navigation bar.
      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (int i) => _navigate(context, i),
          destinations: [
            for (final _Destination d in destinations)
              NavigationDestination(
                icon: d.icon,
                selectedIcon: d.selectedIcon,
                label: d.label,
              ),
          ],
        ),
      );
    }

    // Wide layout: navigation rail on the leading side.
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: (int i) => _navigate(context, i),
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final _Destination d in destinations)
                NavigationRailDestination(
                  icon: d.icon,
                  selectedIcon: d.selectedIcon,
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(thickness: 1, width: 1),
          // The child expands to fill the remaining horizontal space.
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Internal value type bundling icon, selected icon and label for one tab.
class _Destination {
  const _Destination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final Widget icon;
  final Widget selectedIcon;
  final String label;
}
