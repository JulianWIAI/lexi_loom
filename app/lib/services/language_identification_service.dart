/// On-device language identification with app-language filtering.
///
/// Wraps ML Kit so callers receive only supported language codes and can
/// release the native identifier through [close].
///
/// Architecture position: services layer.
library;

import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';

import 'translator_language.dart';

/// One language candidate returned by the native identifier.
typedef LanguageIdentificationCandidate = ({
  String languageTag,
  double confidence,
});

/// Function used to identify possible languages, injectable for unit tests.
typedef LanguageIdentificationDetector =
    Future<List<LanguageIdentificationCandidate>> Function(String text);

/// Releases native resources used by the language identifier.
typedef LanguageIdentifierCloser = Future<void> Function();

const double _defaultConfidenceThreshold = 0.5;
final Set<String> _supportedLanguageCodes = {
  for (final TranslatorLanguage language in TranslatorLanguage.catalog)
    language.code,
};

/// Identifies text locally and maps supported results to the app's language set.
class LanguageIdentificationService {
  /// Creates an ML Kit language identifier.
  ///
  /// [confidenceThreshold] must be between 0 and 1. Lower-confidence results
  /// are returned as null so callers can retain their last resolved language.
  factory LanguageIdentificationService({
    double confidenceThreshold = _defaultConfidenceThreshold,
  }) {
    assert(confidenceThreshold >= 0 && confidenceThreshold <= 1);
    final LanguageIdentifier identifier = LanguageIdentifier(
      confidenceThreshold: confidenceThreshold,
    );
    return LanguageIdentificationService._(
      confidenceThreshold: confidenceThreshold,
      identifyPossibleLanguages: (String text) async {
        final List<IdentifiedLanguage> candidates = await identifier
            .identifyPossibleLanguages(text);
        return candidates
            .map(
              (IdentifiedLanguage candidate) => (
                languageTag: candidate.languageTag,
                confidence: candidate.confidence,
              ),
            )
            .toList();
      },
      closeIdentifier: identifier.close,
    );
  }

  /// Creates a service backed by injected identification and cleanup functions.
  ///
  /// This constructor lets unit tests verify mapping without invoking a
  /// platform channel.
  LanguageIdentificationService.forTesting({
    required LanguageIdentificationDetector identifyPossibleLanguages,
    LanguageIdentifierCloser? closeIdentifier,
    double confidenceThreshold = _defaultConfidenceThreshold,
  }) : this._(
         confidenceThreshold: confidenceThreshold,
         identifyPossibleLanguages: identifyPossibleLanguages,
         closeIdentifier: closeIdentifier ?? _closeNoop,
       );

  LanguageIdentificationService._({
    required this._confidenceThreshold,
    required this._identifyPossibleLanguages,
    required this._closeIdentifier,
  }) : assert(_confidenceThreshold >= 0 && _confidenceThreshold <= 1);

  final double _confidenceThreshold;
  final LanguageIdentificationDetector _identifyPossibleLanguages;
  final LanguageIdentifierCloser _closeIdentifier;
  Future<void>? _closeFuture;

  bool get _isClosed => _closeFuture != null;

  /// Returns a supported language code, or null for ambiguous/unsupported text.
  ///
  /// Text shorter than three Unicode characters is not sent to ML Kit because
  /// short words are commonly ambiguous. Kana or CJK ideographs identify
  /// Japanese immediately; romanized Japanese remains subject to ML Kit and
  /// can be manually overridden in the Translate screen.
  Future<String?> identifyLanguage(String text) async {
    if (_isClosed) {
      throw StateError('LanguageIdentificationService is already closed.');
    }

    final String normalizedText = text.trim();
    if (normalizedText.runes.length < 3) return null;
    if (_containsJapaneseScript(normalizedText)) return 'ja';

    final List<LanguageIdentificationCandidate> candidates =
        await _identifyPossibleLanguages(normalizedText);
    if (candidates.isEmpty) return null;

    LanguageIdentificationCandidate? bestCandidate;
    for (final LanguageIdentificationCandidate candidate in candidates) {
      if (!candidate.confidence.isFinite ||
          candidate.confidence < 0 ||
          candidate.confidence > 1) {
        continue;
      }
      // Prefer the strongest candidate instead of relying on native list order.
      if (bestCandidate == null ||
          candidate.confidence > bestCandidate.confidence) {
        bestCandidate = candidate;
      }
    }

    if (bestCandidate == null ||
        bestCandidate.confidence < _confidenceThreshold ||
        bestCandidate.languageTag.toLowerCase() == 'und') {
      return null;
    }

    // ML Kit may return regional tags such as en-US; the app stores base codes.
    final String languageCode = bestCandidate.languageTag
        .split('-')
        .first
        .toLowerCase();
    return _supportedLanguageCodes.contains(languageCode) ? languageCode : null;
  }

  /// Closes the native identifier once and awaits its resource cleanup.
  Future<void> close() => _closeFuture ??= _closeIdentifier();

  static Future<void> _closeNoop() async {}

  static bool _containsJapaneseScript(String text) {
    // Kana and CJK ranges let kanji-only input resolve without a model call.
    for (final int codePoint in text.runes) {
      final bool isKana =
          (codePoint >= 0x3040 && codePoint <= 0x30ff) ||
          (codePoint >= 0x31f0 && codePoint <= 0x31ff) ||
          (codePoint >= 0xff66 && codePoint <= 0xff9d);
      final bool isCjkIdeograph =
          (codePoint >= 0x3400 && codePoint <= 0x4dbf) ||
          (codePoint >= 0x4e00 && codePoint <= 0x9fff) ||
          (codePoint >= 0xf900 && codePoint <= 0xfaff) ||
          (codePoint >= 0x20000 && codePoint <= 0x2fa1f);
      if (isKana || isCjkIdeograph) return true;
    }
    return false;
  }
}
