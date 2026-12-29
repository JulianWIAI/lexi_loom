/// Compact progress card for the user's daily foreground study goal.
///
/// Architecture position: features/learn layer — rendered at the top of the
/// Learn tab.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/daily_minute_goal_provider.dart';
import '../../data/daily_study_provider.dart';
import '../../l10n/app_localizations.dart';

/// Shows calm daily progress without adding a streak or failure state.
class DailyStudyProgress extends ConsumerWidget {
  /// Creates the daily progress card.
  const DailyStudyProgress({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int goal =
        ref.watch(dailyMinuteGoalProvider).asData?.value ??
        kDailyMinuteGoalDefault;
    final int seconds =
        ref.watch(dailyStudyProvider).asData?.value.seconds ?? 0;
    final int minutes = seconds ~/ 60;
    final int displayedMinutes = minutes.clamp(0, goal);
    final bool goalMet = seconds >= goal * 60;
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final double progress = (seconds / (goal * 60)).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  goalMet ? Icons.check_circle_outline : Icons.timer_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    goalMet
                        ? l10n.dailyStudyGoalMet(displayedMinutes, goal)
                        : l10n.dailyStudyProgress(displayedMinutes, goal),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
              semanticsLabel: goalMet
                  ? l10n.dailyStudyGoalMet(displayedMinutes, goal)
                  : l10n.dailyStudyProgress(displayedMinutes, goal),
            ),
          ],
        ),
      ),
    );
  }
}
