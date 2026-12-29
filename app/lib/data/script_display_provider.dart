/// Riverpod setting for Native / Latin / Both word display.
///
/// The provider exposes persisted script-display preferences to widgets and
/// rebuilds them immediately after a setting change.
///
/// Architecture position: data layer — reactive wrapper over SettingsService.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../services/settings_service.dart';
import 'settings_providers.dart';

/// Loads and persists the shared script display mode.
class ScriptDisplayNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService service = await ref.watch(
      settingsServiceProvider.future,
    );
    return service.getScriptDisplay();
  }

  /// Persists [mode] and updates all watching widgets.
  ///
  /// [mode] must be one of [kScriptDisplayNative], [kScriptDisplayLatin], or
  /// [kScriptDisplayBoth].
  Future<void> set(String mode) async {
    final SettingsService service = await ref.read(
      settingsServiceProvider.future,
    );
    await service.setScriptDisplay(mode);
    state = AsyncData(mode);
  }
}

/// Provider for the shared Native / Latin / Both display mode.
final scriptDisplayProvider =
    AsyncNotifierProvider<ScriptDisplayNotifier, String>(
      ScriptDisplayNotifier.new,
    );
