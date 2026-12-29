/// Bottom sheet shown before a practice session starts.
///
/// Lets the user pick:
///   - Practice from: all vocabulary, or a specific [VocabList].
///   - Practice mode: flashcard / multiple-choice / typing / dictation.
///   - Direction: foreign→English or English→foreign.
///   - Session card cap.
///
/// Tapping "Start" persists mode/direction/cap to their settings notifiers and
/// returns a [PracticeSessionArgs] with the chosen list filter.  Dismissing or
/// tapping the close icon returns null so the caller knows not to push the route.
///
/// Multiple-choice mode is disabled (shown with a tooltip) when [vocabTotal]
/// is fewer than 4, matching the minimum distractor count enforced by
/// [PracticeSessionNotifier].
///
/// Architecture position: features/practice layer — shown by [VocabScreen] and
/// [LearnScreen].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../vocab/vocab_list_display_name.dart';
import '../../l10n/app_localizations.dart';
import 'practice_session_args.dart';

// ---------------------------------------------------------------------------
// File-scoped provider helpers
// ---------------------------------------------------------------------------

/// StreamProvider for all vocab lists — populates the "Practice from" selector.
final _startSheetListsProvider = StreamProvider.autoDispose<List<VocabList>>(
  (ref) => ref.watch(vocabListRepositoryProvider).watchLists(),
);

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

/// Bottom sheet for practice session configuration.
///
/// [vocabTotal] is the total saved vocab entries under the current filter;
/// it controls whether multiple-choice mode is selectable.
/// [preselectedListId] / [preselectedListName] let callers (e.g. the My Lists
/// section) open the sheet with a list already chosen.
class PracticeStartSheet extends ConsumerStatefulWidget {
  /// Creates the practice start sheet.
  const PracticeStartSheet({
    required this.vocabTotal,
    this.preselectedListId,
    this.preselectedListName,
    super.key,
  });

  /// Total saved vocab entries in the current filter scope.
  final int vocabTotal;

  /// Pre-selected list id; null means "All my vocabulary".
  final int? preselectedListId;

  /// Display name for [preselectedListId]; shown as the initial chip label.
  final String? preselectedListName;

  @override
  ConsumerState<PracticeStartSheet> createState() => _PracticeStartSheetState();
}

class _PracticeStartSheetState extends ConsumerState<PracticeStartSheet> {
  // Local selections — initialised from providers in didChangeDependencies.
  String _mode = kPracticeModeDefault;
  String _direction = kPracticeDirectionDefault;
  int _cap = kPracticeCapDefault;

  /// Selected list id; null = "All my vocabulary".
  int? _selectedListId;
  String? _selectedListName;

