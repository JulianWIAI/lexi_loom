// SPIKE: throwaway development screen — delete after Phase 4A decision.
//
// Fully-functional Phase 4A diagnostics screen. Shows:
//   1. Per-language Vosk model management (download with progress, cancel,
//      delete, load, load timing, full error text).
//   2. Per-language platform availability chip (Supported / Needs offline pack
//      / Not available).
//   3. Per-phrase test with platform recognizer AND Vosk — partial results live,
//      final result with timing.
//
// Downloads are made directly into getApplicationDocumentsDirectory()/vosk_models/
// so they survive app restarts without adb. Models are detected on startup.
//
// Architecture position: spike/ layer — not part of the production feature set.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../services/platform_speech_recognition_service.dart';
import '../services/speech_recognition_service.dart';
import '../services/vosk_plugin_adapter.dart';
import '../services/vosk_speech_controller.dart';
import '../core/kana_to_romaji.dart';

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

/// All seven app language codes in display order.
const List<String> _kAllLangs = ['en', 'de', 'es', 'fr', 'nl', 'it', 'ja'];

/// Vosk small-model details per language code.
///
/// Japanese has no small Vosk model from alphacephei — the 'ja' key is absent
/// intentionally. The UI shows "no model available" for 'ja'.
const Map<String, _VoskModelInfo> _kVoskModels = {
  'en': _VoskModelInfo(
    name: 'vosk-model-small-en-us-0.15',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip',
    approxBytes: 40 * 1024 * 1024,
  ),
  'de': _VoskModelInfo(
    name: 'vosk-model-small-de-0.15',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-de-0.15.zip',
    approxBytes: 45 * 1024 * 1024,
  ),
  'es': _VoskModelInfo(
    name: 'vosk-model-small-es-0.42',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-es-0.42.zip',
    approxBytes: 39 * 1024 * 1024,
  ),
  'fr': _VoskModelInfo(
    name: 'vosk-model-small-fr-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-fr-0.22.zip',
    approxBytes: 41 * 1024 * 1024,
  ),
  'nl': _VoskModelInfo(
    name: 'vosk-model-small-nl-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-nl-0.22.zip',
    approxBytes: 38 * 1024 * 1024,
  ),
  'it': _VoskModelInfo(
    name: 'vosk-model-small-it-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-it-0.22.zip',
    approxBytes: 48 * 1024 * 1024,
  ),
  'ja': _VoskModelInfo(
    name: 'vosk-model-small-ja-0.22',
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-ja-0.22.zip',
    approxBytes: 48 * 1024 * 1024,
  ),
};

/// Hardcoded test phrases per language for the Phase 4A accuracy measurement.
///
/// Ten phrases per language covering a range of lengths and phonetic patterns.
const Map<String, List<String>> _kTestPhrases = {
  'en': [
    'hello world',
    'the cat sat on the mat',
    'I would like a coffee please',
    'how are you today',
    'the weather is nice',
    'open the window',
    'please turn off the light',
    'what time is it',
    'I need help',
    'good morning everyone',
  ],
  'de': [
    'hallo Welt',
    'die Katze sitzt auf der Matte',
    'ich hätte gerne einen Kaffee',
    'wie geht es Ihnen heute',
    'das Wetter ist schön',
    'bitte öffnen Sie das Fenster',
    'schalten Sie bitte das Licht aus',
    'wie spät ist es',
    'ich brauche Hilfe',
    'guten Morgen alle zusammen',
  ],
  'es': [
    'hola mundo',
    'el gato se sentó en la alfombra',
    'me gustaría un café por favor',
    'cómo estás hoy',
    'hace buen tiempo',
    'abre la ventana',
    'apaga la luz',
    'qué hora es',
    'necesito ayuda',
    'buenos días a todos',
  ],
  'fr': [
    'bonjour le monde',
    'le chat est assis sur le tapis',
    'je voudrais un café',
    "comment allez-vous aujourd'hui",
    'le temps est beau',
    "ouvrez la fenêtre s'il vous plaît",
    'éteignez la lumière',
    'quelle heure est-il',
    "j'ai besoin d'aide",
    'bonjour tout le monde',
  ],
  'nl': [
    'hallo wereld',
    'de kat zat op de mat',
    'ik wil graag een koffie',
    'hoe gaat het vandaag',
    'het weer is mooi',
    'open het raam',
    'doe het licht uit',
    'hoe laat is het',
    'ik heb hulp nodig',
    'goedemorgen iedereen',
  ],
  'it': [
    'ciao mondo',
    'il gatto sedeva sul tappeto',
    'vorrei un caffè per favore',
    'come stai oggi',
    'il tempo è bello',
    'apri la finestra',
    'spegni la luce',
    'che ore sono',
    'ho bisogno di aiuto',
    'buongiorno a tutti',
  ],
  'ja': [
    'こんにちは',
    'ねこはまっとにすわっています',
    'コーヒーをいただけますか',
    '今日はいかがですか',
    'いいお天気ですね',
    '窓を開けてください',
    '電気を消してください',
    '何時ですか',
    'お願いします',
    'おはようございます',
  ],
};

// ---------------------------------------------------------------------------
// Data classes
// ---------------------------------------------------------------------------

