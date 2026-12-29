/// Translate screen for Lexi Loom (Phase 3B).
///
/// Provides on-device sentence translation powered by [TranslationService].
/// Layout:
///   - AppBar with title and "Beta" Chip.
///   - Two language pickers (source / target) with a swap button.
///   - Source text input field with mic and speaker buttons.
///   - If the service is null (non-Android): "not available on this platform".
///   - If the target-language model is not installed: a warning card with a
///     download button.
///   - Translate button that calls [TranslationService.translate].
///   - SelectableText output with copy and TTS speaker buttons.
///   - Slow-speed toggle (rate [kTranslateSlowTtsRate]) shared by both speakers.
///   - History ExpansionTile showing the last 5 entries.
///
/// Speech policy (mic): Vosk offline → platform (online opt-in) → disabled.
/// TTS policy: checks voice availability; disables button with message if absent.
///
/// Architecture position: features/translate layer — routed to by core/router.dart.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/arabic_to_latin.dart';
import '../../core/constants.dart';
import '../../core/cyrillic_to_latin.dart';
import '../../core/kana_to_romaji.dart';
import '../../core/romaji_to_kana.dart';
import '../../data/allow_cellular_model_downloads_provider.dart';
import '../../data/headword_romanization_provider.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/models/translation_entry.dart';
import '../../data/script_display_provider.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/language_identification_service_provider.dart';
import '../../services/speech_engine_selector.dart';
import '../../services/speech_model_manager_provider.dart';
import '../../services/translator_language.dart';
import '../../services/tts_provider.dart';
import '../../services/tts_service.dart';
import '../../services/translation_service_provider.dart';
import '../../services/vosk_plugin_adapter.dart';
import '../../services/vosk_speech_controller.dart';
import '../../services/vosk_speech_controller_provider.dart';
import '../word_detail/script_display.dart';
import '../word_detail/script_mode_pill.dart';
import 'language_picker_sheet.dart';
import 'translation_history_notifier.dart';
import 'translation_history_section.dart';

const String _kAutoDetectSource = 'auto';

// ── Screen widget ─────────────────────────────────────────────────────────────

/// Full-page translate screen.
///
/// Uses [ConsumerStatefulWidget] because local UI state (source text,
/// translation output, busy flag, model-install status, mic and TTS state)
/// is managed inside the [State] class while Riverpod providers are accessed
/// via [WidgetRef].
class TranslateScreen extends ConsumerStatefulWidget {
  /// Creates the translate screen.
  const TranslateScreen({super.key});

