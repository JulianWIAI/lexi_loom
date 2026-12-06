/// Responsive navigation shell for Lexi Loom.
///
/// Consolidates the app into **4 destinations**:
///   0. Dictionary — Browse (A-Z), Categories, History (sub-navigated via a
///      [SegmentedButton] shown above the child content)
///   1. Translate
///   2. Learn — Vocabulary management and practice
///   3. Settings
///
/// Renders a [NavigationBar] below 600 dp or a [NavigationRail] at or above.
/// The [child] is the currently active route widget provided by go_router's
/// [ShellRoute].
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

/// Breakpoint in logical pixels below which the bottom navigation bar is shown.
const double _kRailBreakpoint = 600.0;

// ── Location → tab index mapping ───────────────────────────────────────────

/// Maps the current route location string to the top-level tab index (0–3).
int _locationToIndex(String location) {
  if (location.startsWith('/explore')) return 0;
  if (location.startsWith('/browse')) return 0;
  if (location.startsWith('/categories')) return 0;
  if (location.startsWith('/history')) return 0;
  if (location.startsWith('/translate')) return 1;
  if (location.startsWith('/vocab')) return 2;
  if (location.startsWith('/learn')) return 2;
  if (location.startsWith('/settings')) return 3;
  return 0; // default to Dictionary
}

/// Default routes tapped when each top-level tab is selected.
///
/// Dictionary (0) → Browse; Learn (2) → Learn screen.
///
/// Re-tapping the active tab navigates to the tab's root route when the user
/// is on a sub-route (e.g. /vocab under the Learn tab).  If already at the
/// root, the tap is a no-op.
void _navigate(BuildContext context, int index, String currentLocation) {
  // The canonical root path for each tab.
  final String rootPath = switch (index) {
    1 => '/translate',
    2 => '/learn',
    3 => '/settings',
    _ => '/browse', // Dictionary tab
  };

  // Already at the root (or a query-param variant of it) — nothing to do.
  if (currentLocation.startsWith(rootPath)) return;

  // Navigate to the tab root (handles both cross-tab navigation and
  // in-tab re-tap when on a sibling route such as /vocab under Learn).
  switch (index) {
    case 1:
      context.goNamed(kRouteTranslate);
    case 2:
      context.goNamed(kRouteLearn);
    case 3:
      context.goNamed(kRouteSettings);
    default:
      context.goNamed(kRouteExplore);
  }
}

// ── Shell widget ───────────────────────────────────────────────────────────

/// Navigation shell: provides the bottom bar or side rail and the Dictionary
/// sub-navigation header.
class AppShell extends ConsumerWidget {
  /// Creates the navigation shell.
  ///
  /// [child] is supplied automatically by go_router's [ShellRoute].
  const AppShell({required this.child, super.key});

  /// The active tab's screen widget, provided by [ShellRoute].
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String location = GoRouterState.of(context).uri.toString();
    final int selectedIndex = _locationToIndex(location);
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final double width = MediaQuery.sizeOf(context).width;
    final bool hasTray = ref.watch(compareTrayProvider).entries.isNotEmpty;

    final List<_Destination> destinations = [
      _Destination(
        icon: const Icon(Icons.menu_book_outlined),
        selectedIcon: const Icon(Icons.menu_book),
        label: l10n.navDictionary,
      ),
      _Destination(
        icon: const Icon(Icons.translate_outlined),
        selectedIcon: const Icon(Icons.translate),
        label: l10n.navTranslate,
      ),
      _Destination(
        icon: const Icon(Icons.school_outlined),
        selectedIcon: const Icon(Icons.school),
        label: l10n.navLearn,
      ),
      _Destination(
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings),
        label: l10n.navSettings,
      ),
    ];

    // Build the body: for the Dictionary tab (index 0), prepend a
    // SegmentedButton that sub-navigates between A-Z, Categories and History.
    //
    // SafeArea(bottom: false) consumes the top status-bar inset here so that
    // the segmented bar is not drawn behind the status bar.  bottom: false
    // leaves the bottom inset for the NavigationBar / rail to handle itself.
    final Widget body = SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selectedIndex == 0)
            _DictionarySegmentedBar(currentLocation: location, l10n: l10n),
          Expanded(child: child),
        ],
      ),
    );

    if (width < _kRailBreakpoint) {
      return Scaffold(
        body: body,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasTray) const CompareTrayBar(),
            NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (int i) =>
                  _navigate(context, i, location),
              destinations: [
                for (final _Destination d in destinations)
                  NavigationDestination(
                    icon: d.icon,
                    selectedIcon: d.selectedIcon,
                    label: d.label,
                  ),
              ],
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
            onDestinationSelected: (int i) =>
                _navigate(context, i, location),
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
          Expanded(
            child: Column(
              children: [
                Expanded(child: body),
                if (hasTray) const CompareTrayBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Dictionary sub-navigation bar ─────────────────────────────────────────

/// Thin segmented button bar shown above the child content when the Dictionary
/// tab is active.
///
/// Provides A-Z / Categories / History sub-navigation without occupying a
/// full top-level tab slot.
class _DictionarySegmentedBar extends StatelessWidget {
  const _DictionarySegmentedBar({
    required this.currentLocation,
    required this.l10n,
  });

  final String currentLocation;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    // Determine which segment is currently active.
    // /categories is accessible from the Explore shelf but not in the bar;
    // it maps to the Explore segment so the bar stays consistent.
    final _DictSegment selected = currentLocation.startsWith('/history')
        ? _DictSegment.history
        : currentLocation.startsWith('/browse')
            ? _DictSegment.az
            : _DictSegment.explore;

    // Reinforce the top SafeArea here on the segmented bar itself: even if a
    // parent SafeArea was consumed by another widget on the Column, this
    // ensures the bar never sits under the status bar on the phone.
    return SafeArea(
      bottom: false,
      child: Material(
      // Use surfaceContainerHighest so the bar is visually distinct from the
      // content below without being as heavy as the navigation bar.
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      // Suppress text scaling on this navigation bar so the labels never
      // wrap at high user font scales (e.g. "Categories" at 1.3×).
      // Navigation chrome is intentionally exempt from body-text scaling.
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SegmentedButton<_DictSegment>(
            segments: [
              ButtonSegment(
                value: _DictSegment.explore,
                label: Text(l10n.navExplore),
                icon: const Icon(Icons.explore_outlined),
              ),
              ButtonSegment(
                value: _DictSegment.az,
                label: Text(l10n.navBrowse),
                icon: const Icon(Icons.sort_by_alpha_outlined),
              ),
              ButtonSegment(
                value: _DictSegment.history,
                label: Text(l10n.navHistory),
                icon: const Icon(Icons.history_outlined),
              ),
            ],
            selected: {selected},
            onSelectionChanged: (Set<_DictSegment> next) {
              switch (next.first) {
                case _DictSegment.explore:
                  context.goNamed(kRouteExplore);
                case _DictSegment.history:
                  context.goNamed(kRouteHistory);
                case _DictSegment.az:
                  context.goNamed(kRouteBrowse);
              }
            },
            // showSelectedIcon false keeps each segment compact on narrow phones.
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// The three sub-destinations available in the Dictionary tab.
enum _DictSegment { explore, az, history }

// ── Internal value type ────────────────────────────────────────────────────

/// Bundles icon, selected icon and label for one navigation destination.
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
