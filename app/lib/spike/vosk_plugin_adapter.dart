/// Abstract interface over VoskFlutterPlugin for testability.
///
/// Production code uses [RealVoskPluginAdapter], which delegates to the
/// [VoskFlutterPlugin] singleton. Tests inject a [FakeVoskPluginAdapter].
///
/// Architecture position: spike/ layer — not part of the production feature set.
library;

import 'package:vosk_flutter/vosk_flutter.dart';

// ---------------------------------------------------------------------------
// Service handle abstraction
// ---------------------------------------------------------------------------

/// A live Vosk recognition session owned by [VoskSpeechController].
///
/// One handle wraps exactly one Model + Recognizer + SpeechService triple.
/// The controller calls [dispose] before creating a new one so the plugin
/// singleton never sees two overlapping [SpeechService] instances.
abstract class VoskServiceHandle {
  /// Starts audio capture; must be called before reading streams.
  Future<void> start();

  /// Stops audio capture; safe to call even if [start] was not called yet.
  Future<void> stop();

  /// Releases the SpeechService, Recognizer and Model in order.
  ///
  /// Must be called exactly once, after [stop].  Calling it twice is a no-op
  /// on the fake; the real plugin may throw — callers must guard with try/catch.
  void dispose();

  /// Emits partial transcription JSON as the user speaks.
  Stream<String> onPartial();

  /// Emits the final transcription JSON when speech ends.
  Stream<String> onResult();
}

// ---------------------------------------------------------------------------
// Plugin adapter abstraction
// ---------------------------------------------------------------------------

/// Creates a [VoskServiceHandle] from a model directory path.
///
/// The heavy-weight operation (createModel → createRecognizer →
/// initSpeechService) happens inside [load].  Callers must [dispose] the
/// returned handle before calling [load] again.
abstract class VoskPluginAdapter {
  /// Loads a Vosk model from [modelPath] and initialises the speech pipeline.
  ///
  /// Throws if the model directory is invalid, the microphone permission is
  /// denied, or the native plugin reports an error.
  Future<VoskServiceHandle> load(String modelPath);
}

// ---------------------------------------------------------------------------
// Production implementation
// ---------------------------------------------------------------------------

/// Production [VoskServiceHandle] wrapping the real [SpeechService].
class _RealVoskServiceHandle implements VoskServiceHandle {
  _RealVoskServiceHandle({
    required this._service,
    required this._recognizer,
    required this._model,
  });

  final SpeechService _service;
  final Recognizer _recognizer;
  final Model _model;

  @override
  Future<void> start() => _service.start();

  @override
  Future<void> stop() => _service.stop();

  @override
  void dispose() {
    _service.dispose();
    _recognizer.dispose();
    _model.dispose();
  }

  @override
  Stream<String> onPartial() => _service.onPartial();

  @override
  Stream<String> onResult() => _service.onResult();
}

/// Production [VoskPluginAdapter] that wraps [VoskFlutterPlugin.instance()].
///
/// [VoskFlutterPlugin] is a singleton. [initSpeechService] must only be called
/// after disposing the previous [SpeechService]; [VoskSpeechController] ensures
/// this invariant by serialising all load requests through a Future queue.
class RealVoskPluginAdapter implements VoskPluginAdapter {
  /// Creates an adapter around the VoskFlutterPlugin singleton.
  RealVoskPluginAdapter() : _vosk = VoskFlutterPlugin.instance();

  final VoskFlutterPlugin _vosk;

  @override
  Future<VoskServiceHandle> load(String modelPath) async {
    final Model model = await _vosk.createModel(modelPath);
    final Recognizer recognizer = await _vosk.createRecognizer(
      model: model,
      sampleRate: 16000,
    );
    final SpeechService service = await _vosk.initSpeechService(recognizer);
    return _RealVoskServiceHandle(
      service: service,
      recognizer: recognizer,
      model: model,
    );
  }
}