/// Metadata for a downloadable Vosk small model.
class _VoskModelInfo {
  /// Creates immutable model metadata.
  const _VoskModelInfo({
    required this.name,
    required this.url,
    required this.approxBytes,
  });

  /// Directory name of the extracted model (matches the zip base name).
  final String name;

  /// Download URL for the zip archive.
  final String url;

  /// Approximate download+extract size in bytes; used as the progress denominator
  /// when the server does not return Content-Length.
  final int approxBytes;

  /// Human-readable size string (e.g. "40 MB").
  String get sizeMb => '${(approxBytes / 1024 / 1024).round()} MB';
}

/// Stage of a Vosk model's lifecycle for one language.
enum _VoskStage {
  /// No model directory present on disk.
  notDownloaded,

  /// HTTP download in progress.
  downloading,

  /// Zip extraction in progress (download done, writing files).
  extracting,

  /// Download or extraction failed — [_LangState.error] holds the message.
  downloadError,

  /// Model directory present on disk and ready to load.
  downloaded,

  /// [VoskFlutterPlugin.createModel] running.
  loading,

  /// [VoskFlutterPlugin.createModel] threw — [_LangState.error] holds the text.
  loadError,

  /// Model loaded and [_LangState.speechService] is ready to use.
  loaded,
}

/// Runtime state for one language in the spike screen.
///
/// Mutable — the [_SpeechSpikeScreenState] holds one instance per language and
/// calls [setState] after each mutation.
class _LangState {
  /// Creates default state (not downloaded).
  _LangState();

  /// Current lifecycle stage.
  _VoskStage stage = _VoskStage.notDownloaded;

  /// Download progress from 0.0 to 1.0; only meaningful during [_VoskStage.downloading].
  double downloadProgress = 0.0;

  /// Bytes of the model directory on disk after a successful download/extract.
  int diskBytes = 0;

  /// Full error message (download failure or Vosk load exception).
  String? error;

  /// Load time in milliseconds from [VoskFlutterPlugin.createModel].
  int? loadMs;

  /// Active Vosk service handle after a successful load, used for recognition.
  ///
  /// The underlying Model/Recognizer/SpeechService are owned by
  /// [VoskSpeechController]; we only hold the handle here.
  VoskServiceHandle? speechService;
}

/// Availability of the platform STT engine for one language.
enum _PlatformAvail {
  /// Platform engine initialized and the language locale is listed.
  supported,

  /// Platform engine works but this language is not in the locale list —
  /// the user needs to install the offline speech pack.
  needsPack,

  /// Platform engine failed to initialize (no recognizer on the device).
  notAvailable,
}

/// Holds partial and final results for one test phrase.
///
/// Both platform and Vosk columns share this object so the tile can render both.
class _PhraseResult {
  /// Current platform STT text (partial while listening, final afterwards).
  String platform = '';

  /// Current Vosk STT text (partial while listening, final afterwards).
  String vosk = '';

  /// Wall-clock ms for platform recognition (start → final result).
  int? platformMs;

  /// Wall-clock ms for Vosk recognition (start → final result via onResult).
  int? voskMs;

  /// True while the platform engine is listening for this phrase.
  bool platformListening = false;

  /// True while Vosk is listening for this phrase.
  bool voskListening = false;
}

// ---------------------------------------------------------------------------
// Main widget
// ---------------------------------------------------------------------------

/// Phase 4A spike screen: model management, platform diagnostics, phrase tests.
///
/// Reached via Settings → Developer in the production navigation shell.
/// Self-contained: instantiates services directly (not via providers) since
/// this is a temporary evaluation tool.
class SpeechSpikeScreen extends StatefulWidget {
  /// Creates the speech spike screen.
  const SpeechSpikeScreen({super.key});

  @override
  State<SpeechSpikeScreen> createState() => _SpeechSpikeScreenState();
}

class _SpeechSpikeScreenState extends State<SpeechSpikeScreen> {
  // ── Platform STT diagnostics ──────────────────────────────────────────────

  /// null = still running initialize(); non-null = done.
  bool? _platformInitOk;

  /// Total number of locales returned by speech_to_text.locales().
  int _platformLocaleCount = 0;

  /// Per-language platform availability, populated after [_initPlatform].
  final Map<String, _PlatformAvail> _platformAvail = {};

  // ── Vosk state ────────────────────────────────────────────────────────────

  /// Runtime state per language code.
  final Map<String, _LangState> _langStates = {
    for (final String k in _kAllLangs) k: _LangState(),
  };

  /// Active HTTP clients keyed by language code, used to cancel in-flight
  /// downloads when the user taps "Cancel" or the screen is disposed.
  final Map<String, http.Client> _downloadClients = {};

  /// Serialises Vosk model switches to avoid "SpeechService instance already
  /// exists" PlatformExceptions when the user switches language quickly.
  final VoskSpeechController _voskController = VoskSpeechController(
    RealVoskPluginAdapter(),
  );

  // ── Platform phrase testing ───────────────────────────────────────────────

  /// Currently selected language code for the phrase test section.
  String _selectedLang = 'en';

