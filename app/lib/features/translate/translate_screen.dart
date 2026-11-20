/// Translate screen for Lexi Loom (Phase 3B).
///
/// Provides on-device sentence translation powered by [TranslationService].
/// Layout:
///   - AppBar with title and "Beta" Chip.
///   - Two language pickers (source / target) with a swap button.
///   - Source text input field.
///   - If the service is null (non-Android): "not available on this platform".
///   - If the target-language model is not installed: a warning card with a
///     download button.
///   - Translate button that calls [TranslationService.translate].
///   - SelectableText output with copy and TTS speaker buttons.
///   - History ExpansionTile showing the last 5 entries.
///
/// Architecture position: features/translate layer — routed to by core/router.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/translation_entry.dart';
import '../../l10n/app_localizations.dart';
import '../../services/tts_provider.dart';
import '../../services/translation_service_provider.dart';
import 'translation_history_notifier.dart';

/// Language codes and their display names shown in the pickers.
///
/// Only the six Latin-script languages are shown here; Japanese is added in
/// Phase 2 when the Japanese pack ships.
const List<_LangOption> _kLanguages = [
  _LangOption('en', 'English'),
  _LangOption('de', 'Deutsch'),
  _LangOption('fr', 'Français'),
  _LangOption('es', 'Español'),
  _LangOption('nl', 'Nederlands'),
  _LangOption('it', 'Italiano'),
];

/// Number of history entries shown in the expansion tile.
const int _kHistoryDisplayCount = 5;

// ── Screen widget ─────────────────────────────────────────────────────────────

/// Full-page translate screen.
///
/// Uses [ConsumerStatefulWidget] because local UI state (source text,
/// translation output, busy flag, model-install status) is managed inside the
/// [State] class while Riverpod providers are accessed via [WidgetRef].
class TranslateScreen extends ConsumerStatefulWidget {
  /// Creates the translate screen.
  const TranslateScreen({super.key});

