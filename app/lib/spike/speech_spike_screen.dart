// SPIKE: throwaway development screen — delete after Phase 4A decision
//
// Enhanced speech spike screen. Shows:
//   1. Platform STT diagnostics (initialize result, available locales, offline)
//   2. Vosk STT section with adb sideload commands and model discovery
//   3. Per-phrase test with platform recognizer AND Vosk (10 phrases × 7 languages)
//
// Architecture position: spike/ layer — not part of the production feature set.
library;

import 'dart:io';
import 'dart:typed_data' show Uint8List;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:vosk_flutter/vosk_flutter.dart';

import '../services/platform_speech_recognition_service.dart';
import '../services/speech_recognition_service.dart';

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

/// Expected subdirectory (inside app external files dir) where Vosk models live.
///
/// Models are sideloaded via adb — see [_kAdbCommands].
const String _kVoskModelSubdir = 'vosk_models';

/// Vosk small-model details per language code.
///
/// Models are downloaded from alphacephei.com, extracted on the PC, and pushed
/// to the device with adb. The spike reads them from [_kVoskModelSubdir].
const Map<String, _VoskModelInfo> _kVoskModels = {
  'en': _VoskModelInfo(
    modelName: 'vosk-model-small-en-us-0.15',
    sizeBytes: 40 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip',
  ),
  'de': _VoskModelInfo(
    modelName: 'vosk-model-small-de-0.15',
    sizeBytes: 45 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-de-0.15.zip',
  ),
  'fr': _VoskModelInfo(
    modelName: 'vosk-model-small-fr-0.22',
    sizeBytes: 41 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-fr-0.22.zip',
  ),
  'es': _VoskModelInfo(
    modelName: 'vosk-model-small-es-0.42',
    sizeBytes: 39 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-es-0.42.zip',
  ),
  'nl': _VoskModelInfo(
    modelName: 'vosk-model-small-nl-0.22',
    sizeBytes: 38 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-nl-0.22.zip',
  ),
  'it': _VoskModelInfo(
    modelName: 'vosk-model-small-it-0.22',
    sizeBytes: 48 * 1024 * 1024,
    url: 'https://alphacephei.com/vosk/models/vosk-model-small-it-0.22.zip',
  ),
};

/// Exact adb commands to sideload Vosk models onto the test device.
///
/// Run these on a PC with adb in PATH and the device connected via USB.
/// Models are placed in app external storage where the spike can read them.
const String _kAdbCommands = '''
# 1. Download model zip on PC (PowerShell example):
Invoke-WebRequest -Uri "https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip" -OutFile vosk-en.zip
Expand-Archive vosk-en.zip -DestinationPath .

# 2. Create app external storage directory on device:
adb shell mkdir -p "/sdcard/Android/data/com.julianwiai.lexiloom/files/vosk_models/en"

# 3. Push extracted model directory:
adb push vosk-model-small-en-us-0.15 "/sdcard/Android/data/com.julianwiai.lexiloom/files/vosk_models/en/"

# Repeat for other languages:
adb shell mkdir -p "/sdcard/Android/data/com.julianwiai.lexiloom/files/vosk_models/de"
adb push vosk-model-small-de-0.15 "/sdcard/Android/data/com.julianwiai.lexiloom/files/vosk_models/de/"

# After pushing, tap "Scan models" in the spike to detect them.
# Expected path: <externalFilesDir>/vosk_models/<lang>/<modelName>/
''';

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

/// Metadata for a Vosk small model (name, download URL, approximate size).
class _VoskModelInfo {
  const _VoskModelInfo({
    required this.modelName,
    required this.sizeBytes,
    required this.url,
  });

  /// Directory name of the extracted model (matches the zip base name).
  final String modelName;

  /// Approximate download size in bytes.
  final int sizeBytes;

  /// Download URL for the zip archive.
  final String url;

  /// Human-readable size string (e.g. "40 MB").
  String get sizeMb => '${(sizeBytes / 1024 / 1024).round()} MB';
}

/// Runtime state of one Vosk model (found on disk, loaded into memory, etc.).
class _VoskModelState {
  /// True when the model directory was found in [_kVoskModelSubdir].
  bool found = false;

