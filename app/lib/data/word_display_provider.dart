/// Riverpod setting for the Word / Definition vs Word + Definition option.
///
/// Exposes the persisted preference to the learning path, flashcards and the
/// vocabulary list, and rebuilds them immediately after a change.
///
/// Architecture position: data layer — reactive wrapper over SettingsService.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../services/settings_service.dart';
import 'settings_providers.dart';

/// Loads and persists the shared word display mode.
class WordDisplayNotifier extends AsyncNotifier<String> {
  @override
  Future<String> build() async {
    final SettingsService service = await ref.watch(
      settingsServiceProvider.future,
    );
    return service.getWordDisplay();
  }

  /// Persists [mode] ([kWordDisplayPair] or [kWordDisplayFocused]).
  Future<void> set(String mode) async {
    final SettingsService service = await ref.read(
      settingsServiceProvider.future,
    );
    await service.setWordDisplay(mode);
    state = AsyncData(mode);
  }
}

/// Provider for the shared word display mode.
final wordDisplayProvider = AsyncNotifierProvider<WordDisplayNotifier, String>(
  WordDisplayNotifier.new,
);
