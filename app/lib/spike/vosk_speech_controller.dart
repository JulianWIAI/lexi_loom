/// Serialised Vosk model switching to avoid "SpeechService instance already
/// exists" PlatformExceptions.
///
/// [VoskFlutterPlugin.initSpeechService] can only be called once per plugin
/// singleton without a prior dispose.  Rapid taps (e.g. switching language
/// while loading is still in-flight) would otherwise leave stale instances
/// behind and cause the next call to throw.
///
/// This controller owns exactly one Model + Recognizer + SpeechService triple
/// at any time and serialises every load / dispose operation through a Future
/// chain so concurrent requests are automatically queued.
///
/// Architecture position: spike/ layer — not part of the production feature set.
library;

import 'dart:async';

import 'vosk_plugin_adapter.dart';

/// Manages the lifecycle of a single Vosk recognition pipeline.
///
/// Usage:
/// ```dart
/// final controller = VoskSpeechController(adapter);
/// final handle = await controller.loadModel('/path/to/model', 'de');
/// await handle.start();
/// // … listen to handle.onPartial() / handle.onResult() …
/// await handle.stop();
/// await controller.dispose();
/// ```
///
/// Calling [loadModel] while a previous load is still in-flight is safe: the
/// new request is enqueued and will execute only after the in-flight one (and
/// its implicit dispose) completes.
class VoskSpeechController {
  /// Creates a controller backed by [adapter].
  VoskSpeechController(this._adapter);

  final VoskPluginAdapter _adapter;

  /// Currently active handle, or null when no model is loaded.
  VoskServiceHandle? _handle;

  /// Language code of the currently loaded model, or null.
  String? _activeLang;

  /// Serialises all operations so concurrent calls never overlap.
  ///
  /// Each public method appends to this chain via `.then`; the chain is a
  /// simple mutex — operations execute one at a time regardless of when they
  /// are requested.
  Future<void> _queue = Future<void>.value();

  // ── Public API ─────────────────────────────────────────────────────────────

  /// The language code of the currently loaded model, or null.
  String? get activeLang => _activeLang;

  /// Loads the model at [modelPath] for [lang], replacing any existing model.
  ///
  /// Returns the new [VoskServiceHandle] on success.  On failure the previous
  /// model is disposed first so no stale instance is ever left behind, and the
  /// exception is re-thrown to the caller.
  ///
  /// If [lang] is already loaded this is a no-op and the current handle is
  /// returned immediately (after the queue drains to avoid races).
  Future<VoskServiceHandle> loadModel(String modelPath, String lang) =>
      _enqueue(() => _doLoad(modelPath, lang));

  /// Disposes the current model/service and clears the active handle.
  ///
  /// Safe to call when no model is loaded.  Enqueued so it runs after any
  /// in-flight [loadModel].
  Future<void> dispose() => _enqueue(_doDispose);

  // ── Queue helpers ──────────────────────────────────────────────────────────

  /// Appends [op] to [_queue] and returns a future that resolves when [op]
  /// resolves (or errors).
  ///
  /// Uses a [Completer] to decouple the caller's future from [_queue]: errors
  /// thrown by [op] never propagate into the chain itself, which would break
  /// all subsequent enqueued operations.
  Future<T> _enqueue<T>(Future<T> Function() op) {
    final Completer<T> completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await op());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  // ── Internal operations (always called from within the queue) ─────────────

  Future<VoskServiceHandle> _doLoad(String modelPath, String lang) async {
    // No-op when the requested model is already active.
    if (_activeLang == lang && _handle != null) return _handle!;

    // Always dispose the previous model before initialising a new one so that
    // VoskFlutterPlugin.initSpeechService never sees two concurrent instances.
    await _doDispose();

    try {
      final VoskServiceHandle handle = await _adapter.load(modelPath);
      _handle = handle;
      _activeLang = lang;
      return handle;
    } catch (e) {
      // Ensure no stale state is left even when load throws.
      await _doDispose();
      rethrow;
    }
  }

  Future<void> _doDispose() async {
    final VoskServiceHandle? h = _handle;
    _handle = null;
    _activeLang = null;
    if (h != null) {
      // stop() may throw if audio was never started — ignore.
      try {
        await h.stop();
      } catch (_) {}
      // dispose() releases native resources.
      try {
        h.dispose();
      } catch (_) {}
    }
  }
}
