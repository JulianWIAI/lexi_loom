/// Platform file actions for vocabulary import and export.
///
/// Architecture position: services layer — keeps picker and share packages
/// behind a testable interface.
library;

/// Picks vocabulary JSON and opens the system share sheet.
abstract interface class VocabularyFileService {
  /// Returns selected UTF-8 JSON, or null when the picker is cancelled.
  Future<String?> pickJson();

  /// Shares [json] as [fileName] through the platform share sheet.
  Future<void> shareJson(String json, {required String fileName});
}
