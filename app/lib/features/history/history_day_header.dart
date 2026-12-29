/// Day header row ("Today", "Yesterday", "Nov 25, 2026") for history lists.
///
/// Architecture position: features/history layer — stateless leaf widget.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'history_date_format.dart';

/// Subtle section header introducing one day of history entries.
class HistoryDayHeader extends StatelessWidget {
  /// Creates a header for [day].
  const HistoryDayHeader({super.key, required this.day});

  /// The day this header introduces.
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          historyDayLabel(AppLocalizations.of(context)!, day),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
