/// Fake [TranslationService] for unit tests.
///
/// Returns predictable results without touching the ML Kit platform channel.
/// Optionally simulates failures via [failWith] and controls
/// [isModelInstalled] via [modelInstalled].
///
/// Architecture position: test layer — imported only from app/test/.
library;

import 'package:lexi_loom/services/translation_service.dart';

/// Fake [TranslationService] for unit tests.
///
/// [modelInstalled] controls what [isModelInstalled] returns.
/// [failWith] makes [translate] throw the given error, simulating a service
/// failure (e.g. network error or missing model).
class FakeTranslationService implements TranslationService {
  /// Creates a fake with the given configuration.
  ///
  /// [modelInstalled] defaults to true so tests that do not care about model
  /// management work without extra setup.
  FakeTranslationService({
    this.modelInstalled = true,
    this.failWith,
    this.translationResult,
  });

  /// Returned by [isModelInstalled] for any language code.
  bool modelInstalled;

  /// When non-null, [translate] throws this object instead of returning.
  Object? failWith;

  /// Optional result returned by [translate] instead of its default marker.
  String? translationResult;

  /// Most recent translation input and language pair.
  String? lastText;
  String? lastFrom;
  String? lastTo;

  @override
  List<String> get supportedLanguages => [
    'en',
    'de',
    'fr',
    'es',
    'nl',
    'it',
    'ja',
  ];

  /// Returns `translated:<text>` to let tests verify the input was forwarded.
  ///
  /// Throws [failWith] when it is set, so callers can test error handling.
  @override
  Future<String> translate(String text, String from, String to) async {
    if (failWith != null) throw failWith!;
    lastText = text;
    lastFrom = from;
    lastTo = to;
    return translationResult ?? 'translated:$text';
  }

  /// No-op in the fake — model management is not relevant for unit tests.
  @override
  Future<void> ensureModel(String langCode) async {}

  /// Returns [modelInstalled] for every language code.
  @override
  Future<bool> isModelInstalled(String langCode) async => modelInstalled;

  /// No-op in the fake.
  @override
  Future<void> removeModel(String langCode) async {}
}
