/// Unit tests for [VoskSpeechController].
///
/// Uses [FakeVoskPluginAdapter] so no native code is exercised.  Verifies:
///   - Sequential language switches (de→en→de→en): each load disposes the
///     previous handle and the active language tracks correctly.
///   - Retry after failure: a failed load clears all state; the next load
///     for the same language succeeds cleanly.
///   - Double tap during switch: two rapid loadModel calls for different
///     languages are serialised; only the second language ends up active.
///   - No-op for same language: two loadModel calls for the same language
///     return the same handle without creating a second instance.
///
/// Architecture position: test layer — not part of the production build.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/services/vosk_plugin_adapter.dart';
import 'package:lexi_loom/services/vosk_speech_controller.dart';

// ---------------------------------------------------------------------------
// Fake adapter and handle
// ---------------------------------------------------------------------------

/// Records every call to its methods for assertion.
class _FakeHandle implements VoskServiceHandle {
  int startCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  /// When non-null, [stop] completes only after [stopDelay] elapses.
  Duration? stopDelay;

  @override
  Future<void> start() async => startCalls++;

  @override
  Future<void> stop() async {
    stopCalls++;
    if (stopDelay != null) await Future<void>.delayed(stopDelay!);
  }

  @override
  void dispose() => disposeCalls++;

  @override
  Stream<String> onPartial() => const Stream<String>.empty();

  @override
  Stream<String> onResult() => const Stream<String>.empty();
}

/// Tracks every handle it has created and can be configured to fail on demand.
class FakeVoskPluginAdapter implements VoskPluginAdapter {
  final List<({String path, _FakeHandle handle})> created = [];

  /// When set to a language code, [load] throws for that language once.
  String? failNextLang;

  /// Optional per-load delay, to simulate slow native initialisation.
  Duration loadDelay;

  FakeVoskPluginAdapter({this.loadDelay = Duration.zero});

  @override
  Future<VoskServiceHandle> load(String modelPath) async {
    if (loadDelay > Duration.zero) await Future<void>.delayed(loadDelay);
    final String lang = modelPath; // tests pass the lang code as the path
    if (failNextLang == lang) {
      failNextLang = null;
      throw Exception('Fake load failure for $lang');
    }
    final _FakeHandle handle = _FakeHandle();
    created.add((path: modelPath, handle: handle));
    return handle;
  }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('VoskSpeechController', () {
    test('sequential switches de→en→de→en dispose in order', () async {
      final FakeVoskPluginAdapter adapter = FakeVoskPluginAdapter();
      final VoskSpeechController ctrl = VoskSpeechController(adapter);

      final VoskServiceHandle h1 = await ctrl.loadModel('de', 'de');
      expect(ctrl.activeLang, 'de');
      expect(adapter.created.length, 1);

      final VoskServiceHandle h2 = await ctrl.loadModel('en', 'en');
      expect(ctrl.activeLang, 'en');
      expect(adapter.created.length, 2);
      // h1 must have been stopped and disposed before h2 was created.
      expect((h1 as _FakeHandle).stopCalls, 1);
      expect((h1).disposeCalls, 1);

      final VoskServiceHandle h3 = await ctrl.loadModel('de', 'de');
      expect(ctrl.activeLang, 'de');
      expect(adapter.created.length, 3);
      expect((h2 as _FakeHandle).stopCalls, 1);
      expect((h2).disposeCalls, 1);

      final VoskServiceHandle h4 = await ctrl.loadModel('en', 'en');
      expect(ctrl.activeLang, 'en');
      expect(adapter.created.length, 4);
      expect((h3 as _FakeHandle).stopCalls, 1);
      expect((h3).disposeCalls, 1);

      // Final dispose.
      await ctrl.dispose();
      expect(ctrl.activeLang, isNull);
      expect((h4 as _FakeHandle).stopCalls, 1);
      expect((h4).disposeCalls, 1);
    });

    test('retry after failure succeeds and leaves no stale handle', () async {
      final FakeVoskPluginAdapter adapter = FakeVoskPluginAdapter();
      final VoskSpeechController ctrl = VoskSpeechController(adapter);

      // First load of 'de' fails.
      adapter.failNextLang = 'de';
      await expectLater(ctrl.loadModel('de', 'de'), throwsA(isA<Exception>()));
      // No active handle must remain after a failed load.
      expect(ctrl.activeLang, isNull);
      expect(adapter.created, isEmpty);

      // Second load of 'de' succeeds.
      final VoskServiceHandle h = await ctrl.loadModel('de', 'de');
      expect(ctrl.activeLang, 'de');
      expect(adapter.created.length, 1);
      expect(h, isNotNull);
    });

    test(
      'double tap during switch — only the last language ends up active',
      () async {
        // Use a slow adapter so the first load is still in-flight when the
        // second loadModel is called.
        final FakeVoskPluginAdapter adapter = FakeVoskPluginAdapter(
          loadDelay: const Duration(milliseconds: 20),
        );
        final VoskSpeechController ctrl = VoskSpeechController(adapter);

        // Fire both without awaiting the first.
        final Future<VoskServiceHandle> f1 = ctrl.loadModel('de', 'de');
        final Future<VoskServiceHandle> f2 = ctrl.loadModel('en', 'en');

        await Future.wait(<Future<void>>[f1, f2]);

        // Only 'en' (the last) should be active.
        expect(ctrl.activeLang, 'en');
        // Both handles were created; 'de' was disposed when 'en' was loaded.
        expect(adapter.created.length, 2);
        expect((adapter.created[0].handle).stopCalls, 1);
        expect((adapter.created[0].handle).disposeCalls, 1);
        // 'en' handle is still alive.
        expect((adapter.created[1].handle).disposeCalls, 0);

        await ctrl.dispose();
      },
    );

    test(
      'same language twice returns the same handle without re-creating',
      () async {
        final FakeVoskPluginAdapter adapter = FakeVoskPluginAdapter();
        final VoskSpeechController ctrl = VoskSpeechController(adapter);

        final VoskServiceHandle h1 = await ctrl.loadModel('de', 'de');
        final VoskServiceHandle h2 = await ctrl.loadModel('de', 'de');

        expect(identical(h1, h2), isTrue);
        // Only one handle was ever created.
        expect(adapter.created.length, 1);

        await ctrl.dispose();
      },
    );
  });
}
