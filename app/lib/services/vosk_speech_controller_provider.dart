/// Riverpod provider that owns the application-level [VoskSpeechController].
///
/// A single controller instance is shared across all production consumers
/// (Browse mic, future Translate mic, etc.) so the native plugin singleton
/// is never accessed concurrently from multiple places.
///
/// Architecture position: services layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'vosk_plugin_adapter.dart';
import 'vosk_speech_controller.dart';

/// Global provider for the shared [VoskSpeechController].
///
/// The controller is kept alive for the lifetime of the [ProviderScope].
/// Consumers call [VoskSpeechController.loadModel] and read its handle;
/// the controller serialises concurrent requests internally.
final voskSpeechControllerProvider = Provider<VoskSpeechController>(
  (ref) => VoskSpeechController(RealVoskPluginAdapter()),
);
