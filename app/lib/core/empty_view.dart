/// Shared empty-state widget used across multiple screens.
///
/// Displays a centered column with an optional icon and a message. All screens
/// that show a "no data" state (empty search results, no words loaded, no entry
/// found) use this widget so the presentation is consistent.
///
/// Architecture position: core layer — imported by feature screens.
library;

import 'package:flutter/material.dart';

/// Centered empty-state presentation with optional icon and hint.
///
/// Usage:
/// ```dart
/// EmptyView(
///   icon: Icons.search_off,
///   message: l10n.browseNoResults(query),
///   hint: 'Try a shorter query',
/// )
/// ```
class EmptyView extends StatelessWidget {
  /// Creates an empty view.
  ///
  /// [message] is the primary text explaining why there is nothing to show.
  /// [icon] when provided is rendered above the message in a muted color.
  /// [hint] when provided is rendered below the message as secondary text.
  const EmptyView({
    super.key,
    required this.message,
    this.icon,
    this.hint,
  });

  /// Primary empty-state description.
  final String message;

  /// Optional icon rendered above [message].
  final IconData? icon;

  /// Optional secondary hint text below [message].
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 40,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
            ],
            Text(
              message,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(
                hint!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
