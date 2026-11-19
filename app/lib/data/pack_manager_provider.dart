/// Riverpod provider for the [PackManager] singleton.
///
/// [packManagerProvider] is an [AsyncNotifierProvider] so the splash screen
/// can watch its loading/error/data states and display appropriate UI.
/// Once resolved, the [PackManager] instance is kept alive for the lifetime
/// of the app (no auto-dispose) because closing and reopening SQLite databases
/// on every navigation would be wasteful.
///
/// Architecture position: data layer — imported by splash_screen.dart and
/// any repository that needs access to open pack databases.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pack_manager.dart';

/// Notifier that holds the current loading-step message emitted by
/// [PackManager.open].
///
/// Written by [PackManagerNotifier] via the [onProgress] callback and read by
/// [SplashScreen] to show a human-readable status line during potentially slow
/// first-launch asset-copy operations (e.g. 60–70 MB packs).
class _LoadProgressNotifier extends Notifier<String> {
  @override
  String build() => '';

  /// Updates the displayed step message.
  void setStep(String step) => state = step;

  /// Resets the step message to empty when a reload starts.
  void reset() => state = '';
}

/// Provider for the current pack-load progress step.
///
/// Watched by [SplashScreen] to display a live status line while packs are
/// being copied or opened.  Resets to an empty string at the start of each
/// [PackManagerNotifier.reload].
final packLoadProgressProvider =
    NotifierProvider<_LoadProgressNotifier, String>(_LoadProgressNotifier.new);

/// Notifier that opens the [PackManager] once and holds it alive.
class PackManagerNotifier extends AsyncNotifier<PackManager> {
  @override
  Future<PackManager> build() => PackManager.open(
    onProgress: (step) =>
        ref.read(packLoadProgressProvider.notifier).setStep(step),
  );

  /// Re-runs [PackManager.open] — called by the splash retry button.
  Future<void> reload() async {
    ref.read(packLoadProgressProvider.notifier).reset();
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => PackManager.open(
        onProgress: (step) =>
            ref.read(packLoadProgressProvider.notifier).setStep(step),
      ),
    );
  }
}

/// Provider for the [PackManager] instance.
///
/// Watch this in any widget or repository that needs to query a pack database:
/// ```dart
/// final pm = ref.watch(packManagerProvider).valueOrNull;
/// ```
final packManagerProvider =
    AsyncNotifierProvider<PackManagerNotifier, PackManager>(
      PackManagerNotifier.new,
    );
