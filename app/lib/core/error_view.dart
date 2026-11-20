/// Shared error-state widget used across multiple screens.
///
/// Displays a centered column with an error icon, a message, an optional
/// detail string, and an optional retry button. All screens that show an
/// unrecoverable error use this widget so the presentation is consistent.
///
/// Architecture position: core layer — imported by feature screens.
library;

import 'package:flutter/material.dart';

/// Centered error presentation with optional retry action.
///
/// Usage:
/// ```dart
/// ErrorView(
///   message: l10n.wordDetailCouldNotLoad(args.text),
///   detail: error.toString(),
///   onRetry: () => ref.invalidate(someProvider),
/// )
/// ```
class ErrorView extends StatelessWidget {
  /// Creates an error view.
  ///
  /// [message] is the primary human-readable error description.
  /// [detail] is optional secondary text (e.g. the raw exception string).
  /// [onRetry] when provided shows a "Retry" button that calls the callback.
  /// [action] when provided shows a custom action button instead of "Retry".
  const ErrorView({
    super.key,
    required this.message,
    this.detail,
    this.onRetry,
    this.action,
  });

  /// Primary error description shown below the error icon.
  final String message;

  /// Optional secondary detail text (e.g. raw exception message).
  final String? detail;

  /// Callback for the "Retry" button; null hides the button.
  final VoidCallback? onRetry;

  /// Custom action widget placed below [message] instead of a Retry button.
  ///
  /// Takes precedence over [onRetry] when both are provided.
  final Widget? action;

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
            Icon(
              Icons.error_outline,
              size: 48,
              color: colors.error,
              semanticLabel: 'Error',
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            if (detail != null) ...[
              const SizedBox(height: 8),
              Text(
                detail!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 16),
            if (action != null)
              action!
            else if (onRetry != null)
              FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
          ],
        ),
      ),
    );
  }
}
