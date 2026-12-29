/// Riverpod notifier that manages Vosk model downloads, deletions and status.
///
/// Each language in `kVoskModelCatalog` gets a [SpeechModelStatus] entry.
/// Languages without a catalog entry remain at [SpeechModelStage.noModel].
///
/// Models are stored in `getApplicationDocumentsDirectory()/vosk_models/<lang>/`.
/// The inner zip extracts to a named sub-folder containing an am/ or graph/
/// directory; [_findModelDir] locates it.
///
/// Architecture position: services layer — consumed by BrowseScreen and
/// SpeechModelsScreen.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'speech_model_status.dart';

// ---------------------------------------------------------------------------
// Model catalog
// ---------------------------------------------------------------------------

/// Metadata for a downloadable Vosk small model.
class VoskModelInfo {
  /// Creates immutable model metadata.
  const VoskModelInfo({
    required this.name,
    required this.url,
    required this.approxBytes,
  });

  /// Directory name (matches the zip base name).
  final String name;

  /// Download URL.
  final String url;

  /// Approximate size used as a progress denominator when Content-Length is absent.
  final int approxBytes;
}

/// Catalog of downloadable Vosk small models by language code.
const Map<String, VoskModelInfo> kVoskModelCatalog = {
  'en': VoskModelInfo(
    name: 'vosk-model-small-en-us-0.15',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip',
    approxBytes: 40 * 1024 * 1024,
  ),
  'de': VoskModelInfo(
    name: 'vosk-model-small-de-0.15',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-de-0.15.zip',
    approxBytes: 45 * 1024 * 1024,
  ),
  'es': VoskModelInfo(
    name: 'vosk-model-small-es-0.42',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-es-0.42.zip',
    approxBytes: 39 * 1024 * 1024,
  ),
  'fr': VoskModelInfo(
    name: 'vosk-model-small-fr-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-fr-0.22.zip',
    approxBytes: 41 * 1024 * 1024,
  ),
  'nl': VoskModelInfo(
    name: 'vosk-model-small-nl-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-nl-0.22.zip',
    approxBytes: 38 * 1024 * 1024,
  ),
  'it': VoskModelInfo(
    name: 'vosk-model-small-it-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-it-0.22.zip',
    approxBytes: 48 * 1024 * 1024,
  ),
  'ja': VoskModelInfo(
    name: 'vosk-model-small-ja-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-ja-0.22.zip',
    approxBytes: 48 * 1024 * 1024,
  ),
  'zh': VoskModelInfo(
    name: 'vosk-model-small-cn-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-cn-0.22.zip',
    approxBytes: 42 * 1024 * 1024,
  ),
  'vi': VoskModelInfo(
    name: 'vosk-model-small-vn-0.4',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-vn-0.4.zip',
    approxBytes: 32 * 1024 * 1024,
  ),
  'ru': VoskModelInfo(
    name: 'vosk-model-small-ru-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-ru-0.22.zip',
    approxBytes: 45 * 1024 * 1024,
  ),
};

// ---------------------------------------------------------------------------
// Notifier
// ---------------------------------------------------------------------------

