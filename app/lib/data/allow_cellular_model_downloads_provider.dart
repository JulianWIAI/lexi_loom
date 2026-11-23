/// Riverpod setting for cellular use during translation-model downloads.
///
/// The Translate screen watches this provider and passes its value to the
/// translation service for each model download.
///
/// Architecture position: data/settings layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_providers.dart';
import '../services/settings_service.dart';

/// Persists and exposes whether translation models may download over cellular.
class AllowCellularModelDownloadsNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final SettingsService settings = await ref.watch(
      settingsServiceProvider.future,
    );
    return settings.getAllowCellularModelDownloads();
  }

  /// Persists [allow] and publishes the updated preference.
  Future<void> set(bool allow) async {
    final SettingsService settings = await ref.read(
      settingsServiceProvider.future,
    );
    await settings.setAllowCellularModelDownloads(allow);
    state = AsyncData(allow);
  }
}

/// Provider for the cellular translation-model download preference.
final allowCellularModelDownloadsProvider =
    AsyncNotifierProvider<AllowCellularModelDownloadsNotifier, bool>(
      AllowCellularModelDownloadsNotifier.new,
    );
