/// Dialog for creating a new vocabulary list.
///
/// Shows a name text field and Create / Cancel buttons.  The dialog returns
/// the entered name string on confirm and null on cancel.
///
/// Architecture position: features/vocab layer — used by [AddToListSheet] and
/// the vocab screen's list chip section.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// An [AlertDialog] that prompts the user for a vocabulary list name.
///
/// When [initialName] is provided, the field is pre-filled (rename flow).
/// Returns the trimmed name string when the user taps "Create", or null when
/// they cancel.
class NewListDialog extends StatefulWidget {
  /// Creates the new-list dialog.
  ///
  /// Pass [initialName] to pre-fill the field for a rename operation.
  const NewListDialog({super.key, this.initialName});

  /// Pre-filled text; null means start with an empty field (new list).
  final String? initialName;

  @override
  State<NewListDialog> createState() => _NewListDialogState();
}

class _NewListDialogState extends State<NewListDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.vocabNewList),
      content: TextField(
        controller: _ctrl,
        decoration: InputDecoration(hintText: l10n.vocabListNameHint),
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        // Confirm on keyboard submit so the user does not need to tap the button.
        onSubmitted: (_) => _confirm(context),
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

  /// Pops the dialog with the trimmed name, or does nothing if the field is empty.
  void _confirm(BuildContext context) {
    final String name = _ctrl.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }
}
