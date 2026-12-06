/// Riverpod provider for the [TranslationService] instance.
///
/// Returns a [MlKitTranslationService] on Android, and null on all other
/// platforms (Windows desktop, etc.). The translate screen checks for null
/// and shows "not available on this platform" when null is returned.
///
/// Architecture position: services layer — imported by [TranslateScreen] and
/// any widget that needs to trigger translation or model management.
library;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ml_kit_translation_service.dart';
import 'translation_service.dart';

/// Provides the [TranslationService] for the current platform, or null when
/// translation is not available (e.g. desktop).
///
/// A [Provider] is used (not FutureProvider) because service construction is
/// synchronous — the service has no async init; individual operations are async.
final translationServiceProvider = Provider<TranslationService?>((Ref ref) {
  // ML Kit translation is only available on Android via Google Play Services.
  // On other platforms (Windows, Linux, macOS) return null so the UI can show
  // the "not available on this platform" fallback.
  if (defaultTargetPlatform == TargetPlatform.android) {
    return MlKitTranslationService();
  }
  return null;
});
