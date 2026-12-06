/// Riverpod provider for the [TtsService] singleton.
///
/// Returns a [PlatformTtsService] backed by flutter_tts. Tests override this
/// provider with a fake implementation so no platform channel is invoked.
///
/// Architecture position: services layer — imported by [SpeakerButton] and
/// any widget that needs to speak or stop speech.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform_tts_service.dart';
import 'tts_service.dart';

/// Provides the [TtsService] singleton for the lifetime of the app.
///
/// [PlatformTtsService] is created once and disposed when the [ProviderScope]
/// is destroyed (i.e. when the app exits).
final ttsProvider = Provider<TtsService>((ref) {
  final TtsService svc = PlatformTtsService();
  ref.onDispose(svc.dispose);
  return svc;
});
