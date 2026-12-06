/// Riverpod provider for [SpeechModelManagerNotifier].
///
/// Architecture position: services layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'speech_model_manager.dart';
import 'speech_model_status.dart';

/// Global provider for the Vosk model download manager.
///
/// Consumers watch this to react to download progress and availability changes.
final speechModelManagerProvider =
    NotifierProvider<
      SpeechModelManagerNotifier,
      Map<String, SpeechModelStatus>
    >(SpeechModelManagerNotifier.new);