  @override
  ConsumerState<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends ConsumerState<TranslateScreen> {
  static const Duration _modelCheckTimeout = Duration(seconds: 20);
  static const Duration _modelDownloadTimeout = Duration(minutes: 2);
  static const Duration _languageDetectionDelay = Duration(milliseconds: 350);

  // ── Language state ─────────────────────────────────────────────────────────

  /// Last resolved source language, used for both manual and auto-detected input.
  String _fromLang = 'en';

  /// Whether the source picker currently delegates language choice to ML Kit.
  bool _autoDetectSource = false;

  /// Most recent successful language result, displayed as a manual-override chip.
  String? _detectedFromLang;

  /// Debounce timer and revision guard for asynchronous language requests.
  Timer? _languageDetectionTimer;
  int _languageDetectionRevision = 0;
  String _lastObservedSourceText = '';

  /// Currently selected target language BCP-47 code.
  String _toLang = 'de';

  // ── Text state ─────────────────────────────────────────────────────────────

  /// Controller for the source text field.
  final TextEditingController _textController = TextEditingController();

  /// The last translation output, or null if none yet.
  String? _output;

  /// Kana reading for an exact Japanese output lemma, when present in the pack.
  String? _outputReading;

  /// Latin reading or romanization for an exact output headword.
  String? _outputRomanization;

  /// Input text that produced [_output], preventing stale results from being
  /// saved against a subsequently edited source field.
  String? _translatedSourceText;

  /// True while a translation or model-download call is in progress.
  bool _busy = false;

  /// Languages missing an installed model for the current source/target pair.
  Set<String>? _missingModelLanguages;

  /// Whether an installed-model check failed for the current language pair.
  bool _modelCheckFailed = false;

  /// Whether the last model download failed and needs a retry.
  bool _modelDownloadFailed = false;

  /// Whether the last model download exceeded its timeout.
  bool _modelDownloadTimedOut = false;

  /// True when download finished but a follow-up check still finds a model missing.
  bool _modelDownloadUnverified = false;

  /// Languages currently being downloaded; only one pair can download at once.
  Set<String> _downloadingLanguages = {};

  // ── TTS voice availability ─────────────────────────────────────────────────

  /// Whether TTS has a voice for [_fromLang]. Null = check not yet complete.
  bool? _sourceVoiceAvailable;

  /// Whether TTS has a voice for [_toLang]. Null = check not yet complete.
  bool? _targetVoiceAvailable;

  // ── Cached service references ──────────────────────────────────────────────

  /// Saved in initState so dispose() can call stop() without using ref.
  ///
  /// Riverpod forbids ref.read() in dispose() because the element is already
  /// unmounted; storing a direct reference to the service avoids that.
  late TtsService _tts;

  // ── Mic / speech-recognition state ─────────────────────────────────────────

  /// True while any speech engine is actively listening.
  bool _micListening = false;

  /// The engine currently listening; null when not listening.
  SpeechEngine? _activeMicEngine;

  /// True when the platform STT engine is initialized.
  bool _platformSttReady = false;

  /// Set of language codes the platform engine reports as supported.
  final Set<String> _platformSttLangs = {};

  /// Lazy platform STT instance; created on first mic tap.
  SpeechToText? _platformStt;

  /// Active Vosk handle when Vosk is listening; null otherwise.
  VoskServiceHandle? _voskHandle;

  /// Subscription to Vosk partial-result stream.
  StreamSubscription<String>? _voskPartialSub;

  /// Subscription to Vosk final-result stream.
  StreamSubscription<String>? _voskResultSub;

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onSourceTextChanged);
    // Save the TTS service reference now so dispose() can call stop() safely.
    // ref.read() is valid in initState but forbidden in dispose().
    _tts = ref.read(ttsProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkModels();
      _checkVoices();
      _initPlatformStt();
    });
  }

  @override
  void dispose() {
    _languageDetectionTimer?.cancel();
    _languageDetectionRevision++;
    // Stop TTS so audio does not continue after leaving the screen.
    _tts.stop();
    _voskPartialSub?.cancel();
    _voskResultSub?.cancel();
    _platformStt?.cancel();
    _textController.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Debounces automatic source-language identification as input changes.
  void _onSourceTextChanged({bool force = false}) {
    final String text = _textController.text;
    if (!force && text == _lastObservedSourceText) return;
    _lastObservedSourceText = text;
    _languageDetectionTimer?.cancel();
    final int revision = ++_languageDetectionRevision;
    if (!_autoDetectSource) return;
    if (_detectedFromLang != null) {
      setState(() => _detectedFromLang = null);
    }
    if (text.trim().runes.length < 3) return;

    _languageDetectionTimer = Timer(_languageDetectionDelay, () {
      unawaited(_detectSourceLanguage(text, revision));
    });
  }

  /// Resolves [text] and retains the last source when the result is unusable.
  Future<void> _detectSourceLanguage(String text, int revision) async {
    final service = ref.read(languageIdentificationServiceProvider);
    if (service == null) return;

    try {
      final String? detected = await service.identifyLanguage(text);
      if (!mounted ||
          revision != _languageDetectionRevision ||
          !_autoDetectSource ||
          detected == null) {
        return;
      }

      final String previousSource = _fromLang;
      final bool sourceChanged = detected != _fromLang;
      final bool targetChanged = _toLang == detected;
      final bool pairChanged = sourceChanged || targetChanged;
      setState(() {
        _detectedFromLang = detected;
        _fromLang = detected;
        if (targetChanged) {
          _toLang = _fallbackTargetFor(detected, previousSource);
        }
        if (pairChanged) {
          _missingModelLanguages = null;
          _modelCheckFailed = false;
          _modelDownloadFailed = false;
          _modelDownloadTimedOut = false;
          _modelDownloadUnverified = false;
          _sourceVoiceAvailable = null;
          _targetVoiceAvailable = null;
          _output = null;
          _outputReading = null;
          _outputRomanization = null;
        }
      });

      if (pairChanged) {
        _checkModels();
        _checkVoices();
      }
    } catch (error) {
      // Detection is optional: keep the previous source and allow manual choice.
      debugPrint('Could not identify translation source language: $error');
    }
  }

  /// Chooses a different target when it would otherwise match the source.
  String _fallbackTargetFor(String source, String previousSource) {
    if (previousSource != source) return previousSource;
    return source == 'en' ? 'de' : 'en';
  }

  /// Locks the most recently detected source as an explicit manual selection.
  void _useDetectedSource() {
    final String? detected = _detectedFromLang;
    if (detected == null) return;

    _languageDetectionTimer?.cancel();
    _languageDetectionRevision++;
    setState(() {
      _fromLang = detected;
      _autoDetectSource = false;
      _detectedFromLang = null;
    });
  }

  /// Checks the installed-model status for both languages in the current pair.
  ///
  /// [fromLang] and [toLang] let a finishing download refresh its captured
  /// pair without overwriting status for a newer selection.
  Future<void> _checkModels({String? fromLang, String? toLang}) async {
    final svc = ref.read(translationServiceProvider);
    if (svc == null) return;
    final String source = fromLang ?? _fromLang;
    final String target = toLang ?? _toLang;
    final Set<String> languages = {source, target};
    final Set<String> missing = {};
    bool checkFailed = false;

    for (final String language in languages) {
      try {
        final bool installed = await svc
            .isModelInstalled(language)
            .timeout(_modelCheckTimeout);
        if (!installed) missing.add(language);
      } catch (error) {
        missing.add(language);
        checkFailed = true;
        debugPrint('Could not check translation model for $language: $error');
      }
    }

    if (!mounted || source != _fromLang || target != _toLang) return;
    setState(() {
      _missingModelLanguages = missing;
      _modelCheckFailed = checkFailed;
      if (missing.isEmpty) {
        _modelDownloadFailed = false;
        _modelDownloadTimedOut = false;
        _modelDownloadUnverified = false;
      }
    });
  }

  /// Checks TTS voice availability for both [_fromLang] and [_toLang].
  Future<void> _checkVoices() async {
    final String source = _fromLang;
    final String target = _toLang;
    final tts = ref.read(ttsProvider);
    final bool srcOk = await tts.isLanguageAvailable(source);
    final bool tgtOk = await tts.isLanguageAvailable(target);
    if (!mounted || source != _fromLang || target != _toLang) return;
    setState(() {
      _sourceVoiceAvailable = srcOk;
      _targetVoiceAvailable = tgtOk;
    });
  }

  /// Silently initialises [SpeechToText] once to discover which language codes
  /// the on-device engine supports.  Used only to decide mic-button state.
  Future<void> _initPlatformStt() async {
    final SpeechToText stt = SpeechToText();
    final bool ok = await stt.initialize(onError: (_) {});
    if (!mounted) return;
    if (ok) {
      final List<LocaleName> locales = await stt.locales();
      if (!mounted) return;
      setState(() {
        _platformSttReady = true;
        _platformSttLangs.addAll(
          locales.map((LocaleName l) => l.localeId.split('-').first),
        );
      });
    }
  }

  /// Swaps [_fromLang] and [_toLang] and re-checks the model and voices.
  void _swap() {
    _languageDetectionTimer?.cancel();
    _languageDetectionRevision++;
    setState(() {
      final String tmp = _fromLang;
      _fromLang = _toLang;
      _toLang = tmp;
      _autoDetectSource = false;
      _detectedFromLang = null;
      _missingModelLanguages = null;
      _modelCheckFailed = false;
      _modelDownloadFailed = false;
      _modelDownloadTimedOut = false;
      _modelDownloadUnverified = false;
      _sourceVoiceAvailable = null;
      _targetVoiceAvailable = null;
      _output = null;
      _outputReading = null;
      _outputRomanization = null;
    });
    _checkModels();
    _checkVoices();
  }

  /// Runs the translation and stores the result.
  Future<void> _translate() async {
    final svc = ref.read(translationServiceProvider);
    if (svc == null) return;
    final String text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _busy = true;
      _output = null;
      _outputReading = null;
      _outputRomanization = null;
      _translatedSourceText = null;
    });
    try {
      // ML Kit accepts Japanese kana and kanji, but not reliably romanized
      // Japanese, so convert ASCII input before sending it to the engine.
      final String translatedInput = _fromLang == 'ja'
          ? romajiToKana(text)
          : text;
      final String result = await svc.translate(
        translatedInput,
        _fromLang,
        _toLang,
      );
      String? reading;
      String? romanization;
      if (_toLang == 'ja') {
        reading = await ref.read(
          headwordReadingProvider((text: result, langCode: 'ja')).future,
        );
        // Kana-only results already contain their own reading; do not infer a
        // reading for kanji unless the Japanese pack provides one.
        if (reading == null && !containsKanji(result)) reading = result;
        romanization = await ref.read(
          headwordRomanizationProvider((text: result, langCode: _toLang))
              .future,
        );
        romanization ??= reading == null ? null : kanaToRomaji(reading);
      } else {
        romanization = await ref.read(
          headwordRomanizationProvider((text: result, langCode: _toLang))
              .future,
        );
        // Free-form output has no pack row, so romanize it at runtime.
        romanization ??= fallbackLatinReading(result, _toLang);
        romanization ??= arabicFallbackLatin(result, _toLang);
      }
      if (!mounted) return;
      setState(() {
        _output = result;
        _outputReading = reading;
        _outputRomanization = romanization;
        _translatedSourceText = text;
      });
      ref
          .read(translationHistoryProvider.notifier)
          .add(
            TranslationEntry(
              sourceText: text,
              translatedText: result,
              fromLang: _fromLang,
              toLang: _toLang,
              timestamp: DateTime.now(),
            ),
          );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Translation failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Downloads missing models for the selected pair and refreshes their state.
  Future<void> _downloadModel() async {
    final svc = ref.read(translationServiceProvider);
    if (svc == null || _downloadingLanguages.isNotEmpty) return;
    final String source = _fromLang;
    final String target = _toLang;
    final Set<String> missing =
        _missingModelLanguages ?? <String>{source, target};
    if (missing.isEmpty) return;

    setState(() {
      _downloadingLanguages = Set<String>.of(missing);
      _modelDownloadFailed = false;
      _modelDownloadTimedOut = false;
      _modelDownloadUnverified = false;
    });
    try {
      final bool allowCellularDownload = await ref.read(
        allowCellularModelDownloadsProvider.future,
      );
      for (final String language in missing) {
        await svc
            .ensureModel(language, allowCellularDownload: allowCellularDownload)
            .timeout(_modelDownloadTimeout);
      }
    } catch (error) {
      debugPrint('Translation model download failed: $error');
      if (mounted && source == _fromLang && target == _toLang) {
        setState(() {
          _modelDownloadFailed = true;
          _modelDownloadTimedOut = error is TimeoutException;
        });
      }
    } finally {
      if (mounted) setState(() => _downloadingLanguages = {});
    }

    await _checkModels(fromLang: source, toLang: target);
    if (!mounted ||
        source != _fromLang ||
        target != _toLang ||
        _modelCheckFailed ||
        _missingModelLanguages?.isEmpty != false ||
        _modelDownloadFailed) {
      return;
    }
    setState(() => _modelDownloadUnverified = true);
  }

  // ── TTS helpers ────────────────────────────────────────────────────────────

  /// Stops any current TTS then speaks [text] in [lang].
  ///
  /// Uses [kTranslateSlowTtsRate] when the slow-speed toggle is active.
  Future<void> _speak(String text, String lang) async {
    final bool slow = ref.read(translateSlowTtsProvider).asData?.value ?? false;
    await _tts.stop();
    await _tts.speak(text, lang, rate: slow ? kTranslateSlowTtsRate : null);
  }

  // ── Mic helpers ────────────────────────────────────────────────────────────

  /// True when the Vosk model for [lang] is downloaded and ready.
  bool _voskReady(String lang) =>
      ref.read(speechModelManagerProvider.notifier).isReady(lang);

  /// Starts speech recognition using the [SpeechEngineSelector] policy.
  Future<void> _startListening() async {
    final bool allowOnline =
        ref.read(allowOnlineSpeechProvider).asData?.value ?? false;
    final SpeechEngine engine = const SpeechEngineSelector().select(
      voskReady: _voskReady(_fromLang),
      allowOnline: allowOnline,
      platformSupportsLang:
          _platformSttReady && _platformSttLangs.contains(_fromLang),
    );
    if (engine == SpeechEngine.vosk) {
      await _startVoskListening(_fromLang);
    } else if (engine == SpeechEngine.platform) {
      await _startPlatformListening(_fromLang);
    }
  }

  Future<void> _startVoskListening(String lang) async {
    final String? path = await ref
        .read(speechModelManagerProvider.notifier)
        .modelPath(lang);
    if (path == null || !mounted) return;

    setState(() {
      _micListening = true;
      _activeMicEngine = SpeechEngine.vosk;
    });

    try {
      final VoskSpeechController ctrl = ref.read(voskSpeechControllerProvider);
      final VoskServiceHandle handle = await ctrl.loadModel(path, lang);
      _voskHandle = handle;

      _voskPartialSub = handle.onPartial().listen((String json) {
        final String partial = _extractVoskText(json, 'partial');
        if (mounted && partial.isNotEmpty) {
          _textController.text = partial;
        }
      });

      _voskResultSub = handle.onResult().listen((String json) {
        final String text = _extractVoskText(json, 'text');
        if (mounted) {
          _textController.text = text;
          setState(() {
            _micListening = false;
            _activeMicEngine = null;
          });
          _voskHandle = null;
        }
      });

      await handle.start();
    } catch (_) {
      if (mounted) {
        setState(() {
          _micListening = false;
          _activeMicEngine = null;
        });
      }
    }
  }

  Future<void> _startPlatformListening(String lang) async {
    _platformStt ??= SpeechToText();
    final bool ok = await _platformStt!.initialize(onError: (_) {});
    if (!ok || !mounted) return;

    setState(() {
      _micListening = true;
      _activeMicEngine = SpeechEngine.platform;
    });

    await _platformStt!.listen(
      onResult: (result) {
        if (!mounted) return;
        _textController.text = result.recognizedWords;
        if (result.finalResult) {
          setState(() {
            _micListening = false;
            _activeMicEngine = null;
          });
        }
      },
      listenOptions: SpeechListenOptions(
        localeId: lang,
        listenFor: const Duration(seconds: 10),
      ),
    );
  }

  Future<void> _stopListening() async {
    final VoskServiceHandle? h = _voskHandle;
    if (h != null) {
      await _voskPartialSub?.cancel();
      await _voskResultSub?.cancel();
      _voskPartialSub = null;
      _voskResultSub = null;
      await h.stop();
      _voskHandle = null;
    } else {
      await _platformStt?.stop();
    }
    if (mounted) {
      setState(() {
        _micListening = false;
        _activeMicEngine = null;
      });
    }
  }

  String _extractVoskText(String json, String key) {
    try {
      final dynamic decoded = jsonDecode(json);
      if (decoded is Map) return (decoded[key] as String?) ?? '';
    } catch (_) {}
    return '';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final svc = ref.watch(translationServiceProvider);

    // Watch model manager so the mic button updates when a Vosk model finishes.
    ref.watch(speechModelManagerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.translateTitle),
            const SizedBox(width: 8),
            Chip(
              label: Text(
                l10n.translateBeta,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        actions: [
          if (const {'ja', 'zh', 'ko', 'vi', 'ru', 'ar'}.contains(_fromLang) ||
              const {'ja', 'zh', 'ko', 'vi', 'ru', 'ar'}.contains(_toLang))
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: ScriptModePill(),
            ),
        ],
      ),
      body: svc == null ? _buildNotAvailable(l10n) : _buildContent(l10n),
    );
  }

  /// Shown when no [TranslationService] is available on this platform.
  Widget _buildNotAvailable(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          l10n.translateNotAvailablePlatform,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  /// Main scrollable content when a service is available.
  Widget _buildContent(AppLocalizations l10n) {
    final bool slowTts =
        ref.watch(translateSlowTtsProvider).asData?.value ?? false;
    final bool allowCellularDownloads =
        ref.watch(allowCellularModelDownloadsProvider).asData?.value ?? false;
    final bool voskReadyForFrom =
        ref.watch(speechModelManagerProvider)[_fromLang]?.isReady ?? false;
    final bool allowOnline =
        ref.watch(allowOnlineSpeechProvider).asData?.value ?? false;
    final SpeechEngine micEngine = const SpeechEngineSelector().select(
      voskReady: voskReadyForFrom,
      allowOnline: allowOnline,
      platformSupportsLang:
          _platformSttReady && _platformSttLangs.contains(_fromLang),
    );
    final bool micEnabled = micEngine != SpeechEngine.none;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildLanguagePickers(l10n),
        const SizedBox(height: 16),
        _buildSourceInput(l10n, micEnabled),
        _buildSourceTtsRow(l10n, slowTts),
        const SizedBox(height: 8),
        if (_missingModelLanguages?.isNotEmpty ?? false)
          _buildModelBanner(l10n),
        if (_missingModelLanguages?.isNotEmpty ?? false)
          _buildCellularDownloadsTile(l10n, allowCellularDownloads),
        const SizedBox(height: 8),
        _buildTranslateButton(l10n),
        if (_output != null) ...[
          const SizedBox(height: 16),
          _buildOutput(l10n, slowTts),
        ],
        const SizedBox(height: 16),
        _buildHistory(l10n),
      ],
    );
  }

  /// Row with source picker, swap button, and target picker.
  Widget _buildLanguagePickers(AppLocalizations l10n) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _buildLangDropdown(
            _autoDetectSource ? _kAutoDetectSource : _fromLang,
            l10n.translateSourceLang,
            (String? code) {
              if (code == null) return;
              _languageDetectionTimer?.cancel();
              _languageDetectionRevision++;
              if (code == _kAutoDetectSource) {
                setState(() {
                  _autoDetectSource = true;
                  _detectedFromLang = null;
                  _output = null;
                  _outputReading = null;
                  _outputRomanization = null;
                });
                _onSourceTextChanged(force: true);
                return;
              }

              final String newTarget = _toLang == code
                  ? _fallbackTargetFor(code, _fromLang)
                  : _toLang;
              setState(() {
                _autoDetectSource = false;
                _detectedFromLang = null;
                _fromLang = code;
                _toLang = newTarget;
                _missingModelLanguages = null;
                _modelCheckFailed = false;
                _modelDownloadFailed = false;
                _modelDownloadTimedOut = false;
                _modelDownloadUnverified = false;
                _sourceVoiceAvailable = null;
                _output = null;
                _outputReading = null;
                _outputRomanization = null;
              });
              _checkModels();
              _checkVoices();
            },
            pickerKey: 'source',
            autoDetectLabel: l10n.translateAutoDetect,
            detectedLanguageLabel:
                _autoDetectSource && _detectedFromLang != null
                ? l10n.translateDetectedLanguage(
                    _languageName(_detectedFromLang!),
                  )
                : null,
            onDetectedLanguageTap: _useDetectedSource,
          ),
        ),
        Semantics(
          label: 'Swap languages',
          child: IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Swap languages',
            onPressed: _swap,
          ),
        ),
        Expanded(
          child: _buildLangDropdown(_toLang, l10n.translateTargetLang, (
            String? code,
          ) {
            if (code != null) {
              final String previousSource = _fromLang;
              final String previousTarget = _toLang;
              String newSource = previousSource;
              String newTarget = code;
              if (code == previousSource) {
                if (_autoDetectSource) {
                  newTarget = _fallbackTargetFor(
                    previousSource,
                    previousTarget,
                  );
                } else {
                  newSource = previousTarget == code
                      ? _fallbackTargetFor(previousSource, previousTarget)
                      : previousTarget;
                }
              }
              setState(() {
                _fromLang = newSource;
                _toLang = newTarget;
                _missingModelLanguages = null;
                _modelCheckFailed = false;
                _modelDownloadFailed = false;
                _modelDownloadTimedOut = false;
                _modelDownloadUnverified = false;
                _sourceVoiceAvailable = null;
                _targetVoiceAvailable = null;
                _output = null;
                _outputReading = null;
                _outputRomanization = null;
              });
              _checkModels();
              _checkVoices();
            }
          }, pickerKey: 'target'),
        ),
      ],
    );
  }

  /// A labeled, searchable picker for choosing one of the translator languages.
  Widget _buildLangDropdown(
    String selected,
    String label,
    ValueChanged<String?> onChanged, {
    required String pickerKey,
    String? autoDetectLabel,
    String? detectedLanguageLabel,
    VoidCallback? onDetectedLanguageTap,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final String selectedName = selected == _kAutoDetectSource
        ? autoDetectLabel!
        : _languageName(selected);
    return Card(
      color: colors.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        key: ValueKey<String>('language-picker-$pickerKey'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _openLanguagePicker(
          selected: selected,
          title: label,
          autoDetectLabel: autoDetectLabel,
          onChanged: onChanged,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selectedName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
              if (detectedLanguageLabel != null)
                ActionChip(
                  label: Text(
                    detectedLanguageLabel,
                    style: theme.textTheme.labelSmall,
                  ),
                  onPressed: onDetectedLanguageTap,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openLanguagePicker({
    required String selected,
    required String title,
    required ValueChanged<String?> onChanged,
    String? autoDetectLabel,
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String? languageCode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext context) => LanguagePickerSheet(
        title: title,
        searchHint: l10n.translateSearchLanguages,
        selectedCode: selected,
        languages: TranslatorLanguage.catalog,
        installedLabel: l10n.translatePickerModelInstalled,
        needsDownloadLabel: l10n.translatePickerModelNeedsDownload,
        statusUnavailableLabel: l10n.translatePickerModelStatusUnavailable,
        autoDetectLabel: autoDetectLabel,
        isModelInstalled: _isModelInstalled,
      ),
    );
    if (languageCode != null) onChanged(languageCode);
  }

  Future<bool> _isModelInstalled(String languageCode) {
    final service = ref.read(translationServiceProvider);
    if (service == null) {
      return Future<bool>.error(
        StateError('Translation service is unavailable on this platform.'),
      );
    }
    return service.isModelInstalled(languageCode);
  }

  /// Returns the display name for a supported language code.
  String _languageName(String code) => TranslatorLanguage.catalog
      .firstWhere((language) => language.code == code)
      .name;

  /// Text field for the source text, with a mic button in the trailing slot.
  ///
  /// Wrapped in a [Card] with [surfaceContainerHighest] background so the input
  /// area reads as the same surface family as the language-picker and output cards.
  Widget _buildSourceInput(AppLocalizations l10n, bool micEnabled) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: TextField(
          controller: _textController,
          maxLines: 4,
          minLines: 2,
          decoration: InputDecoration(
            hintText: l10n.translateInputHint,
            // Remove the default border — the Card provides the visual boundary.
            border: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            // Mic button — shows OFFLINE/ONLINE badge while listening.
            suffixIcon: _micListening
                ? Badge(
                    label: Text(
                      _activeMicEngine == SpeechEngine.vosk
                          ? l10n.micListeningOffline
                          : l10n.micListeningOnline,
                      style: const TextStyle(fontSize: 9),
                    ),
                    child: IconButton(
                      icon: Icon(Icons.mic_none, color: colors.primary),
                      tooltip: 'Stop listening',
                      onPressed: _stopListening,
                    ),
                  )
                : Tooltip(
                    message: micEnabled
                        ? l10n.translateMicInput
                        : l10n.micUnavailableHint,
                    child: IconButton(
                      icon: Icon(micEnabled ? Icons.mic : Icons.mic_off),
                      onPressed: micEnabled ? _startListening : null,
                    ),
                  ),
          ),
          textInputAction: TextInputAction.newline,
        ),
      ),
    );
  }

  /// Row of action buttons below the source input (speaker + slow toggle).
  Widget _buildSourceTtsRow(AppLocalizations l10n, bool slowTts) {
    final bool voiceOk = _sourceVoiceAvailable ?? false;
    final String noVoiceMsg = l10n.translateNoVoice(_fromLang.toUpperCase());

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Slow-speed toggle — shared by both source and target speakers.
        _SlowToggle(value: slowTts, placement: 'source'),
        Tooltip(
          message: voiceOk ? l10n.translateSpeakSource : noVoiceMsg,
          child: IconButton(
            icon: const Icon(Icons.volume_up_outlined),
            onPressed: voiceOk
                ? () {
                    final String text = _textController.text.trim();
                    if (text.isNotEmpty) _speak(text, _fromLang);
                  }
                : null,
          ),
        ),
      ],
    );
  }

  /// Warning card shown when a source or target language model is missing.
  Widget _buildModelBanner(AppLocalizations l10n) {
    final String missingLanguages = (_missingModelLanguages ?? const <String>{})
        .join(', ');
    final bool downloadingCurrentPair = _downloadingLanguages.any(
      (String language) => _missingModelLanguages?.contains(language) ?? false,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.translateModelNotInstalled(missingLanguages)),
                  if (_modelCheckFailed)
                    Text(
                      l10n.translateModelCheckFailed,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (_modelDownloadFailed || _modelDownloadUnverified)
                    Text(
                      _modelDownloadUnverified
                          ? l10n.translateModelDownloadUnverified
                          : _modelDownloadTimedOut
                          ? l10n.translateModelDownloadTimedOut
                          : l10n.translateModelDownloadFailed,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            downloadingCurrentPair
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : FilledButton.tonal(
                    onPressed: _downloadingLanguages.isEmpty
                        ? _downloadModel
                        : null,
                    child: Text(
                      !_modelDownloadFailed && !_modelDownloadUnverified
                          ? l10n.translateDownload
                          : l10n.translateRetryDownload,
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  /// Shows the persisted opt-in for downloads over mobile data.
  Widget _buildCellularDownloadsTile(
    AppLocalizations l10n,
    bool allowCellularDownloads,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: const Icon(Icons.data_usage_outlined),
      title: Text(l10n.translateCellularDownloadTitle),
      subtitle: Text(l10n.translateCellularDownloadHint),
      value: allowCellularDownloads,
      onChanged: _downloadingLanguages.isNotEmpty
          ? null
          : (bool allow) => ref
                .read(allowCellularModelDownloadsProvider.notifier)
                .set(allow),
    );
  }

  /// Translate button (or progress indicator while busy).
  Widget _buildTranslateButton(AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: _busy ? null : _translate,
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(l10n.translateButton),
      ),
    );
  }

  /// SelectableText output with copy, TTS, and optional add-to-vocabulary buttons.
  Widget _buildOutput(AppLocalizations l10n, bool slowTts) {
    final String output = _output!;
    final bool voiceOk = _targetVoiceAvailable ?? false;
    final String noVoiceMsg = l10n.translateNoVoice(_toLang.toUpperCase());
    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final String? romanization =
        _outputRomanization ??
        (_outputReading == null ? null : kanaToRomaji(_outputReading!));
    final String displayedOutput = scriptDisplayText(
      nativeText: output,
      latinText: romanization,
      displayMode: displayMode,
    );
    final String? readingSubtitle = scriptDisplaySubtitle(
      nativeText: output,
      latinText: romanization,
      displayMode: displayMode,
    );

    final String sourceText = _textController.text.trim();
    final bool showAddVocab =
        sourceText.isNotEmpty && sourceText == _translatedSourceText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(displayedOutput),
                if (readingSubtitle != null && readingSubtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    readingSubtitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Tooltip(
              message: voiceOk ? l10n.translateSpeakTarget : noVoiceMsg,
              child: IconButton(
                icon: const Icon(Icons.volume_up_outlined),
                onPressed: voiceOk
                    ? () => _speak(_outputReading ?? output, _toLang)
                    : null,
              ),
            ),
            // Slow toggle also shown here so it is reachable near the output.
            _SlowToggle(value: slowTts, placement: 'output'),
            const Spacer(),
            PopupMenuButton<String>(
              key: const ValueKey<String>('translation-result-actions'),
              tooltip: l10n.translateResultActions,
              icon: const Icon(Icons.more_vert),
              onSelected: (String action) => switch (action) {
                'copy' => _copyOutput(output),
                'reverse' => _reverseTranslation(output),
                'clear' => _clearOutput(),
                _ => null,
              },
              itemBuilder: (BuildContext context) => [
                PopupMenuItem<String>(
                  value: 'copy',
                  child: _menuItem(
                    context,
                    Icons.copy_outlined,
                    l10n.translateCopy,
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'reverse',
                  child: _menuItem(
                    context,
                    Icons.swap_horiz,
                    l10n.translateReverse,
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'clear',
                  child: _menuItem(
                    context,
                    Icons.clear,
                    l10n.translateClearResult,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (showAddVocab) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const ValueKey<String>('translate-add-to-vocabulary'),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(l10n.vocabAddButton),
                  onPressed: () => _addTranslationToVocab(
                    sourceText: sourceText,
                    translatedText: output,
                    destination: 'target',
                  ),
                ),
              ),
              PopupMenuButton<String>(
                key: const ValueKey<String>('translate-vocab-options'),
                tooltip: l10n.vocabAddButton,
                onSelected: (String destination) {
                  _addTranslationToVocab(
                    sourceText: sourceText,
                    translatedText: output,
                    destination: destination,
                  );
                },
                itemBuilder: (BuildContext context) => [
                  PopupMenuItem<String>(
                    value: 'source',
                    child: Text(
                      '${l10n.translateSourceLang}: '
                      '${_languageName(_fromLang)}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Builds a consistent icon-and-label entry for the result overflow menu.
  Widget _menuItem(BuildContext context, IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20),
      const SizedBox(width: 12),
      Flexible(child: Text(label)),
    ],
  );

  /// Copies [output] and confirms the action.
  Future<void> _copyOutput(String output) async {
    await Clipboard.setData(ClipboardData(text: output));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.translateCopied),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Reuses the current output as new source text in the reverse direction.
  void _reverseTranslation(String output) {
    _textController.text = output;
    _swap();
  }

  /// Removes the current result while leaving the source text intact.
  void _clearOutput() {
    setState(() {
      _output = null;
      _outputReading = null;
      _outputRomanization = null;
      _translatedSourceText = null;
    });
  }

  /// Saves a translation in the list for its resolved source/target pair.
  ///
  /// The main action targets the selected target language. The overflow menu
  /// can instead save the source-side word, which is useful when translating
  /// into a language that is not the learner's current vocabulary language.
  Future<void> _addTranslationToVocab({
    required String sourceText,
    required String translatedText,
    required String destination,
  }) async {
    final bool saveToTarget = destination == 'target';
    final String entryLanguage = saveToTarget ? _toLang : _fromLang;
    final String headword = saveToTarget
        ? translatedText
        : (_fromLang == 'ja' ? romajiToKana(sourceText) : sourceText);
    final String gloss = saveToTarget ? sourceText : translatedText;
    late final ({
      int listId,
      int entryId,
      bool entryCreated,
      bool membershipCreated,
    })
    saved;
    try {
      saved = await ref
          .read(vocabListRepositoryProvider)
          .saveTranslation(
            listName: '→ ${_languageName(_toLang)}',
            sourceLanguage: _fromLang,
            targetLanguage: _toLang,
            entryLanguage: entryLanguage,
            headwordText: headword,
            englishGloss: gloss,
          );
    } catch (error, stackTrace) {
      debugPrint('Could not save translation to vocabulary: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.errorGeneric),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.vocabAdded),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: saved.membershipCreated
            ? SnackBarAction(
                label: l10n.vocabUndo,
                onPressed: () => unawaited(_undoTranslationSave(saved)),
              )
            : null,
      ),
    );
  }

  /// Reverses only the membership created by a Translator save.
  Future<void> _undoTranslationSave(
    ({int listId, int entryId, bool entryCreated, bool membershipCreated})
    saved,
  ) async {
    try {
      if (saved.entryCreated) {
        await ref.read(vocabRepositoryProvider).removeById(saved.entryId);
      } else {
        await ref
            .read(vocabListRepositoryProvider)
            .removeEntryFromList(saved.listId, saved.entryId);
      }
    } catch (error, stackTrace) {
      debugPrint('Could not undo translation vocabulary save: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.errorGeneric),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// History expansion tile with search, sort and day grouping.
  Widget _buildHistory(AppLocalizations l10n) =>
      const TranslationHistorySection();
}

// ── Slow-speed toggle widget ──────────────────────────────────────────────────

/// Icon button that toggles the translate-screen slow-TTS setting.
///
/// Reads and writes [translateSlowTtsProvider]. Placed next to both the source
/// and target speaker buttons so either can be slowed down with one tap.
class _SlowToggle extends ConsumerWidget {
  const _SlowToggle({required this.value, required this.placement});

  /// Current slow-mode state passed from the parent build (avoids a second
  /// provider watch; the parent already watches [translateSlowTtsProvider]).
  final bool value;

  /// Stable location name for a unique widget key.
  final String placement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final IconData icon = value ? Icons.slow_motion_video : Icons.speed;
    return Tooltip(
      message: value ? l10n.translateSlowSpeedOn : l10n.translateSlowSpeedOff,
      child: Semantics(
        selected: value,
        label: value ? l10n.translateSlowSpeedOn : l10n.translateSlowSpeedOff,
        button: true,
        child: IconButton.filledTonal(
          key: ValueKey<String>('translate-slow-speed-$placement'),
          isSelected: value,
          icon: Icon(icon),
          selectedIcon: const Icon(Icons.slow_motion_video),
          onPressed: () =>
              ref.read(translateSlowTtsProvider.notifier).set(!value),
        ),
      ),
    );
  }
}

// ── Internal helper ───────────────────────────────────────────────────────────
