/// Helper that lets the user save a path unit's words as a custom study list.
///
/// [SaveAsListButton.showSaveDialog] shows a confirmation bottom sheet with a
/// pre-filled list name.  On confirm it calls [VocabListRepository.createListFromWords]
/// and shows a SnackBar with the result.  Duplicate detection is handled by the
/// repository: if a list with the same name and language already exists, the
/// user sees an "Already saved" message instead.
///
/// Architecture position: features/learn/path layer — called from
/// [PathLessonTile] and [PathUnitTile].
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router.dart';
import '../../../data/repositories/vocab_list_repository.dart';
import '../../../data/user_database_provider.dart';
import '../../../l10n/app_localizations.dart';

/// Static utilities for saving path content as a study list.
abstract final class SaveAsListButton {
  /// Shows a bottom-sheet dialog to save [words] as a vocab list.
  ///
  /// [defaultName] pre-fills the list name input.
  /// [language] is the BCP-47 code of the dictionary language.
  /// [source] is 'path' or 'category'.
  /// [words] is a list of word records accepted directly by [VocabListRepository.createListFromWords].
  ///
  /// Uses [ProviderScope.containerOf] to read the [vocabListRepositoryProvider]
  /// without requiring a [WidgetRef] from the caller.
  ///
  /// When a list with the same name already exists the SnackBar shows an "Open"
  /// action that navigates to the Learn tab where the list is visible.
  static Future<void> showSaveDialog({
    required BuildContext context,
    required String defaultName,
    required String language,
    required List<({String headwordText, String englishGloss, int? freqRank})>
    words,
    Map<String, String> definitions = const {},
    required String source,
  }) async {
    final String? confirmedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) => AnimatedPadding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: _SaveAsListSheet(
          defaultName: defaultName,
          wordCount: words.length,
        ),
      ),
    );
    if (confirmedName == null || !context.mounted) return;

    // Read the repository via the ProviderContainer that wraps the widget tree.
    final VocabListRepository repo = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(vocabListRepositoryProvider);

    final result = await repo.createListFromWords(
      name: confirmedName,
      language: language,
      source: source,
      words: words,
      definitions: definitions,
    );

    if (!context.mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();

    if (result.alreadyExisted) {
      // List already exists: offer to open the Learn tab where it is visible.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.vocabListAlreadySaved(words.length, confirmedName),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => GoRouter.of(context).goNamed(kRouteLearn),
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.vocabListSaved(words.length, confirmedName)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}

// ── Bottom sheet ──────────────────────────────────────────────────────────────

/// Modal bottom sheet for confirming (and optionally editing) the list name.
class _SaveAsListSheet extends StatefulWidget {
  const _SaveAsListSheet({required this.defaultName, required this.wordCount});

  /// Pre-filled list name, editable by the user.
  final String defaultName;

  /// Number of words that will be added to the list; shown as context.
  final int wordCount;

  @override
  State<_SaveAsListSheet> createState() => _SaveAsListSheetState();
}

class _SaveAsListSheetState extends State<_SaveAsListSheet> {
  late final TextEditingController _controller;
  final FocusNode _nameFocusNode = FocusNode();
  final GlobalKey _nameFieldKey = GlobalKey();
  final GlobalKey _saveActionKey = GlobalKey();
  double _lastKeyboardInset = 0;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.defaultName);
    _nameFocusNode.addListener(_ensureNameFieldVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _nameFocusNode
      ..removeListener(_ensureNameFieldVisible)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboardInset == _lastKeyboardInset) return;
    _lastKeyboardInset = keyboardInset;
    if (keyboardInset > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ensureSaveActionVisible();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MediaQueryData media = MediaQuery.of(context);
    final double availableHeight =
        (media.size.height - media.viewInsets.bottom - media.viewPadding.top)
            .clamp(0.0, media.size.height)
            .toDouble();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: availableHeight),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          media.viewInsets.bottom + media.viewPadding.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Save as study list', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.wordCount} ${widget.wordCount == 1 ? 'word' : 'words'} will be added',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: _nameFieldKey,
              controller: _controller,
              focusNode: _nameFocusNode,
              scrollPadding: EdgeInsets.only(
                bottom: media.viewInsets.bottom + 24,
              ),
              decoration: const InputDecoration(
                labelText: 'List name',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => _confirm(),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: _saveActionKey,
                  onPressed: _confirm,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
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

  void _ensureSaveActionVisible() {
    final BuildContext? actionContext = _saveActionKey.currentContext;
    if (!mounted || actionContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        actionContext,
        alignment: 1,
        duration: const Duration(milliseconds: 150),
      ),
    );
  }

  void _confirm() {
    final String name = _controller.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }
}
