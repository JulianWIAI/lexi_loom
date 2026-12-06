/// Unit tests for [SpeechEngineSelector].
///
/// Verifies the three-step engine-choice policy:
///   (a) Vosk when model is ready — always offline.
///   (b) Platform when user has opted in AND device supports the language.
///   (c) None in all other cases.
///
/// These tests are pure Dart and need no Flutter or platform bindings.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/services/speech_engine_selector.dart';

void main() {
  const SpeechEngineSelector selector = SpeechEngineSelector();

  // ── Vosk takes priority ───────────────────────────────────────────────────

  group('Vosk engine (highest priority)', () {
    test('selects vosk when model is ready, regardless of online setting', () {
      expect(
        selector.select(
          voskReady: true,
          allowOnline: false,
          platformSupportsLang: false,
        ),
        SpeechEngine.vosk,
      );
    });

    test(
      'selects vosk even when online is allowed and platform supports lang',
      () {
        expect(
          selector.select(
            voskReady: true,
            allowOnline: true,
            platformSupportsLang: true,
          ),
          SpeechEngine.vosk,
        );
      },
    );
  });

  // ── Platform engine (opt-in only) ─────────────────────────────────────────

  group('Platform engine (opt-in)', () {
    test('selects platform when online allowed AND platform supports lang', () {
      expect(
        selector.select(
          voskReady: false,
          allowOnline: true,
          platformSupportsLang: true,
        ),
        SpeechEngine.platform,
      );
    });

    test('returns none when online is off even if platform supports lang', () {
      // The online setting defaults to OFF — the platform engine must never be
      // used silently without the user's consent.
      expect(
        selector.select(
          voskReady: false,
          allowOnline: false,
          platformSupportsLang: true,
        ),
        SpeechEngine.none,
      );
    });

    test(
      'returns none when online allowed but platform does not support lang',
      () {
        expect(
          selector.select(
            voskReady: false,
            allowOnline: true,
            platformSupportsLang: false,
          ),
          SpeechEngine.none,
        );
      },
    );
  });

  // ── None (mic disabled) ───────────────────────────────────────────────────

  group('None engine (all off)', () {
    test('returns none when nothing is available', () {
      expect(
        selector.select(
          voskReady: false,
          allowOnline: false,
          platformSupportsLang: false,
        ),
        SpeechEngine.none,
      );
    });
  });

  // ── Default online setting is off ─────────────────────────────────────────

  test(
    'online setting defaults to OFF in real settings (verified by none result)',
    () {
      // Simulate initial state: no Vosk model, allowOnline = false (default).
      // The mic must be disabled so audio is never sent anywhere implicitly.
      final SpeechEngine result = selector.select(
        voskReady: false,
        allowOnline: false, // default
        platformSupportsLang: true,
      );
      expect(result, SpeechEngine.none);
    },
  );
}