  /// Full path to the model directory when [found] is true.
  String? modelPath;

  /// Load time in milliseconds after [VoskFlutterPlugin.createModel] completes.
  int? loadMs;

  /// True when the model has been loaded into the Vosk engine.
  bool loaded = false;

  /// Error message if loading failed, otherwise null.
  String? loadError;
}

/// Holds results for one test phrase (platform STT and Vosk STT side by side).
class _PhraseResult {
  /// Text returned by the platform recognizer.
  String platform = '';

  /// Raw JSON string returned by [Recognizer.getFinalResult].
  String vosk = '';

  /// Wall-clock ms for the platform recognition (from start to final result).
  int? platformMs;

  /// Wall-clock ms for the Vosk recognition (from waveform feed to result).
  int? voskMs;

  /// True while the platform engine is listening for this phrase.
  bool platformListening = false;

  /// True while audio is being recorded for Vosk for this phrase.
  bool voskRecording = false;
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

/// Spike screen for the Phase 4A speech engine evaluation.
///
/// Shows platform STT diagnostics, Vosk model discovery and loading, and a
/// per-phrase table where both engines can be tested side by side.
class SpeechSpikeScreen extends StatefulWidget {
  /// Creates the speech spike screen.
  const SpeechSpikeScreen({super.key});

  @override
  State<SpeechSpikeScreen> createState() => _SpeechSpikeScreenState();
}

class _SpeechSpikeScreenState extends State<SpeechSpikeScreen> {
  // ── Platform STT diagnostics ──────────────────────────────────────────────

  /// null = still checking; true/false = result of initialize().
  bool? _platformAvailable;

  /// Total number of locales returned by speech_to_text.locales().
  int _platformLocaleCount = 0;

  /// Which of our 7 app language codes were matched in the platform locale list.
  List<String> _matchedLocales = [];

  // ── Vosk model discovery and loading ─────────────────────────────────────

  /// Base directory path for Vosk models (from getExternalStorageDirectory).
  String? _voskBasePath;

  /// Runtime state per language code.
  final Map<String, _VoskModelState> _voskModelStates = {
    for (final String k in _kVoskModels.keys) k: _VoskModelState(),
  };

  /// Vosk plugin singleton, created lazily when the first model is loaded.
  VoskFlutterPlugin? _vosk;

  /// The currently loaded Vosk model, or null.
  Model? _loadedVoskModel;

  /// Language code of [_loadedVoskModel], or null.
  String? _loadedVoskLang;

  // ── Platform phrase testing ───────────────────────────────────────────────

  /// Currently selected language code.
  String _selectedLang = 'en';

  /// Whether the platform recognizer supports [_selectedLang].
  bool _langAvailable = false;

  /// Results indexed by phrase position (0–9).
  final List<_PhraseResult> _results = List.generate(
    10,
    (_) => _PhraseResult(),
  );

  /// Index of the phrase currently listened to by the platform engine, or null.
  int? _listeningIndex;

  /// Stopwatch shared by both platform and Vosk timing.
  final Stopwatch _sw = Stopwatch();

  // The platform service wraps speech_to_text. This is a spike — direct
  // instantiation (not a provider) is intentional.
  final SpeechRecognitionService _service = PlatformSpeechRecognitionService();

  // ── Vosk recording ────────────────────────────────────────────────────────

  /// Audio recorder for Vosk 5-second captures.
  final AudioRecorder _recorder = AudioRecorder();

