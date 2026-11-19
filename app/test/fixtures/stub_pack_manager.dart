/// Test-only stub for [PackManagerNotifier].
///
/// Returns a pre-built [PackManager] without touching the file system or asset
/// bundle.  Used as an override for [packManagerProvider] in widget tests that
/// need a live [PackManager] but cannot go through [PackManager.open].
///
/// Must extend [PackManagerNotifier] (not the base [AsyncNotifier]) because
/// [packManagerProvider.overrideWith] requires the exact declared notifier type.
///
/// Architecture position: test helpers — imported only by test files.
library;

import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';

/// Async notifier that wraps a pre-opened [PackManager] instance.
class StubPackManagerNotifier extends PackManagerNotifier {
  /// Creates the stub with [pm] as the fixed return value.
  StubPackManagerNotifier(this._pm);

  final PackManager _pm;

  @override
  Future<PackManager> build() async => _pm;
}
