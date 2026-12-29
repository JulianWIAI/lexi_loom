/// Widget that renders one part-of-speech section on the word detail screen.
///
/// Shows the POS label, IPA, gender/article, a row of sense-group chips (when
/// there are multiple groups), and the [LanguageCard]s for the currently
/// selected group.
///
/// Architecture position: features/word_detail layer — rendered by
/// [WordDetailBody] for each [PosSection].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/pos_section.dart';
import '../../data/models/sense_group.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/settings_providers.dart';
import '../vocab/add_vocab_button.dart';
import 'language_card.dart';

/// Renders a single [PosSection] including sense-chip bar and language cards.
///
/// Extends [ConsumerStatefulWidget] to track the selected sense-chip index
/// locally (no need to persist across navigations).
class PosSectionWidget extends ConsumerStatefulWidget {
  /// Creates a POS section widget.
  const PosSectionWidget({
    super.key,
    required this.section,
    required this.dictLang,
  });

  /// The POS section data to display.
  final PosSection section;

  /// BCP-47 code of the dictionary language for this word detail.
  ///
  /// Used to suppress the card for the dictionary language itself:
  /// the user is already looking at a word in that language, so a card
  /// showing "No direct translation found" for the same language is misleading.
  final String dictLang;

  @override
  ConsumerState<PosSectionWidget> createState() => _PosSectionWidgetState();
}

class _PosSectionWidgetState extends ConsumerState<PosSectionWidget> {
  /// Index of the currently selected [SenseGroup].
  int _selectedGroupIndex = 0;

  /// Whether the sense label (gloss banner) is expanded to its full text.
  bool _labelExpanded = false;

  @override
  void didUpdateWidget(PosSectionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Collapse the banner whenever the section itself is replaced.
    if (oldWidget.section != widget.section) {
      _labelExpanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;
    final PosSection section = widget.section;

    // Guard: clamp selected index in case the group list changed.
    if (_selectedGroupIndex >= section.senseGroups.length) {
      _selectedGroupIndex = 0;
    }

    final SenseGroup selected = section.senseGroups[_selectedGroupIndex];

    // Read target languages to know which LanguageCards to render.
    final List<String> targetLangs =
        ref.watch(targetLanguagesProvider).asData?.value ?? const [];

    // Only render cards for target languages whose pack is actually installed.
    // An uninstalled pack has no rows to query, so showing "No direct
    // translation found" would be misleading — the pack simply isn't there.
    final Set<String> installedCodes =
        ref.watch(packManagerProvider).asData?.value.openPackCodes.toSet() ??
        const {};

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── POS badge + IPA + gender/article ──────────────────────────────
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // POS chip/badge.
              Chip(
                label: Text(
                  section.pos,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                backgroundColor: colors.primaryContainer,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              // IPA pronunciation when available.
              // Strip any existing bracket/slash wrappers before adding canonical [].
              if (section.lemmaRow.ipa != null)
                Text(
                  '[${_sanitizeIpa(section.lemmaRow.ipa!)}]',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              // Article + gender when available.
              if (section.lemmaRow.article != null ||
                  section.lemmaRow.gender != null)
                Text(
                  _articleGenderLabel(
                    section.lemmaRow.article,
                    section.lemmaRow.gender,
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),

          // ── Sense-group chip bar (only shown when >1 group) ───────────────
          if (section.senseGroups.length > 1) ...[
            const SizedBox(height: 8),
            Semantics(
              label: 'Senses',
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (int i = 0; i < section.senseGroups.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            section.senseGroups[i].label,
                            overflow: TextOverflow.ellipsis,
                          ),
                          selected: _selectedGroupIndex == i,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                _selectedGroupIndex = i;
                                _labelExpanded = false;
                              });
                            }
                          },
                          tooltip: section.senseGroups[i].label,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // "Add this meaning" button: saves the currently selected sense
            // to the vocabulary list.  Hidden for English dictionary words
            // (English is the gloss language, not a learning target).
            if (widget.dictLang != 'en')
              Align(
                alignment: Alignment.centerLeft,
                child: AddVocabButton(
                  language: widget.dictLang,
                  headwordText: section.lemmaRow.text,
                  englishGloss: selected.englishGlossLabel,
                  senseDefinition: selected.label,
                  lemmaId: section.lemmaRow.id,
                ),
              ),
          ],

          // ── Sense label (single sense only) ──────────────────────────────
          // When there is exactly one sense group the chip bar above is hidden,
          // so we show the label once here — above all cards — instead of
          // repeating it inside every LanguageCard header.
          if (section.senseGroups.length == 1 &&
              selected.label.isNotEmpty &&
              !selected.isNoTranslation) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => setState(() => _labelExpanded = !_labelExpanded),
              child: Text(
                selected.label,
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: _labelExpanded ? null : 2,
                overflow: _labelExpanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
          ],

          // ── Language cards for the selected sense group ───────────────────
          // Skip the dict language: showing a card for the language the user
          // is already looking up would display "No direct translation found"
          // for the headword's own language, which is misleading.
          const SizedBox(height: 8),
          for (final String lang in targetLangs)
            if (lang != widget.dictLang && installedCodes.contains(lang))
              LanguageCard(
                langCode: lang,
                senseGroup: selected,
                dictLang: widget.dictLang,
              ),
        ],
      ),
    );
  }

  /// Strips leading/trailing IPA bracket or slash wrappers from [raw].
  ///
  /// Some pack entries store IPA already wrapped (e.g. "[aisatsɨ]" or "/foo/"),
  /// while others store it bare. Normalise to bare so the caller can add its
  /// own canonical square brackets once.
  String _sanitizeIpa(String raw) {
    var s = raw.trim();
    // Strip outer // or [] if the entire string is wrapped.
    if ((s.startsWith('/') && s.endsWith('/')) ||
        (s.startsWith('[') && s.endsWith(']'))) {
      s = s.substring(1, s.length - 1).trim();
    }
    return s;
  }

  /// Formats the article and gender into a compact display string.
  ///
  /// E.g. article='die', gender='f' → 'die (f)'; only article → 'die'.
  String _articleGenderLabel(String? article, String? gender) {
    if (article != null && gender != null) return '$article ($gender)';
    if (article != null) return article;
    if (gender != null) return '($gender)';
    return '';
  }
}
