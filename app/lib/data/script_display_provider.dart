/// Riverpod provider for the shared Native / Latin / Both script-display mode.
///
/// The mode applies to every language whose pack stores a Latin reading in the
/// [romaji] column (Russian, Korean, Chinese, Vietnamese, Japanese, Arabic).
/// Widgets watch this provider and rebuild immediately when the setting changes.
///
/// Architecture position: data layer — reactive wrapper over
/// [SettingsService.getScriptDisplay] / [SettingsService.setScriptDisplay].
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

  /// Persists [mode] and notifies all watching widgets.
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
///
/// Consumed by [LanguageCard], the translate screen, flashcard widgets, and
/// any surface that shows non-Latin-script words alongside a Latin hint.
final scriptDisplayProvider =
    AsyncNotifierProvider<ScriptDisplayNotifier, String>(
      ScriptDisplayNotifier.new,
    );
