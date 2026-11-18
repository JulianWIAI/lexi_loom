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

/// Notifier that opens the [PackManager] once and holds it alive.
class PackManagerNotifier extends AsyncNotifier<PackManager> {
  @override
  Future<PackManager> build() => PackManager.open();

  /// Re-runs [PackManager.open] — called by the splash retry button.
  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(PackManager.open);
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
