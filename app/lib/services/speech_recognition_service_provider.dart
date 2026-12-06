/// Riverpod provider for the [SpeechRecognitionService] instance.
///
/// Returns a [PlatformSpeechRecognitionService] singleton. The speech spike
/// (Phase 4A) and future production microphone features consume this provider.
/// A second concrete implementation (bundled/sherpa_onnx, Phase 4B) will be
/// selectable via settings when it ships; until then the platform engine is
/// the only option.
///
/// Architecture position: services layer — imported by [SpeechSpikeScreen] and
/// any widget that needs speech recognition.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform_speech_recognition_service.dart';
import 'speech_recognition_service.dart';

/// Provides the [SpeechRecognitionService] for the current session.
///
/// A [Provider] is used (not FutureProvider) because service construction is
/// synchronous — async work happens per-call, not at construction time.
final speechRecognitionServiceProvider = Provider<SpeechRecognitionService>(
  (Ref ref) => PlatformSpeechRecognitionService(),
);