  /// Index of the phrase currently being recorded for Vosk, or null.
  int? _voskRecordingPhraseIndex;

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    // Kick off diagnostics after the first frame so the UI renders immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initPlatform();
      _scanVoskModels();
    });
  }

  @override
  void dispose() {
    _service.cancel();
    _recorder.dispose();
    // Vosk Model has no dispose(); the Vosk plugin manages native lifetime.
    super.dispose();
  }

  // ── Platform diagnostics ─────────────────────────────────────────────────

  /// Initializes speech_to_text and counts matching locales.
  ///
  /// Updates [_platformAvailable], [_platformLocaleCount] and [_matchedLocales].
  Future<void> _initPlatform() async {
    final SpeechToText speech = SpeechToText();
    // onError suppresses uncaught error logs; we capture the bool return value.
    final bool ok = await speech.initialize(onError: (_) {});
    if (!mounted) return;
    if (ok) {
      final List<LocaleName> locales = await speech.locales();
      // Match each of our 7 language short codes against the locale list.
      final List<String> matched = [];
      for (final String code in ['en', 'de', 'fr', 'es', 'nl', 'it', 'ja']) {
        if (locales.any((LocaleName l) => l.localeId.startsWith(code))) {
          matched.add(code);
        }
      }
      if (mounted) {
        setState(() {
          _platformAvailable = true;
          _platformLocaleCount = locales.length;
          _matchedLocales = matched;
        });
      }
    } else {
      if (mounted) {
        setState(() {
          _platformAvailable = false;
          _platformLocaleCount = 0;
        });
      }
    }
    // Also check if the initially selected language is available.
    _checkLanguage();
  }

  /// Checks whether [_selectedLang] is available on the platform recognizer.
  Future<void> _checkLanguage() async {
    final bool available = await _service.isLanguageAvailable(_selectedLang);
    if (mounted) setState(() => _langAvailable = available);
  }

  // ── Vosk model discovery ─────────────────────────────────────────────────

  /// Scans [_kVoskModelSubdir] in external storage for installed models.
  ///
  /// Updates [_voskBasePath] and each entry in [_voskModelStates].
  Future<void> _scanVoskModels() async {
    try {
      final Directory? extDir = await getExternalStorageDirectory();
      if (extDir == null) return;
      final String base = '${extDir.path}/$_kVoskModelSubdir';
      if (!mounted) return;
      setState(() => _voskBasePath = base);
      for (final String lang in _kVoskModels.keys) {
        final _VoskModelInfo info = _kVoskModels[lang]!;
        // Expected directory: <base>/<lang>/<modelName>/
        final String modelDir = '$base/$lang/${info.modelName}';
        final bool exists = Directory(modelDir).existsSync();
        if (mounted) {
          setState(() {
            _voskModelStates[lang]!.found = exists;
            if (exists) {
              _voskModelStates[lang]!.modelPath = modelDir;
            }
          });
        }
      }
    } catch (_) {
      // External storage is not available on this platform (e.g. desktop).
    }
  }

  /// Loads the Vosk model for [lang] using [VoskFlutterPlugin.createModel].
  ///
  /// Updates [_loadedVoskModel], [_loadedVoskLang] and the model's load timing.
  Future<void> _loadVoskModel(String lang) async {
    final _VoskModelState state = _voskModelStates[lang]!;
    if (!state.found || state.modelPath == null) return;
    setState(() => state.loadError = null);
    final Stopwatch sw = Stopwatch()..start();
    try {
      // Lazily create the Vosk plugin singleton on first use.
      _vosk ??= VoskFlutterPlugin.instance();
      // createModel returns a future that completes via a native callback.
      final Model model = await _vosk!.createModel(state.modelPath!);
      sw.stop();
      if (mounted) {
        setState(() {
          _loadedVoskModel = model;
          _loadedVoskLang = lang;
          state.loadMs = sw.elapsedMilliseconds;
          state.loaded = true;
        });
      }
    } catch (e) {
      sw.stop();
      if (mounted) {
        setState(() {
          state.loadError = e.toString();
          state.loadMs = sw.elapsedMilliseconds;
        });
      }
    }
  }

  // ── Vosk recognition ─────────────────────────────────────────────────────

  /// Records 5 seconds of audio and feeds it to the loaded Vosk model.
  ///
  /// Results are stored in [_results[phraseIndex].vosk] as the raw JSON string
  /// from [Recognizer.getFinalResult]. Requires [_loadedVoskModel] to be loaded
  /// for [_selectedLang].
  Future<void> _voskRecognize(int phraseIndex) async {
    if (_loadedVoskModel == null || _loadedVoskLang != _selectedLang) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Load the Vosk model for this language first'),
          ),
        );
      }
      return;
    }

    // Check microphone permission via the record package.
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('RECORD_AUDIO permission not granted')),
        );
      }
      return;
    }

    setState(() {
      _voskRecordingPhraseIndex = phraseIndex;
      _results[phraseIndex].voskRecording = true;
      _results[phraseIndex].vosk = '';
      _results[phraseIndex].voskMs = null;
    });

    // Record PCM 16-bit mono at 16 kHz — required by Vosk.
    final Directory tmp = await getTemporaryDirectory();
    final String path = '${tmp.path}/spike_vosk_$phraseIndex.wav';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: path,
    );

    // Record for 5 seconds then stop automatically.
    await Future<void>.delayed(const Duration(seconds: 5));
    final String? resultPath = await _recorder.stop();

    if (!mounted || resultPath == null) {
      setState(() {
        _results[phraseIndex].voskRecording = false;
        _voskRecordingPhraseIndex = null;
      });
      return;
    }

    final Stopwatch sw = Stopwatch()..start();
    try {
      final Recognizer recognizer = await _vosk!.createRecognizer(
        model: _loadedVoskModel!,
        sampleRate: 16000,
      );

      // WAV files have a 44-byte header containing format metadata; skip it to
      // reach the raw PCM samples. Vosk expects raw PCM 16-bit mono.
      const int wavHeaderBytes = 44;
      final List<int> bytes = await File(resultPath).readAsBytes();
      if (bytes.length > wavHeaderBytes) {
        final List<int> pcm = bytes.sublist(wavHeaderBytes);
        // Feed audio in 4096-byte chunks to match the Vosk streaming API.
        const int chunkSize = 4096;
        for (int i = 0; i < pcm.length; i += chunkSize) {
          final int end = (i + chunkSize < pcm.length)
              ? i + chunkSize
              : pcm.length;
          await recognizer.acceptWaveformBytes(
            Uint8List.fromList(pcm.sublist(i, end)),
          );
        }
      }

      // getFinalResult flushes remaining audio and returns a JSON string like
      // {"text": "hello world"} — displayed raw in the spike for inspection.
      final String result = await recognizer.getFinalResult();
      // Release the native recognizer object — Vosk allocates one per session.
      await recognizer.dispose();
      sw.stop();

      if (mounted) {
        setState(() {
          _results[phraseIndex].vosk = result;
          _results[phraseIndex].voskMs = sw.elapsedMilliseconds;
          _results[phraseIndex].voskRecording = false;
          _voskRecordingPhraseIndex = null;
        });
      }
    } catch (e) {
      sw.stop();
      if (mounted) {
        setState(() {
          _results[phraseIndex].vosk = 'Error: $e';
          _results[phraseIndex].voskMs = sw.elapsedMilliseconds;
          _results[phraseIndex].voskRecording = false;
          _voskRecordingPhraseIndex = null;
        });
      }
    }
  }

  // ── Platform phrase listening ─────────────────────────────────────────────

  /// Starts platform STT listening for the phrase at [index].
  Future<void> _listenPlatform(int index) async {
    if (_listeningIndex != null) {
      await _service.cancel();
      if (mounted) {
        setState(() {
          _results[_listeningIndex!].platformListening = false;
          _listeningIndex = null;
        });
      }
    }

    setState(() {
      _results[index].platform = '';
      _results[index].platformMs = null;
      _results[index].platformListening = true;
      _listeningIndex = index;
    });

    _sw
      ..reset()
      ..start();

    await _service.startListening(
      _selectedLang,
      onPartial: (SpeechResult r) {
        if (mounted && _listeningIndex == index) {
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
            _listeningIndex = null;
          });
        }
      },
    );
  }

  /// Stops any in-progress platform recognition.
  Future<void> _stopPlatform() async {
    if (_listeningIndex == null) return;
    await _service.stopListening();
    if (mounted) {
      setState(() {
        _results[_listeningIndex!].platformListening = false;
        _listeningIndex = null;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> phrases = _kTestPhrases[_selectedLang] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Speech Spike (4A)'),
        actions: [
          if (_listeningIndex != null)
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: 'Stop platform listening',
              onPressed: _stopPlatform,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // ── 1. Platform STT diagnostics ──────────────────────────────────
          _buildPlatformDiagnosticsCard(theme),

          // ── 2. Vosk STT section ──────────────────────────────────────────
          _buildVoskCard(theme),

          const Divider(height: 32),

          // ── 3. Language picker ───────────────────────────────────────────
          _buildLanguagePicker(theme),

          const Divider(),

          // ── 4. Phrase list (platform + Vosk columns) ─────────────────────
          for (int i = 0; i < phrases.length; i++)
            _PhraseTile(
              index: i,
              phrase: phrases[i],
              result: _results[i],
              platformEnabled: _langAvailable && _listeningIndex == null,
              voskEnabled:
                  _loadedVoskLang == _selectedLang &&
                  _voskRecordingPhraseIndex == null,
              onPlatformMic: () => _listenPlatform(i),
              onPlatformStop: _results[i].platformListening
                  ? _stopPlatform
                  : null,
              onVoskMic: () => _voskRecognize(i),
              theme: theme,
            ),
        ],
      ),
    );
  }

  /// Builds the platform STT diagnostics card.
  Widget _buildPlatformDiagnosticsCard(ThemeData theme) {
    final String initText = _platformAvailable == null
        ? 'checking…'
        : _platformAvailable!
        ? '✓ yes'
        : '✗ no';

    final String localesText = _matchedLocales.isEmpty
        ? 'none — offline packs may not be installed'
        : _matchedLocales.join(', ');

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Platform STT Diagnostics',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('Initialized: $initText'),
            Text('Total locales available: $_platformLocaleCount'),
            Text('Matched app languages: $localesText'),
            if (_platformAvailable == false)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No platform recognizer — install Google app or offline voice packs.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Builds the Vosk model discovery and loading card.
  Widget _buildVoskCard(ThemeData theme) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Vosk STT', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Model directory: ${_voskBasePath ?? "scanning…"}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Scan models'),
              onPressed: _scanVoskModels,
            ),
            const SizedBox(height: 8),
            // Model table (one row per language).
            for (final String lang in _kVoskModels.keys)
              _buildVoskModelRow(lang, theme),
            const SizedBox(height: 8),
            // ADB setup commands in a collapsible tile.
            ExpansionTile(
              title: const Text('ADB setup commands'),
              tilePadding: EdgeInsets.zero,
              children: [
                SelectableText(
                  _kAdbCommands,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy adb commands'),
                  onPressed: () async {
                    await Clipboard.setData(
                      const ClipboardData(text: _kAdbCommands),
                    );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard')),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Builds one row in the Vosk model table for [lang].
  Widget _buildVoskModelRow(String lang, ThemeData theme) {
    final _VoskModelInfo info = _kVoskModels[lang]!;
    final _VoskModelState state = _voskModelStates[lang]!;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          // Language code.
          SizedBox(
            width: 32,
            child: Text(lang, style: theme.textTheme.bodyMedium),
          ),
          // Approximate size.
          SizedBox(
            width: 50,
            child: Text(info.sizeMb, style: theme.textTheme.bodySmall),
          ),
          // Found on disk indicator.
          Icon(
            state.found ? Icons.check_circle : Icons.cancel_outlined,
            size: 16,
            color: state.found
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
            semanticLabel: state.found ? 'Model found' : 'Model not found',
          ),
          const SizedBox(width: 8),
          // Load button or loaded status.
          if (state.found && !state.loaded)
            TextButton(
              onPressed: () => _loadVoskModel(lang),
              child: const Text('Load'),
            )
          else if (state.loaded)
            Text(
              'Loaded ${state.loadMs} ms',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            )
          else
            const SizedBox.shrink(),
          // Error message if loading failed.
          if (state.loadError != null)
            Flexible(
              child: Text(
                state.loadError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  /// Builds the language picker row with platform availability indicator.
  Widget _buildLanguagePicker(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Language',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedLang,
                      isDense: true,
                      items: [
                        for (final String lang in _kTestPhrases.keys)
                          DropdownMenuItem<String>(
                            value: lang,
                            child: Text(lang),
                          ),
                      ],
                      onChanged: (String? v) {
                        if (v != null) {
                          setState(() {
                            _selectedLang = v;
                            _langAvailable = false;
                            for (final _PhraseResult r in _results) {
                              r.platform = '';
                              r.vosk = '';
                              r.platformMs = null;
                              r.voskMs = null;
                              r.platformListening = false;
                              r.voskRecording = false;
                            }
                            _listeningIndex = null;
                          });
                          _checkLanguage();
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                _langAvailable ? Icons.check_circle : Icons.cancel_outlined,
                color: _langAvailable
                    ? theme.colorScheme.primary
                    : theme.colorScheme.error,
                semanticLabel: _langAvailable
                    ? 'Platform: language available'
                    : 'Platform: language unavailable',
              ),
              const SizedBox(width: 4),
              Text(
                _langAvailable ? 'Platform OK' : 'Platform N/A',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          if (!_langAvailable)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Install the "$_selectedLang" offline pack in system Settings → '
                'Language & Input → Offline speech recognition.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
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

/// A single row showing one test phrase with side-by-side platform and Vosk
/// mic buttons, recognized text, and timing badges.
class _PhraseTile extends StatelessWidget {
  const _PhraseTile({
    required this.index,
    required this.phrase,
    required this.result,
    required this.platformEnabled,
    required this.voskEnabled,
    required this.onPlatformMic,
    required this.onVoskMic,
    required this.theme,
    this.onPlatformStop,
  });

  /// Zero-based index of this phrase in the list.
  final int index;

  /// The expected phrase text.
  final String phrase;

  /// Current recognition state for this phrase.
  final _PhraseResult result;

  /// Whether the platform mic button should be enabled.
  final bool platformEnabled;

  /// Whether the Vosk mic button should be enabled.
  final bool voskEnabled;

  /// Called when the platform mic button is tapped.
  final VoidCallback onPlatformMic;

  /// Called when the platform stop button is tapped, or null if not listening.
  final VoidCallback? onPlatformStop;

  /// Called when the Vosk mic button is tapped (records 5 seconds).
  final VoidCallback onVoskMic;

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Phrase text ──────────────────────────────────────────────────
          Text('${index + 1}. $phrase', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          // ── Platform column ──────────────────────────────────────────────
          Row(
            children: [
              const SizedBox(
                width: 60,
                child: Text('Platform', style: TextStyle(fontSize: 11)),
              ),
              result.platformListening
                  ? IconButton(
                      icon: const Icon(Icons.stop_circle),
                      color: Colors.red,
                      iconSize: 20,
                      tooltip: 'Stop',
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                      onPressed: onPlatformStop,
                    )
                  : IconButton(
                      icon: const Icon(Icons.mic),
                      iconSize: 20,
                      tooltip: 'Speak this phrase (platform)',
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                      onPressed: platformEnabled ? onPlatformMic : null,
                    ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.platformListening && result.platform.isEmpty
                      ? '…'
                      : result.platform,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: result.platformListening
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (result.platformMs != null)
                Text(
                  '${result.platformMs} ms',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
          // ── Vosk column ──────────────────────────────────────────────────
          Row(
            children: [
              const SizedBox(
                width: 60,
                child: Text('Vosk (5 s)', style: TextStyle(fontSize: 11)),
              ),
              result.voskRecording
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      icon: const Icon(Icons.mic_external_on),
                      iconSize: 20,
                      tooltip: 'Record 5 s for Vosk',
                      constraints: const BoxConstraints(),
                      padding: EdgeInsets.zero,
                      onPressed: voskEnabled ? onVoskMic : null,
                    ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.voskRecording ? 'recording…' : result.vosk,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: result.voskRecording
                        ? theme.colorScheme.tertiary
                        : theme.colorScheme.onSurfaceVariant,
                    fontFamily: result.vosk.startsWith('{')
                        ? 'monospace'
                        : null,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (result.voskMs != null)
                Text(
                  '${result.voskMs} ms',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
            ],
          ),
          const Divider(height: 8),
        ],
      ),
    );
  }
}