  /// True once the providers have delivered their initial values.
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      final String? modeVal = ref.read(practiceModeProvider).asData?.value;
      final String? dirVal = ref.read(practiceDirectionProvider).asData?.value;
      final int? capVal = ref.read(practiceCapProvider).asData?.value;
      setState(() {
        if (modeVal != null) _mode = modeVal;
        if (dirVal != null) _direction = dirVal;
        if (capVal != null) _cap = capVal;
        _selectedListId = widget.preselectedListId;
        _selectedListName = widget.preselectedListName;
        _ready = true;
      });
    }
  }

  /// Whether multiple-choice mode is selectable (needs ≥4 entries).
  bool get _choiceEnabled => widget.vocabTotal >= 4;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final List<VocabList> lists =
        ref.watch(_startSheetListsProvider).asData?.value ?? [];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Title row ────────────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.practiceStartTitle,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: l10n.cancel,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // ── Practice from (list selector) ─────────────────────────────────
            // Only shown when at least one list exists.
            if (lists.isNotEmpty) ...[
              Text(l10n.practiceStartFrom),
              const SizedBox(height: 4),
              _ListSelectorChips(
                lists: lists,
                selectedListId: _selectedListId,
                allLabel: l10n.practiceFromAll,
                onSelected: (id, name) => setState(() {
                  _selectedListId = id;
                  _selectedListName = name;
                }),
              ),
              const SizedBox(height: 12),
            ],

            // ── Mode selector ─────────────────────────────────────────────────
            Text(l10n.settingsPracticeMode),
            const SizedBox(height: 4),
            _ModeChips(
              selected: _mode,
              choiceEnabled: _choiceEnabled,
              choiceDisabledHint: l10n.practiceStartChoiceDisabledHint,
              onChanged: (m) => setState(() => _mode = m),
              l10n: l10n,
            ),

            const SizedBox(height: 12),

            // ── Direction selector ────────────────────────────────────────────
            Text(l10n.settingsPracticeDirection),
            const SizedBox(height: 4),
            _DirectionChips(
              selected: _direction,
              onChanged: (d) => setState(() => _direction = d),
              l10n: l10n,
            ),

            const SizedBox(height: 12),

            // ── Card cap selector ─────────────────────────────────────────────
            Text(l10n.settingsPracticeCap),
            const SizedBox(height: 4),
            _CapChips(
              selected: _cap,
              onChanged: (c) => setState(() => _cap = c),
            ),

            const SizedBox(height: 16),

            // ── Start button ──────────────────────────────────────────────────
            FilledButton(
              onPressed: _start,
              child: Text(l10n.practiceStartButton),
            ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Persists the user's selections and closes the sheet with [PracticeSessionArgs].
  Future<void> _start() async {
    await Future.wait([
      ref.read(practiceModeProvider.notifier).set(_mode),
      ref.read(practiceDirectionProvider.notifier).set(_direction),
      ref.read(practiceCapProvider.notifier).set(_cap),
    ]);
    if (mounted) {
      Navigator.of(context).pop(
        PracticeSessionArgs(
          listId: _selectedListId,
          listName: _selectedListName,
        ),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// Private chip-group widgets
// ---------------------------------------------------------------------------

/// Chip row for selecting "All my vocabulary" or one specific list.
class _ListSelectorChips extends StatelessWidget {
  const _ListSelectorChips({
    required this.lists,
    required this.selectedListId,
    required this.allLabel,
    required this.onSelected,
  });

  final List<VocabList> lists;
  final int? selectedListId;
  final String allLabel;

  /// Called with (listId, listName); listId is null for "All".
  final void Function(int? listId, String? listName) onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        _Chip(
          label: allLabel,
          selected: selectedListId == null,
          onSelected: (_) => onSelected(null, null),
        ),
        for (final VocabList list in lists)
          _Chip(
            label: vocabListDisplayName(list),
            selected: selectedListId == list.id,
            onSelected: (_) => onSelected(list.id, vocabListDisplayName(list)),
          ),
      ],
    );
  }
}

/// Three-way chip selector for practice mode.
class _ModeChips extends StatelessWidget {
  const _ModeChips({
    required this.selected,
    required this.choiceEnabled,
    required this.choiceDisabledHint,
    required this.onChanged,
    required this.l10n,
  });

  final String selected;
  final bool choiceEnabled;
  final String choiceDisabledHint;
  final ValueChanged<String> onChanged;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        _Chip(
          label: l10n.settingsPracticeModeFlashcard,
          selected: selected == kPracticeModeFlashcard,
          onSelected: (_) => onChanged(kPracticeModeFlashcard),
        ),
        Tooltip(
          message: choiceEnabled ? '' : choiceDisabledHint,
          child: _Chip(
            label: l10n.settingsPracticeModeChoice,
            selected: selected == kPracticeModeChoice,
            onSelected: choiceEnabled
                ? (_) => onChanged(kPracticeModeChoice)
                : null,
          ),
        ),
        _Chip(
          label: l10n.settingsPracticeModeTyping,
          selected: selected == kPracticeModeTyping,
          onSelected: (_) => onChanged(kPracticeModeTyping),
        ),
        _Chip(
          label: l10n.settingsPracticeModeDictation,
          selected: selected == kPracticeModeDictation,
          onSelected: (_) => onChanged(kPracticeModeDictation),
        ),
        _Chip(
          label: l10n.settingsPracticeModeMixed,
          selected: selected == kPracticeModeMixed,
          onSelected: (_) => onChanged(kPracticeModeMixed),
        ),
      ],
    );
  }
}

/// Two-way chip selector for practice direction.
class _DirectionChips extends StatelessWidget {
  const _DirectionChips({
    required this.selected,
    required this.onChanged,
    required this.l10n,
  });

  final String selected;
  final ValueChanged<String> onChanged;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        _Chip(
          label: l10n.settingsPracticeDirectionForeign,
          selected: selected == kPracticeDirectionForeignFirst,
          onSelected: (_) => onChanged(kPracticeDirectionForeignFirst),
        ),
        _Chip(
          label: l10n.settingsPracticeDirectionEn,
          selected: selected == kPracticeDirectionEnFirst,
          onSelected: (_) => onChanged(kPracticeDirectionEnFirst),
        ),
      ],
    );
  }
}

/// Cap option chips (10 / 20 / 30 / 50).
class _CapChips extends StatelessWidget {
  const _CapChips({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final int cap in kPracticeCapOptions)
          _Chip(
            label: cap.toString(),
            selected: selected == cap,
            onSelected: (_) => onChanged(cap),
          ),
      ],
    );
  }
}

/// Single-select choice chip with selected/unselected styling.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, this.onSelected});

  final String label;
  final bool selected;

  /// Null disables the chip (used when multiple-choice is unavailable).
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
    );
  }
}