  @override
  ConsumerState<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends ConsumerState<TranslateScreen> {
  /// Currently selected source language BCP-47 code.
  String _fromLang = 'en';

  /// Currently selected target language BCP-47 code.
  String _toLang = 'de';

  /// Controller for the source text field.
  final TextEditingController _textController = TextEditingController();

  /// The last translation output, or null if none yet.
  String? _output;

  /// True while a translation or model-download call is in progress.
  bool _busy = false;

  /// Cached result of the model-installed check for [_toLang].
  /// Null means the check has not completed yet.
  bool? _modelInstalled;

  /// True while the model download is in progress.
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    // Kick off the model-installed check after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkModel());
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Checks whether the model for the current [_toLang] is installed.
  Future<void> _checkModel() async {
    final svc = ref.read(translationServiceProvider);
    if (svc == null) return;
    final bool installed = await svc.isModelInstalled(_toLang);
    if (mounted) setState(() => _modelInstalled = installed);
  }

  /// Swaps [_fromLang] and [_toLang] and re-checks the model.
  void _swap() {
    setState(() {
      final String tmp = _fromLang;
      _fromLang = _toLang;
      _toLang = tmp;
      _modelInstalled = null;
      _output = null;
    });
    _checkModel();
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
    });
    try {
      final String result = await svc.translate(text, _fromLang, _toLang);
      if (!mounted) return;
      setState(() => _output = result);
      // Record in in-memory history.
      ref.read(translationHistoryProvider.notifier).add(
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
        SnackBar(content: Text('Translation failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Downloads the model for [_toLang] and re-checks availability.
  Future<void> _downloadModel() async {
    final svc = ref.read(translationServiceProvider);
    if (svc == null) return;
    setState(() => _downloading = true);
    try {
      await svc.ensureModel(_toLang);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
    await _checkModel();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final svc = ref.watch(translationServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.translateTitle),
            const SizedBox(width: 8),
            // "Beta" badge marking the feature as experimental.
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
      ),
      body: svc == null
          ? _buildNotAvailable(l10n)
          : _buildContent(l10n),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildLanguagePickers(l10n),
        const SizedBox(height: 16),
        _buildSourceInput(l10n),
        const SizedBox(height: 8),
        if (_modelInstalled == false) _buildModelBanner(l10n),
        const SizedBox(height: 8),
        _buildTranslateButton(l10n),
        if (_output != null) ...[
          const SizedBox(height: 16),
          _buildOutput(l10n),
        ],
        const SizedBox(height: 16),
        _buildHistory(l10n),
      ],
    );
  }

  /// Row with source picker, swap button, and target picker.
  Widget _buildLanguagePickers(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(child: _buildLangDropdown(_fromLang, l10n.translateSourceLang,
            (String? code) {
          if (code != null) {
            setState(() {
              _fromLang = code;
              _output = null;
            });
          }
        })),
        // Swap button between the two pickers.
        Semantics(
          label: 'Swap languages',
          child: IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Swap languages',
            onPressed: _swap,
          ),
        ),
        Expanded(child: _buildLangDropdown(_toLang, l10n.translateTargetLang,
            (String? code) {
          if (code != null) {
            setState(() {
              _toLang = code;
              _modelInstalled = null;
              _output = null;
            });
            _checkModel();
          }
        })),
      ],
    );
  }

  /// A labeled dropdown for picking one language from [_kLanguages].
  Widget _buildLangDropdown(
    String selected,
    String label,
    ValueChanged<String?> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        DropdownButton<String>(
          value: selected,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          items: [
            for (final _LangOption opt in _kLanguages)
              DropdownMenuItem<String>(
                value: opt.code,
                child: Text(opt.name),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }

  /// Text field for the source text.
  Widget _buildSourceInput(AppLocalizations l10n) {
    return TextField(
      controller: _textController,
      maxLines: 4,
      minLines: 2,
      decoration: InputDecoration(
        hintText: l10n.translateInputHint,
        border: const OutlineInputBorder(),
      ),
      textInputAction: TextInputAction.newline,
    );
  }

  /// Warning card shown when the target-language model is not installed.
  Widget _buildModelBanner(AppLocalizations l10n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l10n.translateModelNotInstalled(_toLang)),
            ),
            const SizedBox(width: 8),
            _downloading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : ElevatedButton(
                    onPressed: _downloadModel,
                    child: Text(l10n.translateDownload),
                  ),
          ],
        ),
      ),
    );
  }

  /// Translate button (or progress indicator while busy).
  Widget _buildTranslateButton(AppLocalizations l10n) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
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

  /// SelectableText output with copy and TTS action buttons.
  Widget _buildOutput(AppLocalizations l10n) {
    final String output = _output!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.outline,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(output),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            // Copy button: writes the translated text to the clipboard.
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: l10n.translateCopy,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: output));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Copied'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
            ),
            // TTS speaker button: speaks the translated text in the target lang.
            IconButton(
              icon: const Icon(Icons.volume_up_outlined),
              tooltip: 'Speak translation',
              onPressed: () {
                final tts = ref.read(ttsProvider);
                tts.speak(output, _toLang);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// History expansion tile showing the last [_kHistoryDisplayCount] entries.
  Widget _buildHistory(AppLocalizations l10n) {
    final history = ref.watch(translationHistoryProvider);
    final List<TranslationEntry> entries = history.entries;
    final List<TranslationEntry> recent =
        entries.length > _kHistoryDisplayCount
            ? entries.sublist(0, _kHistoryDisplayCount)
            : entries;

    return ExpansionTile(
      title: Text(l10n.translateHistory(entries.length)),
      children: [
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(l10n.translateHistoryEmpty),
          )
        else ...[
          for (final TranslationEntry e in recent)
            ListTile(
              dense: true,
              title: Text(
                '${e.fromLang} → ${e.toLang}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              subtitle: Text(
                '${e.sourceText} → ${e.translatedText}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          // Clear button at the bottom of the history list.
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () =>
                  ref.read(translationHistoryProvider.notifier).clear(),
              child: Text(l10n.translateHistoryClear),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Internal helper ───────────────────────────────────────────────────────────

/// A language option for the picker dropdowns.
class _LangOption {
  const _LangOption(this.code, this.name);

  /// BCP-47 language code.
  final String code;

  /// Human-readable display name shown in the dropdown.
  final String name;
}
