// SPIKE: throwaway development screen — delete after Phase 3A decision.
//
// Measures ML Kit on-device translation latency and diagnoses why model
// downloads fail silently on some devices (e.g. Honor TFY-LX1, Android 13
// international). Added in Session 2 Round 5b.
//
// Diagnostics provided:
//   • Google Play Services availability (via google_api_availability)
//   • Network connectivity type (via connectivity_plus)
//   • Per-model download with 60 s timeout and explicit error/phase display
//   • Timestamped log panel showing all events newest-first
//
// Architecture position: spike/ (dev-only screens, never referenced from
// production routes).

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_api_availability/google_api_availability.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import '../services/translation_service.dart';
import '../services/translation_service_provider.dart';

// ---------------------------------------------------------------------------
// Internal model-state types
// ---------------------------------------------------------------------------

/// Phases of a single-language model download lifecycle.
enum _DownloadPhase {
  /// No download attempted yet.
  idle,

  /// Download is in progress (or waiting for Play Services).
  downloading,

  /// Model is confirmed installed.
  done,

  /// Download call returned no result within [_kDownloadTimeoutSeconds].
  timeout,

  /// Download call threw an exception.
  error,
}

/// Mutable state for one language's model download.
///
/// Held in a [Map] keyed by BCP-47 code inside the screen's [State].
class _ModelDownloadState {
  /// Current phase of this language's download.
  _DownloadPhase phase = _DownloadPhase.idle;

  /// Human-readable error or timeout explanation, shown below the row.
  ///
  /// Null when [phase] is [_DownloadPhase.idle], [_DownloadPhase.downloading],
  /// or [_DownloadPhase.done].
  String? errorText;
}

// ---------------------------------------------------------------------------
// Constants
// ---------------------------------------------------------------------------

/// Maximum seconds to wait for a single model download before giving up.
const int _kDownloadTimeoutSeconds = 60;

/// BCP-47 codes of the languages whose models this spike screen manages.
const List<String> _kSpikeLanguages = [
  'en',
  'de',
  'fr',
  'es',
  'nl',
  'it',
  'ja',
];

/// Maps BCP-47 code → [TranslateLanguage] enum value for ML Kit calls.
///
/// Used directly when the [TranslationService] is unavailable (non-Android)
/// so the spike can still check model manager state.
const Map<String, TranslateLanguage> _kLangMap = {
  'en': TranslateLanguage.english,
  'de': TranslateLanguage.german,
  'fr': TranslateLanguage.french,
  'es': TranslateLanguage.spanish,
  'nl': TranslateLanguage.dutch,
  'it': TranslateLanguage.italian,
  'ja': TranslateLanguage.japanese,
};

// ---------------------------------------------------------------------------
// Main screen widget
// ---------------------------------------------------------------------------

/// Development screen for the Phase 3A ML Kit translation spike.
///
/// Shows Play Services status, network type, per-language model download
/// controls with timeout/error display, a translate input/output pair, and a
/// scrollable timestamped log panel.
///
/// Extends [ConsumerStatefulWidget] to access [translationServiceProvider]
/// via Riverpod [ref].
class TranslationSpikeScreen extends ConsumerStatefulWidget {
  /// Creates the translation spike screen.
  const TranslationSpikeScreen({super.key});

  @override
  ConsumerState<TranslationSpikeScreen> createState() =>
      _TranslationSpikeScreenState();
}

