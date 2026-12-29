/// Riverpod state for the user's daily active-study minute target.
///
/// Architecture position: data layer — shared by Learn and Settings.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/settings_service.dart';
import 'settings_providers.dart';

/// Loads and persists the daily study goal.
class DailyMinuteGoalNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final SettingsService service = await ref.watch(
      settingsServiceProvider.future,
    );
    return service.getDailyMinuteGoal();
  }

  /// Persists [minutes] when positive and notifies progress widgets.
  Future<void> set(int minutes) async {
    final SettingsService service = await ref.read(
      settingsServiceProvider.future,
    );
    await service.setDailyMinuteGoal(minutes);
    state = AsyncData(minutes);
  }
}

/// Provider for the configured daily active-study minute goal.
final dailyMinuteGoalProvider =
    AsyncNotifierProvider<DailyMinuteGoalNotifier, int>(
      DailyMinuteGoalNotifier.new,
    );