  /// Results indexed by phrase position (0–9).
  final List<_PhraseResult> _results = List.generate(
    10,
    (_) => _PhraseResult(),
  );

  /// Index of the phrase currently listened to by the platform engine, or null.
  int? _platformListeningIndex;

  /// Index of the phrase currently listened to by Vosk, or null.
  int? _voskListeningIndex;

  /// Stopwatch reused for timing both platform and Vosk sessions.
  final Stopwatch _sw = Stopwatch();

  // The platform service wraps speech_to_text. Direct instantiation is
  // intentional: this is a spike, not production code.
  final SpeechRecognitionService _service = PlatformSpeechRecognitionService();

  // ── Vosk recognition subscriptions ───────────────────────────────────────

  /// Subscription to the active Vosk partial-result stream.
  StreamSubscription<String>? _voskPartialSub;

  /// Subscription to the active Vosk final-result stream.
  StreamSubscription<String>? _voskResultSub;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    // Run diagnostics after first frame so the UI renders immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPlatform();
      _scanAllModels();
    });
  }

  @override
  void dispose() {
    // Cancel any in-flight downloads so we don't leak HTTP connections.
    for (final http.Client c in _downloadClients.values) {
      c.close();
    }
    _downloadClients.clear();

    // Cancel Vosk stream subscriptions.
    _voskPartialSub?.cancel();
    _voskResultSub?.cancel();

    // Dispose the active Vosk model/service through the controller.
    _voskController.dispose();

    _service.cancel();
    super.dispose();
  }

  // ── Platform diagnostics ─────────────────────────────────────────────────

  /// Initializes speech_to_text and fills [_platformAvail] for all 7 languages.
  Future<void> _initPlatform() async {
    final SpeechToText speech = SpeechToText();
    // onError suppresses uncaught error logs; we capture the bool return value.
    final bool ok = await speech.initialize(onError: (_) {});
    if (!mounted) return;

    if (!ok) {
      setState(() {
        _platformInitOk = false;
        for (final String lang in _kAllLangs) {
          _platformAvail[lang] = _PlatformAvail.notAvailable;
        }
      });
      return;
    }

    final List<LocaleName> locales = await speech.locales();
    if (!mounted) return;

    final Map<String, _PlatformAvail> avail = {};
    for (final String lang in _kAllLangs) {
      // Match our short codes against the full locale IDs (e.g. 'de-DE').
      final bool found = locales.any(
        (LocaleName l) => l.localeId.startsWith(lang),
      );
      avail[lang] = found ? _PlatformAvail.supported : _PlatformAvail.needsPack;
    }

    setState(() {
      _platformInitOk = true;
      _platformLocaleCount = locales.length;
      _platformAvail.addAll(avail);
    });
  }

  // ── Vosk model directory helpers ─────────────────────────────────────────

  /// Returns the base directory for all Vosk models in app documents storage.
  ///
  /// Uses [getApplicationDocumentsDirectory] so the directory persists across
  /// restarts and is accessible without adb.
  Future<String> _voskBaseDir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return p.join(docs.path, 'vosk_models');
  }

  /// Returns the absolute path to the language-specific model slot directory.
  ///
  /// The zip contents land inside a named sub-folder (e.g. `vosk-model-small-en-us-0.15/`).
  /// [_findModelDir] walks one level to find the directory that contains `am/` or `graph/`.
  Future<String> _slotDir(String lang) async {
    final String base = await _voskBaseDir();
    return p.join(base, lang);
  }

  /// Walks [base] one level deep to find the Vosk model directory.
  ///
  /// A Vosk model directory always contains either an `am/` or a `graph/`
  /// subdirectory. The zip creates one child directory (the model name), so we
  /// check the base itself first, then its direct children.
  ///
  /// Returns null when no model directory is found.
  String? _findModelDir(String base) {
    final Directory d = Directory(base);
    if (!d.existsSync()) return null;

    // Check whether the base itself is a model directory.
    if (_isModelDir(base)) return base;

    // Otherwise walk one level of children.
    for (final FileSystemEntity e in d.listSync()) {
      if (e is Directory && _isModelDir(e.path)) return e.path;
    }
    return null;
  }

  /// Returns true when [path] contains an `am/` or `graph/` subdirectory,
  /// which are the canonical markers of a Vosk model directory.
  bool _isModelDir(String path) =>
      Directory(p.join(path, 'am')).existsSync() ||
      Directory(p.join(path, 'graph')).existsSync();

  /// Recursively sums the byte sizes of all files under [dir].
  int _dirSizeBytes(Directory dir) {
    if (!dir.existsSync()) return 0;
    int total = 0;
    for (final FileSystemEntity e in dir.listSync(recursive: true)) {
      if (e is File) total += e.lengthSync();
    }
    return total;
  }

  // ── Vosk model scan ───────────────────────────────────────────────────────

  /// Scans the documents directory for already-downloaded models on startup.
  ///
  /// Updates the [_VoskStage.downloaded] state for each language that already
  /// has a valid model directory, so previous downloads survive restarts.
  Future<void> _scanAllModels() async {
    for (final String lang in _kVoskModels.keys) {
      await _scanModel(lang);
    }
  }

  /// Checks whether lang's model slot already contains a valid model directory
  /// and updates [_langStates] accordingly.
  Future<void> _scanModel(String lang) async {
    final String slot = await _slotDir(lang);
    final String? modelDir = _findModelDir(slot);

    if (!mounted) return;
    setState(() {
      final _LangState s = _langStates[lang]!;
      if (modelDir != null) {
        // Only update stage when it is not already further along (loaded, etc.).
        if (s.stage == _VoskStage.notDownloaded ||
            s.stage == _VoskStage.downloadError) {
          s.stage = _VoskStage.downloaded;
        }
        s.diskBytes = _dirSizeBytes(Directory(slot));
      }
    });
  }

  // ── Vosk model download ───────────────────────────────────────────────────

  /// Downloads and extracts the Vosk model for [lang].
  ///
  /// Uses streaming HTTP so progress can be reported; writes the zip to a temp
  /// file, extracts it to the slot directory, then deletes the zip.
  /// Cancellation is supported by calling [_cancelDownload].
  Future<void> _downloadModel(String lang) async {
    final _VoskModelInfo info = _kVoskModels[lang]!;
    final _LangState state = _langStates[lang]!;

    setState(() {
      state.stage = _VoskStage.downloading;
      state.downloadProgress = 0.0;
      state.error = null;
    });

    final http.Client client = http.Client();
    _downloadClients[lang] = client;

    try {
      final String slot = await _slotDir(lang);
      Directory(slot).createSync(recursive: true);

      final String zipPath = p.join(slot, '_download.zip');
      final File zipFile = File(zipPath);

      // Streaming download — avoids holding the entire zip in memory.
      final http.StreamedResponse response = await client.send(
        http.Request('GET', Uri.parse(info.url)),
      );

      final int total = response.contentLength ?? info.approxBytes;
      int received = 0;
      final IOSink sink = zipFile.openWrite();

      await for (final List<int> chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (mounted) {
          // Update progress bar; clamp to 1.0 when Content-Length was an estimate.
          setState(() {
            state.downloadProgress = (received / total).clamp(0.0, 1.0);
          });
        }
      }
      await sink.close();

      // Switch to extracting stage while we write files to disk.
      if (mounted) setState(() => state.stage = _VoskStage.extracting);

      // Decode the zip and write each file to the slot directory.
      final Uint8List bytes = await zipFile.readAsBytes();
      final Archive archive = ZipDecoder().decodeBytes(bytes);
      for (final ArchiveFile file in archive.files) {
        if (!file.isFile) continue;
        final String outPath = p.join(slot, file.name);
        Directory(p.dirname(outPath)).createSync(recursive: true);
        File(outPath).writeAsBytesSync(file.content as List<int>);
      }

      // Delete the temporary zip to free disk space.
      await zipFile.delete();

      // Record final disk usage and mark as downloaded.
      if (mounted) {
        setState(() {
          state.stage = _VoskStage.downloaded;
          state.diskBytes = _dirSizeBytes(Directory(slot));
          state.downloadProgress = 1.0;
        });
      }
    } on http.ClientException catch (e) {
      // Client.close() during a download throws ClientException — treat as cancel.
      if (mounted && state.stage != _VoskStage.notDownloaded) {
        setState(() {
          state.stage = _VoskStage.downloadError;
          state.error = 'Download cancelled or connection error: $e';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          state.stage = _VoskStage.downloadError;
          state.error = e.toString();
        });
      }
    } finally {
      _downloadClients.remove(lang);
    }
  }

  /// Cancels an in-flight download for [lang] by closing its HTTP client.
  ///
  /// Resets the stage to [_VoskStage.notDownloaded] so the user can retry.
  void _cancelDownload(String lang) {
    _downloadClients[lang]?.close();
    _downloadClients.remove(lang);
    if (mounted) {
      setState(() {
        _langStates[lang]!.stage = _VoskStage.notDownloaded;
        _langStates[lang]!.downloadProgress = 0.0;
      });
    }
  }

  /// Deletes the downloaded model directory for [lang] and resets state.
  Future<void> _deleteModel(String lang) async {
    final String slot = await _slotDir(lang);
    try {
      await Directory(slot).delete(recursive: true);
    } catch (_) {
      // Ignore if directory didn't exist.
    }
    if (mounted) {
      setState(() {
        final _LangState s = _langStates[lang]!;
        s.stage = _VoskStage.notDownloaded;
        s.diskBytes = 0;
        s.loadMs = null;
        s.error = null;
        s.speechService = null;
      });
    }
  }

  // ── Vosk model load ───────────────────────────────────────────────────────

  /// Loads the Vosk model for [lang] via [VoskSpeechController].
  ///
  /// The controller serialises requests so rapid taps cannot create two
  /// concurrent SpeechService instances (which would throw
  /// PlatformException(INITIALIZE_FAIL, "SpeechService instance already
  /// exists")).  On success the returned [VoskServiceHandle] is stored in
  /// [_LangState.speechService] so the Vosk mic button becomes enabled.
  Future<void> _loadVoskModel(String lang) async {
    final _LangState state = _langStates[lang]!;
    final String slot = await _slotDir(lang);
    final String? modelDir = _findModelDir(slot);
    if (modelDir == null) return;

    setState(() {
      state.stage = _VoskStage.loading;
      state.error = null;
    });

    final Stopwatch sw = Stopwatch()..start();
    try {
      // loadModel disposes any previously active model before loading the new
      // one, and queues concurrent calls so they never overlap.
      final VoskServiceHandle handle = await _voskController.loadModel(
        modelDir,
        lang,
      );
      sw.stop();

      if (mounted) {
        setState(() {
          state.stage = _VoskStage.loaded;
          state.speechService = handle;
          state.loadMs = sw.elapsedMilliseconds;
        });
      }
    } catch (e) {
      sw.stop();
      if (mounted) {
        setState(() {
          state.stage = _VoskStage.loadError;
          state.error = e.toString();
          state.loadMs = sw.elapsedMilliseconds;
        });
      }
    }
  }

  // ── Vosk recognition ─────────────────────────────────────────────────────

  /// Starts Vosk recognition for the phrase at [index] using [_selectedLang].
  ///
  /// Subscribes to onPartial() and onResult() streams, updates [_results] live,
  /// and records timing when the final result arrives.
  Future<void> _startVoskListening(int index) async {
    final _LangState state = _langStates[_selectedLang]!;
    final VoskServiceHandle? service = state.speechService;
    if (service == null) return;

    // Cancel any previous subscriptions before starting a new session.
    await _voskPartialSub?.cancel();
    await _voskResultSub?.cancel();

    setState(() {
      _results[index].vosk = '';
      _results[index].voskMs = null;
      _results[index].voskListening = true;
      _voskListeningIndex = index;
    });

    _sw
      ..reset()
      ..start();

    // onPartial emits JSON like {"partial":"hello wor"} — extract the text.
    _voskPartialSub = service.onPartial().listen((String json) {
      final String partial = _extractVoskText(json, 'partial');
      if (mounted && _voskListeningIndex == index) {
        setState(() => _results[index].vosk = partial);
      }
    });

    // onResult emits JSON like {"text":"hello world"} after stop().
    _voskResultSub = service.onResult().listen((String json) {
      _sw.stop();
      final String text = _extractVoskText(json, 'text');
      if (mounted) {
        setState(() {
          _results[index].vosk = text;
          _results[index].voskMs = _sw.elapsedMilliseconds;
          _results[index].voskListening = false;
          _voskListeningIndex = null;
        });
      }
    });

    await service.start();
  }

  /// Stops Vosk recognition for the current session, flushing the final result.
  ///
  /// [SpeechService.stop] causes the final result to be emitted on [onResult()].
  Future<void> _stopVoskListening() async {
    final int? idx = _voskListeningIndex;
    if (idx == null) return;

    final VoskServiceHandle? service =
        _langStates[_selectedLang]?.speechService;
    await service?.stop();

    // State update happens in the onResult listener above.
  }

  /// Extracts a text value from a Vosk JSON result string.
  ///
  /// Vosk emits either `{"partial":"…"}` or `{"text":"…"}`.
  /// Returns an empty string if parsing fails (defensive — the stream
  /// should always be valid JSON in practice).
  String _extractVoskText(String json, String key) {
    try {
      final dynamic decoded = jsonDecode(json);
      if (decoded is Map) return (decoded[key] as String?) ?? '';
    } catch (_) {
      // Fall through to return empty string.
    }
    return '';
  }

  // ── Platform phrase listening ─────────────────────────────────────────────

  /// Starts platform STT listening for the phrase at [index].
  Future<void> _listenPlatform(int index) async {
    // Cancel any active session before starting a new one.
    if (_platformListeningIndex != null) {
      await _service.cancel();
      if (mounted) {
        setState(() {
          _results[_platformListeningIndex!].platformListening = false;
          _platformListeningIndex = null;
        });
      }
    }

    setState(() {
      _results[index].platform = '';
      _results[index].platformMs = null;
      _results[index].platformListening = true;
      _platformListeningIndex = index;
    });

    _sw
      ..reset()
      ..start();

    await _service.startListening(
      _selectedLang,
      onPartial: (SpeechResult r) {
        if (mounted && _platformListeningIndex == index) {
          setState(() => _results[index].platform = r.text);
        }
      },
      onFinal: (SpeechResult r) {
        _sw.stop();
        if (mounted) {
          setState(() {
            _results[index].platform = r.text;
            _results[index].platformMs = _sw.elapsedMilliseconds;
            _results[index].platformListening = false;
            _platformListeningIndex = null;
          });
        }
      },
    );
  }

  /// Stops any in-progress platform recognition early.
  Future<void> _stopPlatform() async {
    if (_platformListeningIndex == null) return;
    await _service.stopListening();
    if (mounted) {
      setState(() {
        _results[_platformListeningIndex!].platformListening = false;
        _platformListeningIndex = null;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> phrases = _kTestPhrases[_selectedLang] ?? [];
    final _LangState selectedState = _langStates[_selectedLang]!;
    final bool voskReady =
        selectedState.stage == _VoskStage.loaded &&
        selectedState.speechService != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Speech Spike (4A)'),
        actions: [
          // Global stop button visible while any recognizer is running.
          if (_platformListeningIndex != null)
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: 'Stop platform listening',
              onPressed: _stopPlatform,
            ),
          if (_voskListeningIndex != null)
            IconButton(
              icon: const Icon(Icons.stop_circle),
              tooltip: 'Stop Vosk listening',
              onPressed: _stopVoskListening,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // ── 1. Vosk model management table ──────────────────────────────
          _VoskModelCard(
            langStates: _langStates,
            platformAvail: _platformAvail,
            platformInitOk: _platformInitOk,
            platformLocaleCount: _platformLocaleCount,
            onDownload: _downloadModel,
            onCancel: _cancelDownload,
            onDelete: _deleteModel,
            onLoad: _loadVoskModel,
          ),

          const Divider(height: 24),

          // ── 2. Language picker for phrase test ───────────────────────────
          _buildLanguagePicker(theme),

          const Divider(height: 8),

          // ── 3. Phrase list (platform + Vosk columns) ─────────────────────
          for (int i = 0; i < phrases.length; i++)
            _PhraseTile(
              index: i,
              phrase: phrases[i],
              result: _results[i],
              platformEnabled:
                  (_platformAvail[_selectedLang] == _PlatformAvail.supported) &&
                  _platformListeningIndex == null,
              // Vosk mic disabled for 'ja' (no model) and when not loaded.
              voskEnabled:
                  voskReady &&
                  _voskListeningIndex == null &&
                  _kVoskModels.containsKey(_selectedLang),
              voskUnavailable: !_kVoskModels.containsKey(_selectedLang),
              lang: _selectedLang,
              onPlatformMic: () => _listenPlatform(i),
              onPlatformStop: _results[i].platformListening
                  ? _stopPlatform
                  : null,
              onVoskMic: () => _startVoskListening(i),
              onVoskStop: _results[i].voskListening ? _stopVoskListening : null,
              theme: theme,
            ),
        ],
      ),
    );
  }

  /// Builds the language picker dropdown with per-language platform availability.
  Widget _buildLanguagePicker(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Test language',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedLang,
                  isDense: true,
                  items: [
                    for (final String lang in _kTestPhrases.keys)
                      DropdownMenuItem<String>(value: lang, child: Text(lang)),
                  ],
                  onChanged: (String? v) {
                    if (v != null) {
                      setState(() {
                        _selectedLang = v;
                        // Clear results when switching language.
                        for (final _PhraseResult r in _results) {
                          r.platform = '';
                          r.vosk = '';
                          r.platformMs = null;
                          r.voskMs = null;
                          r.platformListening = false;
                          r.voskListening = false;
                        }
                        _platformListeningIndex = null;
                        _voskListeningIndex = null;
                      });
                    }
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _PlatformAvailChip(
            avail: _platformAvail[_selectedLang],
            theme: theme,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vosk model card
// ---------------------------------------------------------------------------

/// Card showing the per-language Vosk model management table.
///
/// One row per language: lang code, disk size or "not downloaded", download/
/// cancel/delete button, load button, load time, error text.
/// A linear progress bar replaces the size cell during download.
///
/// Extracted as a [StatelessWidget] to keep [_SpeechSpikeScreenState.build]
/// readable. Receives callbacks rather than a reference to the parent state.
class _VoskModelCard extends StatelessWidget {
  /// Creates the Vosk model management card.
  const _VoskModelCard({
    required this.langStates,
    required this.platformAvail,
    required this.platformInitOk,
    required this.platformLocaleCount,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
    required this.onLoad,
  });

  /// Runtime state for every language.
  final Map<String, _LangState> langStates;

  /// Platform availability per language (may be empty while checking).
  final Map<String, _PlatformAvail> platformAvail;

  /// Whether platform STT initialized successfully; null while checking.
  final bool? platformInitOk;

  /// Total locale count reported by speech_to_text.
  final int platformLocaleCount;

  /// Called when the user taps "Download" for a language.
  final void Function(String lang) onDownload;

  /// Called when the user taps "Cancel" during a download.
  final void Function(String lang) onCancel;

  /// Called when the user taps "Delete" for a downloaded model.
  final void Function(String lang) onDelete;

  /// Called when the user taps "Load" for a downloaded model.
  final void Function(String lang) onLoad;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Vosk Model Manager', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            // Brief platform STT summary.
            Text(
              platformInitOk == null
                  ? 'Platform STT: checking…'
                  : platformInitOk!
                  ? 'Platform STT: OK — $platformLocaleCount locales'
                  : 'Platform STT: failed to initialize',
              style: theme.textTheme.bodySmall?.copyWith(
                color: platformInitOk == false
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            // Header row for the model table.
            Row(
              children: [
                const SizedBox(
                  width: 32,
                  child: Text('Lang', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Text('Size / Status', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(
                  width: 60,
                  child: Text('Platform', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(
                  width: 100,
                  child: Text('Action', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const Divider(height: 8),
            // One row per language.
            for (final String lang in _kAllLangs)
              _VoskModelRow(
                lang: lang,
                state: langStates[lang]!,
                avail: platformAvail[lang],
                hasModel: _kVoskModels.containsKey(lang),
                onDownload: () => onDownload(lang),
                onCancel: () => onCancel(lang),
                onDelete: () => onDelete(lang),
                onLoad: () => onLoad(lang),
                theme: theme,
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vosk model row
// ---------------------------------------------------------------------------

/// One row in the Vosk model table for a single language.
///
/// Shows: lang code, disk size or progress bar, platform availability chip,
/// and an action button appropriate for the current [_VoskStage].
class _VoskModelRow extends StatelessWidget {
  /// Creates a single model-table row.
  const _VoskModelRow({
    required this.lang,
    required this.state,
    required this.avail,
    required this.hasModel,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
    required this.onLoad,
    required this.theme,
  });

  /// The two-letter language code.
  final String lang;

  /// Runtime state for this language.
  final _LangState state;

  /// Platform availability (null while platform check is running).
  final _PlatformAvail? avail;

  /// True when a Vosk model URL exists for this language ('ja' returns false).
  final bool hasModel;

  /// Called when the user taps "Download".
  final VoidCallback onDownload;

  /// Called when the user taps "Cancel" during a download.
  final VoidCallback onCancel;

  /// Called when the user taps "Delete".
  final VoidCallback onDelete;

  /// Called when the user taps "Load".
  final VoidCallback onLoad;

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Language code.
              SizedBox(
                width: 32,
                child: Text(lang, style: theme.textTheme.bodyMedium),
              ),
              const SizedBox(width: 4),
              // Size cell or progress bar.
              Expanded(child: _buildSizeOrProgress()),
              // Platform availability chip.
              SizedBox(
                width: 60,
                child: _PlatformAvailChip(avail: avail, theme: theme),
              ),
              // Action button.
              SizedBox(width: 100, child: _buildAction()),
            ],
          ),
          // Error text below the row (full text, not ellipsized).
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 2, bottom: 2),
              child: Text(
                state.error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Renders the disk size, download progress, or "no model" message.
  Widget _buildSizeOrProgress() {
    if (!hasModel) {
      return Text(
        'no model available',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    switch (state.stage) {
      case _VoskStage.downloading:
        // Show a progress bar replacing the size text while downloading.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: state.downloadProgress),
            Text(
              '${(state.downloadProgress * 100).toStringAsFixed(0)} %',
              style: theme.textTheme.labelSmall,
            ),
          ],
        );
      case _VoskStage.extracting:
        return const LinearProgressIndicator();
      case _VoskStage.notDownloaded:
      case _VoskStage.downloadError:
        return Text(
          _kVoskModels[lang]?.sizeMb ?? '—',
          style: theme.textTheme.bodySmall,
        );
      case _VoskStage.downloaded:
      case _VoskStage.loading:
      case _VoskStage.loadError:
      case _VoskStage.loaded:
        final int mb = (state.diskBytes / 1024 / 1024).round();
        final String loadInfo = state.loadMs != null
            ? '  ${state.loadMs} ms'
            : '';
        return Text(
          '$mb MB$loadInfo',
          style: theme.textTheme.bodySmall?.copyWith(
            color: state.stage == _VoskStage.loaded
                ? theme.colorScheme.primary
                : null,
          ),
        );
    }
  }

  /// Renders the action button for the current stage.
  Widget _buildAction() {
    if (!hasModel) return const SizedBox.shrink();

    switch (state.stage) {
      case _VoskStage.notDownloaded:
      case _VoskStage.downloadError:
        return TextButton(onPressed: onDownload, child: const Text('Download'));
      case _VoskStage.downloading:
      case _VoskStage.extracting:
        return TextButton(
          onPressed: onCancel,
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          child: const Text('Cancel'),
        );
      case _VoskStage.downloaded:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: onLoad, child: const Text('Load')),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: 'Delete model',
              onPressed: onDelete,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        );
      case _VoskStage.loading:
        return const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case _VoskStage.loadError:
        return TextButton(onPressed: onLoad, child: const Text('Retry'));
      case _VoskStage.loaded:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              size: 16,
              color: theme.colorScheme.primary,
              semanticLabel: 'Model loaded',
            ),
            const SizedBox(width: 4),
            Text(
              'Ready',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        );
    }
  }
}

// ---------------------------------------------------------------------------
// Platform availability chip
// ---------------------------------------------------------------------------

/// Small chip showing whether the platform STT engine supports a language.
///
/// Three states, each with a distinct icon and label so they are
/// distinguishable at a glance and without color alone:
///   ✓ Supported, ○ Needs pack, ✗ Not available.
class _PlatformAvailChip extends StatelessWidget {
  /// Creates a platform availability chip.
  const _PlatformAvailChip({required this.avail, required this.theme});

  /// Availability value; null renders a "checking…" indicator.
  final _PlatformAvail? avail;

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    if (avail == null) {
      return Text(
        '…',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final (IconData icon, String label, Color color) = switch (avail!) {
      _PlatformAvail.supported => (
        Icons.check_circle,
        'Supported',
        theme.colorScheme.primary,
      ),
      _PlatformAvail.needsPack => (
        Icons.radio_button_unchecked,
        'Needs pack',
        theme.colorScheme.secondary,
      ),
      _PlatformAvail.notAvailable => (
        Icons.cancel_outlined,
        'N/A',
        theme.colorScheme.error,
      ),
    };
    return Tooltip(
      message: switch (avail!) {
        _PlatformAvail.supported => 'Platform STT supports this language',
        _PlatformAvail.needsPack =>
          'Install offline speech pack in system Settings',
        _PlatformAvail.notAvailable =>
          'Platform STT not available on this device',
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color, semanticLabel: label),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Phrase tile
// ---------------------------------------------------------------------------

/// One row in the phrase test list.
///
/// Shows the expected phrase, side-by-side platform and Vosk mic buttons,
/// recognized text (live partial while listening), and timing badges.
class _PhraseTile extends StatelessWidget {
  /// Creates a phrase tile.
  const _PhraseTile({
    required this.index,
    required this.phrase,
    required this.result,
    required this.platformEnabled,
    required this.voskEnabled,
    required this.voskUnavailable,
    required this.lang,
    required this.onPlatformMic,
    required this.onVoskMic,
    required this.theme,
    this.onPlatformStop,
    this.onVoskStop,
  });

  /// Zero-based index of this phrase.
  final int index;

  /// The expected phrase text shown above the buttons.
  final String phrase;

  /// Current recognition state for this phrase.
  final _PhraseResult result;

  /// Whether the platform mic button should be tappable.
  final bool platformEnabled;

  /// Whether the Vosk mic button should be tappable.
  final bool voskEnabled;

  /// True for 'ja' where no Vosk model exists — renders a disabled button with tooltip.
  final bool voskUnavailable;

  /// The currently selected language code, used to show romaji for Japanese.
  final String lang;

  /// Called when the platform mic button is tapped.
  final VoidCallback onPlatformMic;

  /// Called when the platform stop button is tapped, or null when not listening.
  final VoidCallback? onPlatformStop;

  /// Called when the Vosk mic button is tapped.
  final VoidCallback onVoskMic;

  /// Called when the Vosk stop button is tapped, or null when not listening.
  final VoidCallback? onVoskStop;

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Phrase heading.
          Text('${index + 1}. $phrase', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          // Platform row.
          _buildEngineRow(
            label: 'Platform',
            isListening: result.platformListening,
            text: result.platform,
            ms: result.platformMs,
            micIcon: Icons.mic,
            stopIcon: Icons.stop_circle,
            enabled: platformEnabled,
            onMic: onPlatformMic,
            onStop: onPlatformStop,
            activeColor: theme.colorScheme.primary,
            unavailable: false,
            unavailableTooltip: '',
          ),
          // Vosk row.
          _buildEngineRow(
            label: 'Vosk',
            isListening: result.voskListening,
            text: result.vosk,
            ms: result.voskMs,
            micIcon: Icons.mic_external_on,
            stopIcon: Icons.stop_circle_outlined,
            enabled: voskEnabled,
            onMic: onVoskMic,
            onStop: onVoskStop,
            activeColor: theme.colorScheme.tertiary,
            unavailable: voskUnavailable,
            unavailableTooltip: 'No Vosk model available for Japanese',
          ),
          // For Japanese results: show romaji transcription below the kana.
          if (lang == 'ja' && result.vosk.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(left: 68),
              child: containsKanji(result.vosk)
                  ? Text(
                      'romaji needs the Japanese pack',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: theme.colorScheme.outline,
                      ),
                    )
                  : Text(
                      kanaToRomaji(result.vosk),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
            ),
          ],
          const Divider(height: 8),
        ],
      ),
    );
  }

  /// Builds one engine row (platform or Vosk) with mic/stop button and result.
  Widget _buildEngineRow({
    required String label,
    required bool isListening,
    required String text,
    required int? ms,
    required IconData micIcon,
    required IconData stopIcon,
    required bool enabled,
    required VoidCallback onMic,
    required VoidCallback? onStop,
    required Color activeColor,
    required bool unavailable,
    required String unavailableTooltip,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label, style: const TextStyle(fontSize: 11)),
        ),
        // Mic or stop button.
        isListening
            ? IconButton(
                icon: Icon(stopIcon, color: activeColor),
                iconSize: 20,
                tooltip: 'Stop',
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
                onPressed: onStop,
              )
            : Tooltip(
                message: unavailable ? unavailableTooltip : '',
                child: IconButton(
                  icon: Icon(micIcon),
                  iconSize: 20,
                  tooltip: unavailable
                      ? unavailableTooltip
                      : 'Speak this phrase',
                  constraints: const BoxConstraints(),
                  padding: EdgeInsets.zero,
                  onPressed: (enabled && !unavailable) ? onMic : null,
                ),
              ),
        const SizedBox(width: 8),
        // Recognized text (shows partial live, final when done).
        Expanded(
          child: Text(
            isListening && text.isEmpty ? '…' : text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isListening
                  ? activeColor
                  : theme.colorScheme.onSurfaceVariant,
              fontFamily: text.startsWith('{') ? 'monospace' : null,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        // Timing badge.
        if (ms != null)
          Text(
            '$ms ms',
            style: theme.textTheme.labelSmall?.copyWith(color: activeColor),
          ),
      ],
    );
  }
}