/// Manages Vosk model downloads, deletions and on-disk detection.
///
/// State is a map from language code to [SpeechModelStatus].  Consumers watch
/// this notifier to reflect live download progress and react to availability
/// changes (e.g. enabling a mic button once a model is downloaded).
class SpeechModelManagerNotifier
    extends Notifier<Map<String, SpeechModelStatus>> {
  final Map<String, http.Client> _clients = {};

  @override
  Map<String, SpeechModelStatus> build() {
    // Initialise every catalog entry at notDownloaded; non-catalog languages
    // start at noModel.
    final Map<String, SpeechModelStatus> initial = {
      for (final MapEntry<String, VoskModelInfo> e in kVoskModelCatalog.entries)
        e.key: SpeechModelStatus(
          stage: SpeechModelStage.notDownloaded,
          approxBytes: e.value.approxBytes,
          modelName: e.value.name,
        ),
    };

    // Scan the documents directory for already-downloaded models.
    // The result is applied asynchronously via _applyStatus; build() returns
    // the preliminary map immediately so the UI renders without blocking.
    unawaited(_scanAll(initial.keys.toList()));

    return initial;
  }

  // ── Public operations ──────────────────────────────────────────────────────

  /// True when the model for [lang] is on disk and ready to load.
  bool isReady(String lang) => state[lang]?.isReady ?? false;

  /// Returns the absolute path of the model directory for [lang], or null
  /// when the model is not downloaded or the directory cannot be found.
  Future<String?> modelPath(String lang) async {
    if (!isReady(lang)) return null;
    final String slot = await _slotDir(lang);
    return _findModelDir(slot);
  }

  /// Downloads and extracts the model for [lang].
  ///
  /// No-op when [lang] is not in the catalog or is already downloaded/downloading.
  Future<void> download(String lang) async {
    final VoskModelInfo? info = kVoskModelCatalog[lang];
    if (info == null) return;
    final SpeechModelStatus? current = state[lang];
    if (current == null) return;
    if (current.stage == SpeechModelStage.downloading ||
        current.stage == SpeechModelStage.extracting ||
        current.stage == SpeechModelStage.downloaded) {
      return;
    }

    _applyStatus(
      lang,
      current.copyWith(
        stage: SpeechModelStage.downloading,
        progress: 0.0,
        error: null,
      ),
    );

    final http.Client client = http.Client();
    _clients[lang] = client;

    try {
      final String slot = await _slotDir(lang);
      Directory(slot).createSync(recursive: true);
      final String zipPath = p.join(slot, '_download.zip');
      final File zipFile = File(zipPath);

      final http.StreamedResponse response = await client.send(
        http.Request('GET', Uri.parse(info.url)),
      );

      final int total = response.contentLength ?? info.approxBytes;
      int received = 0;
      final IOSink sink = zipFile.openWrite();

      await for (final List<int> chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        _applyStatus(
          lang,
          state[lang]!.copyWith(progress: (received / total).clamp(0.0, 1.0)),
        );
      }
      await sink.close();

      _applyStatus(
        lang,
        state[lang]!.copyWith(stage: SpeechModelStage.extracting),
      );

      final Uint8List bytes = await zipFile.readAsBytes();
      final Archive archive = ZipDecoder().decodeBytes(bytes);
      for (final ArchiveFile file in archive.files) {
        if (!file.isFile) continue;
        final String outPath = p.join(slot, file.name);
        Directory(p.dirname(outPath)).createSync(recursive: true);
        File(outPath).writeAsBytesSync(file.content as List<int>);
      }
      await zipFile.delete();

      _applyStatus(
        lang,
        state[lang]!.copyWith(
          stage: SpeechModelStage.downloaded,
          diskBytes: _dirSizeBytes(Directory(slot)),
          progress: 1.0,
        ),
      );
    } on http.ClientException catch (e) {
      // Thrown when the client is closed during download (cancel tap).
      final SpeechModelStatus? s = state[lang];
      if (s != null && s.stage != SpeechModelStage.notDownloaded) {
        _applyStatus(
          lang,
          s.copyWith(
            stage: SpeechModelStage.error,
            error: 'Download cancelled: $e',
          ),
        );
      }
    } catch (e) {
      _applyStatus(
        lang,
        state[lang]!.copyWith(
          stage: SpeechModelStage.error,
          error: e.toString(),
        ),
      );
    } finally {
      _clients.remove(lang);
    }
  }

  /// Cancels an in-flight download by closing its HTTP client.
  void cancel(String lang) {
    _clients[lang]?.close();
    _clients.remove(lang);
    _applyStatus(
      lang,
      state[lang]!.copyWith(
        stage: SpeechModelStage.notDownloaded,
        progress: 0.0,
      ),
    );
  }

  /// Deletes the downloaded model directory for [lang].
  Future<void> delete(String lang) async {
    final String slot = await _slotDir(lang);
    try {
      await Directory(slot).delete(recursive: true);
    } catch (_) {}
    _applyStatus(
      lang,
      state[lang]!.copyWith(
        stage: SpeechModelStage.notDownloaded,
        diskBytes: 0,
        error: null,
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Scans the documents directory and updates status for each downloaded model.
  Future<void> _scanAll(List<String> langs) async {
    for (final String lang in langs) {
      final String slot = await _slotDir(lang);
      final String? modelDir = _findModelDir(slot);
      if (modelDir != null) {
        final SpeechModelStatus? s = state[lang];
        if (s != null && !s.isReady) {
          _applyStatus(
            lang,
            s.copyWith(
              stage: SpeechModelStage.downloaded,
              diskBytes: _dirSizeBytes(Directory(slot)),
            ),
          );
        }
      }
    }
  }

  /// Returns the absolute path to the language's model slot directory.
  Future<String> _slotDir(String lang) async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return p.join(docs.path, 'vosk_models', lang);
  }

  /// Finds the Vosk model directory inside [base] by looking for am/ or graph/.
  String? _findModelDir(String base) {
    try {
      for (final FileSystemEntity entry in Directory(base).listSync()) {
        if (entry is! Directory) continue;
        final String path = entry.path;
        if (Directory(p.join(path, 'am')).existsSync() ||
            Directory(p.join(path, 'graph')).existsSync()) {
          return path;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Returns the total size of all files under [dir] in bytes.
  int _dirSizeBytes(Directory dir) {
    int total = 0;
    try {
      for (final FileSystemEntity e in dir.listSync(recursive: true)) {
        if (e is File) total += e.lengthSync();
      }
    } catch (_) {}
    return total;
  }

  /// Applies a status update for [lang] by rebuilding the state map.
  void _applyStatus(String lang, SpeechModelStatus status) {
    state = {...state, lang: status};
  }
}
