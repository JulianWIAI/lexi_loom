/// Data classes for the speech model download/availability lifecycle.
///
/// Used by [SpeechModelManagerNotifier] and the speech models settings page.
///
/// Architecture position: services layer — shared between features and settings.
library;

/// Lifecycle stage of a Vosk model for one language.
enum SpeechModelStage {
  /// No Vosk model is available for download for this language.
  noModel,

  /// Model available but not yet downloaded.
  notDownloaded,

  /// HTTP download in progress.
  downloading,

  /// Zip extraction in progress (download complete, writing files).
  extracting,

  /// Download or extraction failed — [SpeechModelStatus.error] holds the text.
  error,

  /// Model directory present on disk and ready to load.
  downloaded,
}

/// Snapshot of a single language's Vosk model status.
class SpeechModelStatus {
  /// Creates a status snapshot.
  const SpeechModelStatus({
    required this.stage,
    this.progress = 0.0,
    this.diskBytes = 0,
    this.error,
    this.approxBytes = 0,
    this.modelName = '',
  });

  /// Current lifecycle stage.
  final SpeechModelStage stage;

  /// Download progress (0.0–1.0); only meaningful during [SpeechModelStage.downloading].
  final double progress;

  /// Bytes on disk after a successful download.
  final int diskBytes;

  /// Error message when [stage] is [SpeechModelStage.error].
  final String? error;

  /// Approximate model size in bytes (shown before download).
  final int approxBytes;

  /// Directory name of the model (e.g. "vosk-model-small-en-us-0.15").
  final String modelName;

  /// True when the model is downloaded and ready for use.
  bool get isReady => stage == SpeechModelStage.downloaded;

  /// Human-readable size string (e.g. "40 MB").
  String get sizeMb => '${(approxBytes / 1024 / 1024).round()} MB';

  /// Returns a copy with the given fields overridden.
  SpeechModelStatus copyWith({
    SpeechModelStage? stage,
    double? progress,
    int? diskBytes,
    String? error,
  }) => SpeechModelStatus(
    stage: stage ?? this.stage,
    progress: progress ?? this.progress,
    diskBytes: diskBytes ?? this.diskBytes,
    error: error ?? this.error,
    approxBytes: approxBytes,
    modelName: modelName,
  );
}
