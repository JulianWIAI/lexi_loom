// SPIKE: throwaway development screen — delete after Phase 3A decision
//
// Debug-only screen for measuring ML Kit on-device translation latency and
// checking model download status per language. Accessible from the Settings
// developer section. Remove this file and its route after the Phase 3A
// latency decision has been made and recorded in docs/DECISIONS.md.
//
// Architecture position: spike/ layer — not part of the production feature set.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/translation_service.dart';
import '../services/translation_service_provider.dart';

/// Spike screen for measuring ML Kit translation performance.
///
/// Shows language pickers, an input field, a translate button, timing output,
/// and model status. Used to gather latency numbers before committing to ML Kit
/// as the Phase 3 translation backend.
class TranslationSpikeScreen extends ConsumerStatefulWidget {
  /// Creates the translation spike screen.
  const TranslationSpikeScreen({super.key});

  @override
  ConsumerState<TranslationSpikeScreen> createState() =>
      _TranslationSpikeScreenState();
}

class _TranslationSpikeScreenState
    extends ConsumerState<TranslationSpikeScreen> {
  /// Currently selected source language BCP-47 code.
  String _sourceLang = 'en';

  /// Currently selected target language BCP-47 code.
  String _targetLang = 'de';

  /// Controller for the source text input.
  final TextEditingController _input = TextEditingController();

  /// Translation result text, or error message if translation failed.
  String _output = '';

  /// Human-readable timing display, e.g. '123 ms'.
  String _timing = '';

  /// Whether the target language model is currently installed.
  bool _modelInstalled = false;

  /// Whether a translate or download operation is in progress.
  bool _busy = false;

  /// Languages available for selection (source and target).
  static const List<String> _languages = ['en', 'de', 'fr', 'es', 'nl', 'it'];

  @override
  void initState() {
    super.initState();
    // Check model status for the initial target language on first build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkModel());
  }

  /// Checks whether the ML Kit model for [_targetLang] is installed.
  Future<void> _checkModel() async {
    final TranslationService? svc = ref.read(translationServiceProvider);
    if (svc == null) return;
    final bool installed = await svc.isModelInstalled(_targetLang);
    if (mounted) setState(() => _modelInstalled = installed);
  }

  /// Runs translation and records elapsed time in milliseconds.
  Future<void> _translate() async {
    final TranslationService? svc = ref.read(translationServiceProvider);
    if (svc == null) return;

    final String text = _input.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _busy = true;
      _output = '';
      _timing = '';
    });

    final Stopwatch sw = Stopwatch()..start();
    try {
      final String result = await svc.translate(text, _sourceLang, _targetLang);
      sw.stop();
      if (mounted) {
        setState(() {
          _output = result;
          _timing = '${sw.elapsedMilliseconds} ms';
        });
      }
    } catch (e) {
      sw.stop();
      if (mounted) {
        setState(() {
          _output = 'Error: $e';
          _timing = '${sw.elapsedMilliseconds} ms';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Downloads the ML Kit model for [_targetLang].
  Future<void> _downloadModel() async {
    final TranslationService? svc = ref.read(translationServiceProvider);
    if (svc == null) return;

    setState(() => _busy = true);
    try {
      await svc.ensureModel(_targetLang);
      await _checkModel();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TranslationService? svc = ref.watch(translationServiceProvider);
    final ThemeData theme = Theme.of(context);

    // When the platform does not support ML Kit, show a simple message.
    if (svc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Translation Spike (3A)')),
        body: const Center(
          child: Text('ML Kit not available on this platform'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Translation Spike (3A)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Language pickers ───────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                // Plain DropdownButton avoids the deprecated `value` parameter
                // on DropdownButtonFormField (deprecated after Flutter 3.33).
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Source language',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _sourceLang,
                      isDense: true,
                      items: [
                        for (final String lang in _languages)
                          DropdownMenuItem<String>(
                              value: lang, child: Text(lang)),
                      ],
                      onChanged: (String? v) {
                        if (v != null) setState(() => _sourceLang = v);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Target language',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _targetLang,
                      isDense: true,
                      items: [
                        for (final String lang in _languages)
                          DropdownMenuItem<String>(
                              value: lang, child: Text(lang)),
                      ],
                      onChanged: (String? v) {
                        if (v != null) {
                          setState(() => _targetLang = v);
                          _checkModel();
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Source input ───────────────────────────────────────────────────
          TextField(
            controller: _input,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Source text',
              border: OutlineInputBorder(),
              hintText: 'Enter text to translate…',
            ),
          ),

          const SizedBox(height: 12),

          // ── Translate button ───────────────────────────────────────────────
          ElevatedButton(
            onPressed: _busy ? null : _translate,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Translate'),
          ),

          const SizedBox(height: 12),

          // ── Output field ───────────────────────────────────────────────────
          // TextFormField with initialValue is used for read-only display so
          // no persistent controller is needed. The key forces a rebuild when
          // _output changes, which is required for initialValue to update.
          TextFormField(
            key: ValueKey(_output),
            initialValue: _output,
            readOnly: true,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Translation output',
              border: OutlineInputBorder(),
            ),
          ),

          if (_timing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Time: $_timing',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],

          const SizedBox(height: 16),
          const Divider(),

          // ── Model status section ───────────────────────────────────────────
          Text('Model status', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _modelInstalled ? Icons.check_circle : Icons.warning_amber,
                color: _modelInstalled
                    ? theme.colorScheme.primary
                    : Colors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _modelInstalled
                      ? 'Model for $_targetLang is installed'
                      : 'Model for $_targetLang is not installed',
                ),
              ),
              if (!_modelInstalled)
                TextButton(
                  onPressed: _busy ? null : _downloadModel,
                  child: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Download'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
