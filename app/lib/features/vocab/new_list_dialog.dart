/// Dialog for creating a new vocabulary list.
///
/// Shows a name text field and, when [availableLanguages] is non-empty, a
/// language dropdown.  Returns a `({String name, String language})?` record on
/// confirm and null on cancel.  Used in both "create" and "rename" modes:
/// - Create mode: pass [availableLanguages] so the user can pick or see the
///   pre-selected language.
/// - Rename mode: leave [availableLanguages] empty; language is not shown and
///   the caller reads only the returned name.
///
/// Architecture position: features/vocab layer — used by [AddToListSheet] and
/// the vocab screen's list chip section.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// An [AlertDialog] that prompts the user for a vocabulary list name and,
/// optionally, a language.
///
/// [initialName] pre-fills the name field (rename flow).
/// [initialLanguage] pre-selects the language in the dropdown.
/// [availableLanguages] is the list of language codes offered in the dropdown.
/// When empty, the language UI is hidden and language = [initialLanguage] ?? ''.
///
/// Returns `({String name, String language})?` via [Navigator.pop]: non-null
/// only when the user confirms with a non-empty name.
class NewListDialog extends StatefulWidget {
  /// Creates the new-list / rename-list dialog.
  const NewListDialog({
    super.key,
    this.initialName,
    this.initialLanguage,
    this.availableLanguages = const [],
  });

  /// Pre-filled text; null means start with an empty field (new list).
  final String? initialName;

  /// Language code to pre-select in the dropdown, e.g. 'de'.
  final String? initialLanguage;

  /// Language codes to offer in the dropdown.  Empty = hide the language UI.
  final List<String> availableLanguages;

  @override
  State<NewListDialog> createState() => _NewListDialogState();
}

class _NewListDialogState extends State<NewListDialog> {
  late final TextEditingController _ctrl;
  final FocusNode _nameFocusNode = FocusNode();
  final GlobalKey _nameFieldKey = GlobalKey();
  late String _selectedLang;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
    _selectedLang = widget.initialLanguage ?? '';
    _nameFocusNode.addListener(_ensureNameFieldVisible);
  }

  @override
  void dispose() {
    _nameFocusNode
      ..removeListener(_ensureNameFieldVisible)
      ..dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final bool showLang = widget.availableLanguages.isNotEmpty;

    return AlertDialog(
      scrollable: true,
      title: Text(l10n.vocabNewList),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: _nameFieldKey,
            controller: _ctrl,
            focusNode: _nameFocusNode,
            scrollPadding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
            ),
            decoration: InputDecoration(hintText: l10n.vocabListNameHint),
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            // Confirm on keyboard submit when no language dropdown is shown.
            onSubmitted: showLang ? null : (_) => _confirm(context),
          ),
          if (showLang) ...[
            const SizedBox(height: 16),
            DropdownMenu<String>(
              initialSelection:
                  widget.availableLanguages.contains(_selectedLang)
                  ? _selectedLang
                  : widget.availableLanguages.first,
              label: Text(l10n.settingsSectionLanguage),
              expandedInsets: EdgeInsets.zero,
              dropdownMenuEntries: [
                for (final lang in widget.availableLanguages)
                  DropdownMenuEntry(value: lang, label: lang.toUpperCase()),
              ],
              onSelected: (v) {
                if (v != null) setState(() => _selectedLang = v);
              },
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => _confirm(context),
          child: Text(l10n.vocabCreateList),
        ),
      ],
    );
  }

  void _ensureNameFieldVisible() {
    if (!_nameFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? fieldContext = _nameFieldKey.currentContext;
      if (!mounted || fieldContext == null) return;
      unawaited(
        Scrollable.ensureVisible(
          fieldContext,
          alignment: 0.4,
          duration: const Duration(milliseconds: 150),
        ),
      );
    });
  }

  /// Pops the dialog with `({name, language})`, or no-ops if the name is empty.
  void _confirm(BuildContext context) {
    final String name = _ctrl.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop((name: name, language: _selectedLang));
  }
}
