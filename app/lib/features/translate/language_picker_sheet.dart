/// Searchable language picker with on-device model status.
///
/// Architecture position: features/translate layer — opened from
/// [TranslateScreen] for source and target language selection.
library;

import 'package:flutter/material.dart';

import '../../services/translator_language.dart';

/// A searchable bottom-sheet picker for translator languages.
class LanguagePickerSheet extends StatefulWidget {
  /// Creates the picker with labels and an asynchronous installed-model check.
  const LanguagePickerSheet({
    required this.title,
    required this.searchHint,
    required this.selectedCode,
    required this.languages,
    required this.installedLabel,
    required this.needsDownloadLabel,
    required this.statusUnavailableLabel,
    required this.isModelInstalled,
    this.autoDetectLabel,
    super.key,
  });

  /// Title shown above the search field.
  final String title;

  /// Search-field hint text.
  final String searchHint;

  /// Current BCP-47 code or the Auto-detect option.
  final String selectedCode;

  /// Languages available to select.
  final List<TranslatorLanguage> languages;

  /// Label shown when a language model is installed.
  final String installedLabel;

  /// Label shown when a language model needs downloading.
  final String needsDownloadLabel;

  /// Label shown when checking model status fails.
  final String statusUnavailableLabel;

  /// Optional source-only Auto-detect option label.
  final String? autoDetectLabel;

  /// Checks whether [languageCode]'s on-device translation model is installed.
  final Future<bool> Function(String languageCode) isModelInstalled;

  @override
  State<LanguagePickerSheet> createState() => _LanguagePickerSheetState();
}

class _LanguagePickerSheetState extends State<LanguagePickerSheet> {
  final Map<String, Future<bool>> _modelChecks = {};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double availableHeight =
        (media.size.height -
                media.viewInsets.bottom -
                media.viewPadding.bottom -
                32)
            .clamp(240.0, media.size.height)
            .toDouble();
    final String normalizedQuery = _query.trim().toLowerCase();
    final List<TranslatorLanguage> filteredLanguages = widget.languages
        .where(
          (TranslatorLanguage language) =>
              language.code.toLowerCase().contains(normalizedQuery) ||
              language.name.toLowerCase().contains(normalizedQuery),
        )
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        media.viewInsets.bottom + media.viewPadding.bottom + 16,
      ),
      child: SizedBox(
        height: availableHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('language-picker-search'),
              decoration: InputDecoration(
                hintText: widget.searchHint,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
              onChanged: (String value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount:
                    filteredLanguages.length +
                    (widget.autoDetectLabel == null ? 0 : 1),
                itemBuilder: (BuildContext context, int index) {
                  if (widget.autoDetectLabel != null && index == 0) {
                    return ListTile(
                      leading: const Icon(Icons.auto_awesome),
                      title: Text(widget.autoDetectLabel!),
                      selected: widget.selectedCode == 'auto',
                      trailing: widget.selectedCode == 'auto'
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop('auto'),
                    );
                  }
                  final int languageIndex =
                      index - (widget.autoDetectLabel == null ? 0 : 1);
                  return _buildLanguageTile(
                    context,
                    filteredLanguages[languageIndex],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageTile(BuildContext context, TranslatorLanguage language) {
    final Future<bool> modelCheck = _modelChecks.putIfAbsent(
      language.code,
      () => widget.isModelInstalled(language.code),
    );
    final bool isSelected = widget.selectedCode == language.code;

    return ListTile(
      title: Text(language.name),
      subtitle: FutureBuilder<bool>(
        future: modelCheck,
        builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
          if (snapshot.hasError) {
            return Text(widget.statusUnavailableLabel);
          }
          if (!snapshot.hasData) return const SizedBox.shrink();
          return Text(
            snapshot.data! ? widget.installedLabel : widget.needsDownloadLabel,
          );
        },
      ),
      trailing: isSelected ? const Icon(Icons.check) : null,
      selected: isSelected,
      onTap: () => Navigator.of(context).pop(language.code),
    );
  }
}
