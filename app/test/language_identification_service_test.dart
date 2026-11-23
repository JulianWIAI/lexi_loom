/// Unit tests for on-device source-language identification and filtering.
///
/// Injected candidates keep these tests independent of native ML Kit channels.
///
/// Architecture position: test layer.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/services/language_identification_service.dart';

void main() {
  test('maps English BCP-47 candidates to the app language code', () async {
    final LanguageIdentificationService service =
        LanguageIdentificationService.forTesting(
          identifyPossibleLanguages: (String text) async => [
            (languageTag: 'en-US', confidence: 0.98),
          ],
        );
    addTearDown(service.close);

    expect(await service.identifyLanguage('A sentence in English'), 'en');
  });

  test('maps German BCP-47 candidates to the app language code', () async {
    final LanguageIdentificationService service =
        LanguageIdentificationService.forTesting(
          identifyPossibleLanguages: (String text) async => [
            (languageTag: 'de-DE', confidence: 0.95),
          ],
        );
    addTearDown(service.close);

    expect(await service.identifyLanguage('Guten Morgen zusammen'), 'de');
  });

  test(
    'accepts a supported language from the expanded translator catalog',
    () async {
      final LanguageIdentificationService service =
          LanguageIdentificationService.forTesting(
            identifyPossibleLanguages: (String text) async => [
              (languageTag: 'pt-BR', confidence: 0.96),
            ],
          );
      addTearDown(service.close);

      expect(await service.identifyLanguage('Bom dia, tudo bem?'), 'pt');
    },
  );

  test('recognizes Japanese kana and kanji without calling ML Kit', () async {
    int detectorCalls = 0;
    final LanguageIdentificationService service =
        LanguageIdentificationService.forTesting(
          identifyPossibleLanguages: (String text) async {
            detectorCalls++;
            return [];
          },
        );
    addTearDown(service.close);

    expect(await service.identifyLanguage('こんにちは'), 'ja');
    expect(await service.identifyLanguage('日本語です'), 'ja');
    expect(detectorCalls, 0);
  });

  test(
    'returns null for short, unsupported, undetermined, or weak results',
    () async {
      int detectorCalls = 0;
      final LanguageIdentificationService service =
          LanguageIdentificationService.forTesting(
            confidenceThreshold: 0.6,
            identifyPossibleLanguages: (String text) async {
              detectorCalls++;
              return switch (text) {
                'unsupported text' => [(languageTag: 'xx', confidence: 0.99)],
                'ambiguous text' => [(languageTag: 'de', confidence: 0.45)],
                _ => [(languageTag: 'und', confidence: 0.99)],
              };
            },
          );
      addTearDown(service.close);

      expect(await service.identifyLanguage('hi'), isNull);
      expect(await service.identifyLanguage('unsupported text'), isNull);
      expect(await service.identifyLanguage('ambiguous text'), isNull);
      expect(await service.identifyLanguage('undetermined text'), isNull);
      expect(detectorCalls, 3);
    },
  );

  test('closes the native identifier only once', () async {
    int closeCalls = 0;
    final LanguageIdentificationService service =
        LanguageIdentificationService.forTesting(
          identifyPossibleLanguages: (String text) async => [],
          closeIdentifier: () async {
            closeCalls++;
          },
        );

    await Future.wait([service.close(), service.close()]);

    expect(closeCalls, 1);
    await expectLater(
      service.identifyLanguage('long enough input'),
      throwsStateError,
    );
  });
}
