/// Persistent bar shown above the bottom navigation when the compare tray
/// has at least one entry.
///
/// Displays up to [kCompareMaxWords] word chips (each with a remove button) and
/// a "Compare" button that navigates to [CompareScreen].  Automatically hides
/// when the tray is empty.
///
/// Architecture position: features/compare layer — embedded in [AppShell]
/// between the main content and the [NavigationBar] / [NavigationRail].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart' show kCompareMaxWords;
import '../../core/router.dart';
import 'compare_tray_notifier.dart';

/// Bar that shows compare-tray chips and a navigation button.
///
/// Rendered by [AppShell] only when [CompareTrayState.entries] is non-empty.
class CompareTrayBar extends ConsumerWidget {
  /// Creates the tray bar.
  const CompareTrayBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CompareTrayState tray = ref.watch(compareTrayProvider);

    // Hidden when empty — AppShell already checks before rendering us, but
    // this guard protects against direct inclusion elsewhere.
    if (tray.entries.isEmpty) return const SizedBox.shrink();

    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return Material(
      color: colors.secondaryContainer,
      elevation: 2,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              // Word chips — scrollable in case all 4 are long words.
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in tray.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Chip(
                            label: Text(entry.text, style: text.labelMedium),
                            deleteIcon: const Icon(Icons.close, size: 16),
                            deleteButtonTooltipMessage: 'Remove from compare',
                            onDeleted: () => ref
                                .read(compareTrayProvider.notifier)
                                .remove(entry),
                          ),
                        ),
                      // Hint when fewer than max words are added.
                      if (!tray.isFull)
                        Text(
                          '${kCompareMaxWords - tray.entries.length} more',
                          style: text.labelSmall?.copyWith(
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Compare button — always visible; disabled with 1 word.
              FilledButton(
                onPressed: tray.entries.length >= 2
                    ? () => context.pushNamed(kRouteCompare)
                    : null,
                child: const Text('Compare'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
