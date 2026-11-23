/// Riverpod provider for the on-device language-identification service.
///
/// Constructs ML Kit only on Android and closes its native resources when the
/// provider is disposed.
///
/// Architecture position: services layer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'language_identification_service.dart';

/// Provides ML Kit language identification on Android, or null elsewhere.
final languageIdentificationServiceProvider =
    Provider<LanguageIdentificationService?>((Ref ref) {
      if (defaultTargetPlatform != TargetPlatform.android) return null;

      final LanguageIdentificationService service =
          LanguageIdentificationService();
      ref.onDispose(() {
        unawaited(service.close());
      });
      return service;
    });