class _TranslationSpikeScreenState
    extends ConsumerState<TranslationSpikeScreen> {
  // ---- diagnostics state ----

  /// Play Services availability reported by [GoogleApiAvailability].
  GooglePlayServicesAvailability? _playServicesStatus;

  /// Most recent connectivity results from [Connectivity.checkConnectivity].
  ///
  /// connectivity_plus v6+ returns a [List] (never empty; contains
  /// [ConnectivityResult.none] when offline).
  List<ConnectivityResult>? _connectivityResults;

  /// When true, download buttons are blocked unless the device is on Wi-Fi.
  bool _requireWifi = true;

  // ---- language picker state ----

  /// BCP-47 code of the currently selected source language.
  String _sourceLang = 'en';

  /// BCP-47 code of the currently selected target language.
  String _targetLang = 'de';

  // ---- translate state ----

  /// Controller for the source text input.
  final TextEditingController _sourceController = TextEditingController();

  /// Translation result text, or error message.
  String _output = '';

  /// Human-readable timing display (e.g. '123 ms').
  String _translateMs = '';

  /// Whether a translate operation is in progress.
  bool _busy = false;

  // ---- model download state ----

  /// Per-language download state, keyed by BCP-47 code.
  final Map<String, _ModelDownloadState> _modelStates = {};

  // ---- log ----

  /// Timestamped log lines (newest appended last; reversed in the panel).
  final List<String> _logLines = [];

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    for (final String lang in _kSpikeLanguages) {
      _modelStates[lang] = _ModelDownloadState();
    }
    // Run diagnostics and initial model checks after the first frame so the
    // widget tree is mounted and ref is safe to use.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _checkDiagnostics();
      await _refreshAllModelStates();
    });
  }

  @override
  void dispose() {
    _sourceController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Diagnostics
  // ---------------------------------------------------------------------------

  /// Checks Play Services availability and current network type, then logs both.
  Future<void> _checkDiagnostics() async {
    _log('Checking Google Play Services…');
    try {
      final GooglePlayServicesAvailability status = await GoogleApiAvailability
          .instance
          .checkGooglePlayServicesAvailability();
      setState(() => _playServicesStatus = status);
      // toString() gives e.g. "GooglePlayServicesAvailability.success".
      // Strip the class prefix for a compact label.
      _log('Play Services: ${status.toString().split('.').last}');
    } catch (e) {
      _log('Play Services check failed: $e');
      // On non-Android platforms the plugin throws UnsupportedError.
      setState(
        () => _playServicesStatus = GooglePlayServicesAvailability.unknown,
      );
    }

    // connectivity_plus v6+ returns List<ConnectivityResult>.
    final List<ConnectivityResult> results = await Connectivity()
        .checkConnectivity();
    setState(() => _connectivityResults = results);
    _log('Network: ${results.map((r) => r.name).join(', ')}');
  }

  /// Checks all language models and updates their state to done/idle.
  Future<void> _refreshAllModelStates() async {
    for (final String lang in _kSpikeLanguages) {
      await _checkModel(lang);
    }
  }

  // ---------------------------------------------------------------------------
  // Logging helper
  // ---------------------------------------------------------------------------

  /// Appends a timestamped entry to [_logLines] and triggers a rebuild.
  void _log(String msg) {
    final DateTime now = DateTime.now();
    final String ts =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    setState(() => _logLines.add('[$ts] $msg'));
  }

  // ---------------------------------------------------------------------------
  // Model management
  // ---------------------------------------------------------------------------

  /// Returns true if the current connectivity list includes Wi-Fi.
  bool get _isOnWifi =>
      _connectivityResults?.contains(ConnectivityResult.wifi) ?? false;

  /// Downloads the ML Kit translation model for [lang].
  ///
  /// Blocked when [_requireWifi] is true and the device is not on Wi-Fi.
  /// Times out after [_kDownloadTimeoutSeconds] seconds and records the
  /// error so the user can see why the download failed rather than hanging.
  Future<void> _downloadModel(String lang) async {
    if (_requireWifi && !_isOnWifi) {
      _log(
        'Download blocked: not on Wi-Fi '
        '(toggle off "Require Wi-Fi" to override)',
      );
      return;
    }

    setState(() {
      _modelStates[lang]!.phase = _DownloadPhase.downloading;
      _modelStates[lang]!.errorText = null;
    });
    _log('Downloading model for $lang…');

    final String bcpCode = _kLangMap[lang]!.bcpCode;

    // Track whether the onTimeout callback fired so we avoid double-setting
    // state in the success branch.
    bool timedOut = false;

    try {
      // downloadModel() returns Future<bool> (true = success / already present).
      // Forward the same Wi-Fi preference to ML Kit so it enforces the gate too.
      final bool success = await OnDeviceTranslatorModelManager()
          .downloadModel(bcpCode, isWifiRequired: _requireWifi)
          .timeout(
            Duration(seconds: _kDownloadTimeoutSeconds),
            onTimeout: () {
              // onTimeout must return bool to satisfy Future<bool>.
              timedOut = true;
              _log(
                'Model download timed out after $_kDownloadTimeoutSeconds s — '
                'Play Services may be missing, restricted, or no network',
              );
              if (mounted) {
                setState(() {
                  _modelStates[lang]!.phase = _DownloadPhase.timeout;
                  _modelStates[lang]!.errorText =
                      'No progress after $_kDownloadTimeoutSeconds s. '
                      'Possible causes:\n'
                      '• Google Play Services missing or restricted on this device\n'
                      '• No network connection\n'
                      '• ML Kit blocked by device policy';
                });
              }
              return false;
            },
          );

      if (timedOut) return;

      if (success) {
        // Double-check that the model is actually on disk — ML Kit can return
        // "success" while the model is still absent on restricted devices.
        final bool installed = await OnDeviceTranslatorModelManager()
            .isModelDownloaded(bcpCode);
        if (installed) {
          if (mounted) {
            setState(() => _modelStates[lang]!.phase = _DownloadPhase.done);
          }
          _log('Model $lang installed ✓');
        } else {
          // Known silent-failure mode on Play-Services-restricted devices.
          if (mounted) {
            setState(() {
              _modelStates[lang]!.phase = _DownloadPhase.error;
              _modelStates[lang]!.errorText =
                  'downloadModel() returned success but model is not installed '
                  '— Play Services may have silently failed';
            });
          }
          _log(
            'Model $lang: download returned success but model not installed',
          );
        }
      } else {
        if (mounted) {
          setState(() {
            _modelStates[lang]!.phase = _DownloadPhase.error;
            _modelStates[lang]!.errorText =
                'Platform reported download failure (returned false)';
          });
        }
        _log('Model $lang: platform reported download failure');
      }
    } on TimeoutException catch (e) {
      // Safety-net catch: onTimeout callback already set the state above.
      _log('TimeoutException (safety-net): $e');
    } catch (e) {
      if (mounted) {
        setState(() {
          _modelStates[lang]!.phase = _DownloadPhase.error;
          _modelStates[lang]!.errorText = e.toString();
        });
      }
      _log('Download error for $lang: $e');
    }
  }

  /// Checks whether the model for [lang] is installed and updates its state.
  Future<void> _checkModel(String lang) async {
    _log('Checking model for $lang…');
    try {
      final bool installed = await OnDeviceTranslatorModelManager()
          .isModelDownloaded(_kLangMap[lang]!.bcpCode);
      if (mounted) {
        setState(() {
          _modelStates[lang]!.phase = installed
              ? _DownloadPhase.done
              : _DownloadPhase.idle;
          _modelStates[lang]!.errorText = null;
        });
      }
      _log('Model $lang: ${installed ? 'installed' : 'not installed'}');
    } catch (e) {
      _log('Check error for $lang: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Translation
  // ---------------------------------------------------------------------------

  /// Translates [_sourceController.text] via [TranslationService] and records
  /// elapsed time.
  ///
  /// Falls back to a direct [OnDeviceTranslator] call when the service is null
  /// (non-Android). This keeps the spike usable for desktop manual testing.
  Future<void> _translate() async {
    final String text = _sourceController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _busy = true;
      _output = '';
      _translateMs = '';
    });

    _log('Translating "$text" ($_sourceLang → $_targetLang)…');
    final Stopwatch sw = Stopwatch()..start();

    try {
      final TranslationService? svc = ref.read(translationServiceProvider);
      final String result;
      if (svc != null) {
        result = await svc.translate(text, _sourceLang, _targetLang);
      } else {
        // Non-Android fallback: call ML Kit directly (throws on desktop).
        final OnDeviceTranslator translator = OnDeviceTranslator(
          sourceLanguage: _kLangMap[_sourceLang]!,
          targetLanguage: _kLangMap[_targetLang]!,
        );
        try {
          result = await translator.translateText(text);
        } finally {
          translator.close();
        }
      }

      sw.stop();
      if (mounted) {
        setState(() {
          _output = result;
          _translateMs = '${sw.elapsedMilliseconds} ms';
          _busy = false;
        });
      }
      _log('Translation done in ${sw.elapsedMilliseconds} ms: "$result"');
    } catch (e) {
      sw.stop();
      if (mounted) {
        setState(() {
          _output = 'Error: $e';
          _translateMs = '${sw.elapsedMilliseconds} ms (error)';
          _busy = false;
        });
      }
      _log('Translation error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Translation Spike (3A)')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _DiagnosticsCard(
            playServicesStatus: _playServicesStatus,
            connectivityResults: _connectivityResults,
            requireWifi: _requireWifi,
            onRequireWifiChanged: (bool v) => setState(() => _requireWifi = v),
          ),
          const SizedBox(height: 8),
          const Divider(),
          _buildLangPickers(),
          const Divider(),
          _buildModelsSection(),
          const Divider(),
          _buildTranslateSection(),
          const Divider(),
          _buildLogPanel(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build helpers — language pickers
  // ---------------------------------------------------------------------------

  /// Builds source/target language dropdowns with a swap button between them.
  Widget _buildLangPickers() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _langDropdown(_sourceLang, 'Source', (String? v) {
              if (v != null) setState(() => _sourceLang = v);
            }),
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Swap source and target',
            onPressed: () => setState(() {
              final String tmp = _sourceLang;
              _sourceLang = _targetLang;
              _targetLang = tmp;
            }),
          ),
          Expanded(
            child: _langDropdown(_targetLang, 'Target', (String? v) {
              if (v != null) setState(() => _targetLang = v);
            }),
          ),
        ],
      ),
    );
  }

  /// Returns a [DropdownButton] for picking a BCP-47 code from [_kSpikeLanguages].
  Widget _langDropdown(
    String value,
    String label,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: _kSpikeLanguages
              .map(
                (String l) =>
                    DropdownMenuItem<String>(value: l, child: Text(l)),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Build helpers — models section
  // ---------------------------------------------------------------------------

  /// Builds the per-language model download/check rows.
  Widget _buildModelsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Models', style: Theme.of(context).textTheme.titleMedium),
        ),
        ..._kSpikeLanguages.map(
          (String lang) => _ModelRow(
            lang: lang,
            state: _modelStates[lang]!,
            onDownload: () => _downloadModel(lang),
            onCheck: () => _checkModel(lang),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Build helpers — translate section
  // ---------------------------------------------------------------------------

  /// Builds the source text field, translate button, and output area.
  Widget _buildTranslateSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _sourceController,
            decoration: const InputDecoration(
              labelText: 'Source text',
              border: OutlineInputBorder(),
              hintText: 'Enter text to translate…',
            ),
            minLines: 1,
            maxLines: 4,
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _busy ? null : _translate,
            child: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Translate'),
          ),
          if (_output.isNotEmpty) ...[
            const SizedBox(height: 8),
            // ValueKey forces a rebuild when _output changes (initialValue is
            // only applied once per widget lifetime without it).
            TextFormField(
              key: ValueKey(_output),
              initialValue: _output,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: 'Translation output',
                border: OutlineInputBorder(),
              ),
              minLines: 1,
              maxLines: 4,
            ),
            if (_translateMs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Time: $_translateMs',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build helpers — log panel
  // ---------------------------------------------------------------------------

  /// Builds a fixed-height scrollable log panel showing lines newest-first.
  Widget _buildLogPanel() {
    final List<String> reversed = _logLines.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Log', style: Theme.of(context).textTheme.titleMedium),
        ),
        Container(
          height: 200,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: ListView.builder(
            itemCount: reversed.length,
            itemBuilder: (_, int i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              child: Text(
                reversed[i],
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Helper widget: diagnostics card
// ---------------------------------------------------------------------------

/// Card showing Play Services status, network connectivity, and the Wi-Fi
/// download gate toggle.
///
/// Extracted as a stateless widget to keep [_TranslationSpikeScreenState]
/// focused on logic. All state flows in through constructor parameters.
class _DiagnosticsCard extends StatelessWidget {
  const _DiagnosticsCard({
    required this.playServicesStatus,
    required this.connectivityResults,
    required this.requireWifi,
    required this.onRequireWifiChanged,
  });

  /// Current Play Services availability, or null while checking.
  final GooglePlayServicesAvailability? playServicesStatus;

  /// Current connectivity result list, or null while checking.
  final List<ConnectivityResult>? connectivityResults;

  /// Whether downloads are blocked when not on Wi-Fi.
  final bool requireWifi;

  /// Callback when the user toggles the Wi-Fi requirement switch.
  final ValueChanged<bool> onRequireWifiChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Diagnostics', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _playServicesRow(),
            const SizedBox(height: 4),
            _networkRow(),
            SwitchListTile(
              title: const Text('Require Wi-Fi for downloads'),
              contentPadding: EdgeInsets.zero,
              value: requireWifi,
              onChanged: onRequireWifiChanged,
            ),
          ],
        ),
      ),
    );
  }

  /// Row showing Play Services availability with a colour-coded icon.
  Widget _playServicesRow() {
    // success is the only "green" state; notAvailableOnPlatform is expected on
    // non-Android (desktop) and shown in amber; all other states are red.
    final bool isSuccess =
        playServicesStatus == GooglePlayServicesAvailability.success;
    final bool isNotAvailable =
        playServicesStatus ==
        GooglePlayServicesAvailability.notAvailableOnPlatform;
    final Color color = isSuccess
        ? Colors.green
        : (playServicesStatus == null || isNotAvailable)
        ? Colors.amber
        : Colors.red;

    // Strip the class-name prefix, e.g. "GooglePlayServicesAvailability.success"
    // → "success", for a compact label.
    final String label = playServicesStatus == null
        ? 'checking…'
        : playServicesStatus.toString().split('.').last;

    return Row(
      children: [
        Icon(Icons.cloud_done, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text('Google Play Services: $label')),
      ],
    );
  }

  /// Row showing current network connectivity with a colour-coded icon.
  Widget _networkRow() {
    final bool hasWifi =
        connectivityResults?.contains(ConnectivityResult.wifi) ?? false;
    final bool hasMobile =
        connectivityResults?.contains(ConnectivityResult.mobile) ?? false;
    final Color color = hasWifi
        ? Colors.green
        : hasMobile
        ? Colors.amber
        : Colors.red;
    final String label = connectivityResults == null
        ? 'checking…'
        : connectivityResults!.map((ConnectivityResult r) => r.name).join(', ');

    return Row(
      children: [
        Icon(Icons.wifi, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text('Network: $label')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Helper widget: model row
// ---------------------------------------------------------------------------

/// One row in the models section: language code, phase icon, Download/Check
/// buttons, and an optional error/timeout explanation below the row.
class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.lang,
    required this.state,
    required this.onDownload,
    required this.onCheck,
  });

  /// BCP-47 code shown at the start of the row.
  final String lang;

  /// Current download state for this language.
  final _ModelDownloadState state;

  /// Called when the user taps "Download".
  final VoidCallback onDownload;

  /// Called when the user taps "Check".
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(width: 32, child: Text(lang.toUpperCase())),
              const SizedBox(width: 8),
              _phaseIcon(),
              const Spacer(),
              ElevatedButton(
                // Enabled only when idle, error or timeout — not while
                // downloading or when already installed.
                onPressed: _canDownload ? onDownload : null,
                child: const Text('Download'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(onPressed: onCheck, child: const Text('Check')),
            ],
          ),
          if (state.errorText != null)
            Padding(
              padding: const EdgeInsets.only(left: 40, top: 2),
              child: Text(
                state.errorText!,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Returns true when the Download button should be active.
  bool get _canDownload =>
      state.phase == _DownloadPhase.idle ||
      state.phase == _DownloadPhase.error ||
      state.phase == _DownloadPhase.timeout;

  /// Returns the phase-appropriate icon widget for this row.
  Widget _phaseIcon() {
    switch (state.phase) {
      case _DownloadPhase.done:
        return const Icon(Icons.check_circle, color: Colors.green, size: 20);
      case _DownloadPhase.downloading:
        return const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case _DownloadPhase.timeout:
        return const Icon(Icons.timer_off, color: Colors.orange, size: 20);
      case _DownloadPhase.error:
        return const Icon(Icons.error, color: Colors.red, size: 20);
      case _DownloadPhase.idle:
        return const Icon(Icons.cloud_download, color: Colors.grey, size: 20);
    }
  }
}
