/// Keyboard-safe form for creating a vocabulary card in a language-pair list.
///
/// The target word is stored as the vocabulary headword; the known-language
/// word is stored as its gloss. Optional study metadata stays with that entry.
///
/// Architecture position: features/learn layer — opened from Learn list actions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../services/translator_language.dart';

/// Form for creating a custom vocabulary card.
class CustomVocabCardSheet extends ConsumerStatefulWidget {
  /// Creates the form with optional source and target language defaults.
  const CustomVocabCardSheet({
    super.key,
    this.initialSourceLanguage,
    this.initialTargetLanguage,
  });

  /// Initial known/source language code, when opened from a specific section.
  final String? initialSourceLanguage;

  /// Initial target language code, when opened from a specific pair list.
  final String? initialTargetLanguage;

  @override
  ConsumerState<CustomVocabCardSheet> createState() =>
      _CustomVocabCardSheetState();
}

class _CustomVocabCardSheetState extends ConsumerState<CustomVocabCardSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _sourceLanguageFieldKey =
      GlobalKey<FormFieldState<String>>();
  final GlobalKey<FormFieldState<String>> _targetLanguageFieldKey =
      GlobalKey<FormFieldState<String>>();
  final TextEditingController _sourceWordController = TextEditingController();
  final TextEditingController _targetWordController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _definitionController = TextEditingController();
  final TextEditingController _wordTypeController = TextEditingController();
  final TextEditingController _exampleSentenceController =
      TextEditingController();

  late String _sourceLanguage;
  late String _targetLanguage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _sourceLanguage = _supportedCode(widget.initialSourceLanguage, 'en');
    final String requestedTarget = _supportedCode(
      widget.initialTargetLanguage,
      'de',
    );
    _targetLanguage = requestedTarget == _sourceLanguage
        ? _fallbackTarget(_sourceLanguage)
        : requestedTarget;
  }

  @override
  void dispose() {
    _sourceWordController.dispose();
    _targetWordController.dispose();
    _categoryController.dispose();
    _definitionController.dispose();
    _wordTypeController.dispose();
    _exampleSentenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final MediaQueryData media = MediaQuery.of(context);
    final double availableHeight =
        (media.size.height - media.viewInsets.bottom - media.viewPadding.top)
            .clamp(0.0, media.size.height)
            .toDouble();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: availableHeight),
        child: Material(
          color: theme.colorScheme.surface,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              media.viewInsets.bottom + media.viewPadding.bottom + 24,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.customCardTitle, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    l10n.customCardRequiredHint,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  KeyedSubtree(
                    key: const ValueKey<String>('custom-card-source-language'),
                    child: _languageField(
                      fieldKey: _sourceLanguageFieldKey,
                      label: '${l10n.customCardSourceLanguage} *',
                      value: _sourceLanguage,
                      excludedCode: null,
                      onChanged: (String? code) {
                        if (code == null) return;
                        setState(() {
                          _sourceLanguage = code;
                          if (_targetLanguage == code) {
                            _targetLanguage = _fallbackTarget(code);
                            _targetLanguageFieldKey.currentState?.didChange(
                              _targetLanguage,
                            );
                          }
                        });
                      },
                      validator: (String? code) =>
                          code == null ? l10n.customCardRequired : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  KeyedSubtree(
                    key: const ValueKey<String>('custom-card-target-language'),
                    child: _languageField(
                      fieldKey: _targetLanguageFieldKey,
                      label: '${l10n.customCardTargetLanguage} *',
                      value: _targetLanguage,
                      excludedCode: _sourceLanguage,
                      onChanged: (String? code) {
                        if (code != null) {
                          setState(() => _targetLanguage = code);
                        }
                      },
                      validator: (String? code) {
                        if (code == null) return l10n.customCardRequired;
                        if (code == _sourceLanguage) {
                          return l10n.customCardLanguagesMustDiffer;
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-source-word'),
                    controller: _sourceWordController,
                    label: '${l10n.customCardSourceWord} *',
                    validator: _validateRequired,
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-target-word'),
                    controller: _targetWordController,
                    label: '${l10n.customCardTargetWord} *',
                    validator: _validateRequired,
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-category'),
                    controller: _categoryController,
                    label: l10n.customCardCategory,
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-definition'),
                    controller: _definitionController,
                    label: l10n.customCardDefinition,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-word-type'),
                    controller: _wordTypeController,
                    label: l10n.customCardWordType,
                  ),
                  const SizedBox(height: 12),
                  _textField(
                    key: const ValueKey<String>('custom-card-example-sentence'),
                    controller: _exampleSentenceController,
                    label: l10n.customCardExampleSentence,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const ValueKey<String>('custom-card-save'),
                      onPressed: _isSaving ? null : _save,
                      child: _isSaving
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.customCardSave),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _languageField({
    required GlobalKey<FormFieldState<String>> fieldKey,
    required String label,
    required String value,
    required String? excludedCode,
    required ValueChanged<String?> onChanged,
    required FormFieldValidator<String> validator,
  }) => DropdownButtonFormField<String>(
    key: fieldKey,
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: TranslatorLanguage.catalog
        .map(
          (TranslatorLanguage language) => DropdownMenuItem<String>(
            value: language.code,
            enabled: language.code != excludedCode,
            child: Text(language.name),
          ),
        )
        .toList(),
    onChanged: onChanged,
    validator: validator,
  );

  Widget _textField({
    required Key key,
    required TextEditingController controller,
    required String label,
    FormFieldValidator<String>? validator,
    int maxLines = 1,
  }) => TextFormField(
    key: key,
    controller: controller,
    decoration: InputDecoration(labelText: label),
    maxLines: maxLines,
    textCapitalization: TextCapitalization.sentences,
    scrollPadding: const EdgeInsets.all(24),
    validator: validator,
  );

  String? _validateRequired(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppLocalizations.of(context)!.customCardRequired;
    }
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      await ref
          .read(vocabListRepositoryProvider)
          .saveCustomCard(
            listName: AppLocalizations.of(context)!
                .customCardTargetListName(_languageName(_targetLanguage)),
            sourceLanguage: _sourceLanguage,
            targetLanguage: _targetLanguage,
            sourceWord: _sourceWordController.text.trim(),
            targetWord: _targetWordController.text.trim(),
            categoryName: _optionalValue(_categoryController.text),
            definition: _optionalValue(_definitionController.text),
            wordType: _optionalValue(_wordTypeController.text),
            exampleSentence: _optionalValue(_exampleSentenceController.text),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      debugPrint('Failed to save custom vocabulary card: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.customCardSaveError),
        ),
      );
    }
  }

  String _languageName(String code) => TranslatorLanguage.catalog
      .firstWhere((language) => language.code == code)
      .name;

  String _supportedCode(String? requested, String fallback) {
    if (requested != null &&
        TranslatorLanguage.catalog.any(
          (language) => language.code == requested,
        )) {
      return requested;
    }
    return fallback;
  }

  String _fallbackTarget(String source) => TranslatorLanguage.catalog
      .firstWhere((language) => language.code != source)
      .code;

  String? _optionalValue(String value) {
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
