/// Riverpod provider for the platform vocabulary file service.
///
/// Architecture position: services layer — injectable by widget tests.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform_vocabulary_file_service.dart';
import 'vocabulary_file_service.dart';

/// Provides vocabulary JSON pick/share operations.
final vocabularyFileServiceProvider = Provider<VocabularyFileService>(
  (ref) => const PlatformVocabularyFileService(),
);
