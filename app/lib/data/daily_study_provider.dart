/// Riverpod state for today's active foreground study time.
///
/// Architecture position: data layer — watches [SettingsService] and is
/// updated by the root lifecycle tracker.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/settings_service.dart';
import 'models/daily_study_state.dart';
import 'settings_providers.dart';

/// Loads and updates today's persisted foreground study seconds.
class DailyStudyNotifier extends AsyncNotifier<DailyStudyState> {
  @override
  Future<DailyStudyState> build() async {
    final SettingsService service = await ref.watch(
      settingsServiceProvider.future,
    );
    return DailyStudyState(seconds: service.getDailyStudySeconds());
  }

  /// Adds one elapsed foreground interval and rebuilds progress listeners.
  Future<void> addSeconds(int seconds) async {
    if (seconds <= 0) return;
    final SettingsService service = await ref.read(
      settingsServiceProvider.future,
    );
    final int total = await service.addDailyStudySeconds(seconds);
    state = AsyncData(DailyStudyState(seconds: total));
  }
}

/// Provider for today's foreground study progress.
final dailyStudyProvider =
    AsyncNotifierProvider<DailyStudyNotifier, DailyStudyState>(
      DailyStudyNotifier.new,
    );
