/// Widget that displays translations and an example for one target language.
///
/// One [LanguageCard] appears per selected target language on the word detail
/// screen. It shows the translated word(s) with article/gender and an example
/// sentence when available. If the [SenseGroup.isNoTranslation] flag is set,
/// the card shows "No direct translation found" per CLAUDE.md §6 rule 10.
/// Speaker buttons let the user hear the translation and the example sentence.
///
/// At most [_kMaxVisibleTranslations] entries are shown by default; a
/// "Show N more" button expands the list when there are additional entries.
///
/// Architecture position: features/word_detail layer — rendered by
/// [PosSectionWidget] for each target language.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/kana_to_romaji.dart';
import '../../data/models/sense_group.dart';
import '../../data/models/translation.dart';
import '../../data/script_display_provider.dart';
import 'example_tile.dart';
import 'script_display.dart';
import 'speaker_button.dart';

/// Maximum number of translations shown before the "Show N more" expander.
///
/// Real-data entries like "passare" (IT) can produce 15+ target translations.
/// Showing 5 immediately keeps the card compact; the user can expand on demand.
const int _kMaxVisibleTranslations = 5;

/// Displays translations and an example sentence for one target language.
///
/// Extends [ConsumerStatefulWidget] to track the [_expanded] state and watch
/// [scriptDisplayProvider] for native/Latin word presentation.
class LanguageCard extends ConsumerStatefulWidget {
  /// Creates a language card.
  ///
  /// [langCode] is the BCP-47 code of the target language.
  /// [senseGroup] is the currently selected sense group.
  /// [dictLang] is the BCP-47 code of the dictionary language, used for TTS
  /// on the example sentence which is in the headword's language.
  const LanguageCard({
    super.key,
    required this.langCode,
    required this.senseGroup,
    required this.dictLang,
  });

  /// BCP-47 code of the target language shown in this card (e.g. 'de').
  final String langCode;

  /// The sense group whose translations and example are shown.
  final SenseGroup senseGroup;

  /// BCP-47 code of the dictionary language (the headword's language).
  ///
  /// The example sentence is in this language; passed to [ExampleTile] for TTS.
  final String dictLang;

  @override
  ConsumerState<LanguageCard> createState() => _LanguageCardState();
}

class _LanguageCardState extends ConsumerState<LanguageCard> {
  /// Whether all translations are shown; starts collapsed.
  bool _expanded = false;

  @override
  void didUpdateWidget(LanguageCard old) {
    super.didUpdateWidget(old);
    // Collapse when switching to a different sense group so the card stays tidy.
    if (old.senseGroup != widget.senseGroup) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;

    final List<Translation> translations =
        widget.senseGroup.translationsByLang[widget.langCode] ?? const [];

    // Use the per-language accent color for the left strip when defined;
    // fall back to primaryContainer for 'en' and any unknown language code.
    final int? accentValue = kLanguageAccentColorValues[widget.langCode];
    final Color accentStrip = accentValue != null
        ? Color(accentValue)
        : colors.primaryContainer;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: colors.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      child: Container(
        // Left-side accent band: 3dp vertical strip colored per language
        // so each card is immediately identifiable without reading the label.
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accentStrip, width: 3)),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Language label row with sense gloss on the same line.
            Row(
              children: [
                Text(
                  widget.langCode.toUpperCase(),
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                // Sense label omitted from individual cards — it is already
                // shown in the chip bar at the top of the POS section, so
                // repeating it on every card is redundant.  The language tag
                // alone identifies the card at a glance.
              ],
            ),
            const SizedBox(height: 6),

            // Translation content — or no-translation notice.
            if (widget.senseGroup.isNoTranslation || translations.isEmpty)
              Text(
                'No direct translation found',
                style: textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: colors.onSurfaceVariant,
                ),
                semanticsLabel: 'No direct translation found',
              )
            else
              _buildTranslations(context, translations),

            // Example sentence with its translation in this card's language.
            // ExampleTile looks up translationsByLang[langCode]; hidden when
            // the example itself is absent.
            if (widget.senseGroup.example != null) ...[
              const SizedBox(height: 8),
              ExampleTile(
                sentence: widget.senseGroup.example!,
                langCode: widget.langCode,
                dictLang: widget.dictLang,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Builds translation rows, capped at [_kMaxVisibleTranslations] by default.
  ///
  /// Sorted by support-count descending (most-supported translation first) then
  /// by freq_rank, both handled upstream in [SenseMerger._buildGroup].
  /// A "Show N more" / "Show fewer" toggle appears when there are more entries.
  Widget _buildTranslations(
    BuildContext context,
    List<Translation> translations,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    final bool hasMore = translations.length > _kMaxVisibleTranslations;
    final List<Translation> visible = hasMore && !_expanded
        ? translations.take(_kMaxVisibleTranslations).toList()
        : translations;
    final int hiddenCount = translations.length - visible.length;

    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final Translation t in visible)
          _buildTranslationRow(context, t, textTheme, colors, displayMode),

        // Expander row: "Show N more" or "Show fewer".
        if (hasMore)
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: colors.secondary,
            ),
            child: Text(
              _expanded ? 'Show fewer' : 'Show $hiddenCount more',
              style: textTheme.labelSmall,
            ),
          ),
      ],
    );
  }

  /// Builds a translation row with an optional pack-provided Latin subtitle.
  Widget _buildTranslationRow(
    BuildContext context,
    Translation t,
    TextTheme textTheme,
    ColorScheme colors,
    String displayMode,
  ) {
    final String nativeText = t.article != null
        ? '${t.article} ${t.lemmaText}'
        : t.lemmaText;
    final String? latinText =
        t.romaji ??
        (widget.langCode == 'ja' && t.reading != null
            ? kanaToRomaji(t.reading!)
            : null);
    final String displayText = scriptDisplayText(
      nativeText: nativeText,
      latinText: latinText,
      displayMode: displayMode,
    );
    final String? readingSubtitle = scriptDisplaySubtitle(
      nativeText: nativeText,
      latinText: latinText,
      displayMode: displayMode,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayText,
                style: textTheme.titleMedium,
                semanticsLabel: 'Translation: ${t.lemmaText}',
              ),
              if (readingSubtitle != null && readingSubtitle.isNotEmpty)
                Text(
                  readingSubtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        SpeakerButton(
          // TTS speaks the kana reading for Japanese (better than kanji).
          text: (widget.langCode == 'ja' && t.reading != null)
              ? t.reading!
              : t.lemmaText,
          langCode: widget.langCode,
          semanticsLabel: 'Speak ${t.lemmaText}',
        ),
      ],
    );
  }
}
