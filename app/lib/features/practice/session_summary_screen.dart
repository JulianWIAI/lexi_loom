/// Session summary screen shown after all practice items are answered.
///
/// Displays per-session counts (correct, almost, wrong, mastered), an optional
/// "practicing from list" subtitle when a list filter was active, and a "Done"
/// button that pops back to the Vocab tab.  Presented inline inside
/// [PracticeScreen]'s Scaffold so the AppBar and progress bar disappear and
/// only the summary body is shown.
///
/// Architecture position: features/practice layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_colors.dart';
import 'practice_session_notifier.dart';
import 'practice_session_state.dart';

/// Summary view shown when [PracticeSessionState.isComplete] is true.
///
/// Reads [practiceSessionArgsProvider] to show the list name when the session
/// was filtered to a specific vocabulary list.
class SessionSummaryScreen extends ConsumerWidget {
  /// Creates the session summary.
  const SessionSummaryScreen({
    super.key,
    required this.state,
    required this.onDone,
  });

  /// The completed session state used to display counts.
  final PracticeSessionState state;

  /// Called when the user taps "Done".
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final int total = state.items.length;

    // Show "List: {name}" subtitle when practicing from a specific list.
    final String? listName =
        ref.watch(practiceSessionArgsProvider).listName;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Trophy in accent orange to feel celebratory rather than neutral.
            Icon(
              Icons.emoji_events_outlined,
              size: 72,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.practiceSummaryTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$total ${total == 1 ? 'card' : 'cards'} reviewed',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            // List filter subtitle.
            if (listName != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  l10n.practiceSummaryListFilter(listName),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 32),
            _StatRow(
              icon: Icons.check_circle_outline,
              color: practiceCorrect,
              label: l10n.practiceSummaryCorrect(state.correctCount),
              count: state.correctCount,
            ),
            if (state.closeCount > 0)
              _StatRow(
                icon: Icons.pending_outlined,
                color: theme.colorScheme.tertiary,
                label: l10n.practiceSummaryClose(state.closeCount),
                count: state.closeCount,
              ),
            _StatRow(
              icon: Icons.cancel_outlined,
              color: practiceWrong,
              label: l10n.practiceSummaryWrong(state.wrongCount),
              count: state.wrongCount,
            ),
            if (state.masteredCount > 0) ...[
              const Divider(height: 32),
              _StatRow(
                icon: Icons.star_outline,
                color: theme.colorScheme.tertiary,
                label: l10n.practiceSummaryMastered(state.masteredCount),
                count: state.masteredCount,
              ),
            ],
            const SizedBox(height: 48),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onDone,
                child: Text(l10n.practiceSummaryDone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One statistic row in the summary (icon + label + count).
class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.count,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          Text(
            '$count',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
