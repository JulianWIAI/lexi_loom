/// Responsive navigation shell for Lexi Loom.
///
/// Wraps the four main tab destinations (A-Z Browse, Categories, Translate,
/// Settings) in a [NavigationBar] when the screen is narrower than 600 dp, or
/// in a [NavigationRail] when it is 600 dp or wider. The [child] argument is
/// the currently active route widget provided by go_router's [ShellRoute].
///
/// Architecture position: core layer — used by router.dart's ShellRoute.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/compare/compare_tray_bar.dart';
import '../features/compare/compare_tray_notifier.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

/// Breakpoint in logical pixels below which the bottom bar is shown.
///
/// At or above this width the navigation rail is shown instead.
const double _kRailBreakpoint = 600.0;

/// Shell widget that hosts the bottom [NavigationBar] or side [NavigationRail]
/// and renders the active tab's content in [child].
///
/// When the compare tray has at least one entry, a [CompareTrayBar] is shown
/// above the [NavigationBar] (narrow layout) or below the content area (wide
/// layout) so the user can open the compare screen at any time.
class AppShell extends ConsumerWidget {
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
    if (location.startsWith('/translate')) return 2;
    if (location.startsWith('/vocab')) return 3;
    if (location.startsWith('/history')) return 4;
    if (location.startsWith('/settings')) return 5;
    return 0; // /browse is the default
  }

  // Maps a tab index back to its named route for navigation.
  static void _navigate(BuildContext context, int index) {
    switch (index) {
      case 1:
        context.goNamed(kRouteCategories);
      case 2:
        context.goNamed(kRouteTranslate);
      case 3:
        context.goNamed(kRouteVocab);
      case 4:
        context.goNamed(kRouteHistory);
      case 5:
        context.goNamed(kRouteSettings);
      default:
        context.goNamed(kRouteBrowse);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String location = GoRouterState.of(context).uri.toString();
    final int selectedIndex = _locationToIndex(location);
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final double width = MediaQuery.sizeOf(context).width;

    // Show the tray bar only when there is at least one entry.
    final bool hasTray = ref.watch(compareTrayProvider).entries.isNotEmpty;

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
        icon: const Icon(Icons.translate_outlined),
        selectedIcon: const Icon(Icons.translate),
        label: l10n.navTranslate,
      ),
      _Destination(
        icon: const Icon(Icons.bookmark_outline),
        selectedIcon: const Icon(Icons.bookmark),
        label: l10n.navVocab,
      ),
      _Destination(
        icon: const Icon(Icons.history_outlined),
        selectedIcon: const Icon(Icons.history),
        label: l10n.navHistory,
      ),
      _Destination(
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings),
        label: l10n.navSettings,
      ),
    ];

    if (width < _kRailBreakpoint) {
      // Narrow layout: bottom navigation bar; tray bar sits above it.
      //
      // The NavigationBarTheme override reduces label text to labelSmall
      // (11 sp) so that all six tab labels stay on one line at default and
      // 1.3× font scales on narrow phones (~360 dp).
      return Scaffold(
        body: child,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasTray) const CompareTrayBar(),
            Theme(
              data: Theme.of(context).copyWith(
                navigationBarTheme: NavigationBarThemeData(
                  labelTextStyle: WidgetStateProperty.all(
                    Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
              child: NavigationBar(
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
            ),
          ],
        ),
      );
    }

    // Wide layout: navigation rail on the leading side; tray bar at the bottom
    // of the content area.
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
          Expanded(
            child: Column(
              children: [
                Expanded(child: child),
                if (hasTray) const CompareTrayBar(),
              ],
            ),
          ),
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
