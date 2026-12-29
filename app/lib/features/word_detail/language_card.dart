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

/// Language codes whose pack stores a Latin romanization in the [romaji] column
/// and whose native script benefits from the Native / Latin / Both display toggle.
///
/// Vietnamese is excluded: its display text is already Latin and its [romaji]
/// column is a diacritic-free search form, not a user-visible romanization.
const Set<String> _kNonLatinScriptLangs = {'ja', 'zh', 'ko', 'ru', 'ar'};

// ── Japanese display helpers ──────────────────────────────────────────────────

/// Returns the primary text to display for a Japanese word based on [displayMode].
///
/// [text] is the kanji form, [reading] is the kana reading, [romaji] is the
/// romanized reading. Any field may be null when the data is not available;
/// the function falls back through the available fields so it always returns
/// a non-empty string when at least one field is present.
///
/// Used by [LanguageCard] and the word detail headword widget for Japanese entries.
String japaneseDisplayText({
  required String? text,
  required String? reading,
  required String? romaji,
  required String displayMode,
}) {
  return switch (displayMode) {
    kJapaneseDisplayRomaji => romaji ?? reading ?? text ?? '',
    kJapaneseDisplayKanaKanji => text ?? reading ?? '',
    // kana_romaji is the default: show kana reading as the primary line.
    _ => reading ?? romaji ?? text ?? '',
  };
}

/// Returns the subtitle (second line) for a Japanese word, or null when the
/// selected [displayMode] uses only a single line.
///
/// [text] is the kanji form, [reading] is the kana reading, [romaji] is the
/// romanized reading.
String? japaneseDisplaySubtitle({
  required String? text,
  required String? reading,
  required String? romaji,
  required String displayMode,
}) {
  return switch (displayMode) {
    // kana_romaji: primary = kana, subtitle = romaji.
    kJapaneseDisplayKanaRomaji => romaji,
    // kana_kanji: primary = kanji, subtitle = kana reading.
    kJapaneseDisplayKanaKanji => reading,
    // romaji-only: no subtitle.
    _ => null,
  };
}

/// Displays translations and an example sentence for one target language.
///
/// Extends [ConsumerStatefulWidget] to track the [_expanded] state and to
/// watch [scriptDisplayProvider] for the Native / Latin / Both display mode.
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
          border: Border(
            left: BorderSide(color: accentStrip, width: 3),
          ),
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

    // Shared Native / Latin / Both mode — applies to every non-Latin-script card.
    final String scriptMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final Translation t in visible)
          _buildTranslationRow(context, t, textTheme, colors, scriptMode),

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

  /// Builds a single translation row.
  ///
  /// For Japanese, the three-way kana/kanji/romaji logic is preserved via the
  /// [japaneseDisplayText] helpers, with [scriptMode] mapped to the equivalent
  /// Japanese display constant (Native→kana+kanji, Latin→romaji, Both→kana+romaji).
  /// For other non-Latin-script languages (Russian, Korean, Chinese, Arabic) the
  /// pack-stored [Translation.romaji] value is used as the Latin form and the
  /// shared [scriptDisplayText] / [scriptDisplaySubtitle] helpers apply.
  /// Latin-script languages always show article + lemma text with no subtitle.
  Widget _buildTranslationRow(
    BuildContext context,
    Translation t,
    TextTheme textTheme,
    ColorScheme colors,
    String scriptMode,
  ) {
    final String displayText;
    final String? readingSubtitle;

    if (widget.langCode == 'ja') {
      // Map the unified Native/Latin/Both mode to the Japanese 3-way display.
      final String jaMode = switch (scriptMode) {
        kScriptDisplayLatin => kJapaneseDisplayRomaji,
        kScriptDisplayNative => kJapaneseDisplayKanaKanji,
        _ => kJapaneseDisplayKanaRomaji, // Both is the default
      };
      // Compute romaji from kana (pack may not store it on the translation row).
      final String? kana = t.reading;
      final String romaji = kana != null ? kanaToRomaji(kana) : '';
      displayText = japaneseDisplayText(
        text: t.lemmaText,
        reading: kana,
        romaji: romaji.isNotEmpty ? romaji : null,
        displayMode: jaMode,
      );
      readingSubtitle = japaneseDisplaySubtitle(
        text: t.lemmaText,
        reading: kana,
        romaji: romaji.isNotEmpty ? romaji : null,
        displayMode: jaMode,
      );
    } else if (_kNonLatinScriptLangs.contains(widget.langCode)) {
      // Non-Latin-script language with pack-stored Latin romanization.
      final String base = scriptDisplayText(
        nativeText: t.lemmaText,
        latinText: t.romaji,
        displayMode: scriptMode,
      );
      // Article/gender prefix only shown in Native/Both modes (not Latin-only).
      displayText = (t.article != null && scriptMode != kScriptDisplayLatin)
          ? '${t.article} $base'
          : base;
      readingSubtitle = scriptDisplaySubtitle(
        nativeText: t.lemmaText,
        latinText: t.romaji,
        displayMode: scriptMode,
      );
    } else {
      // Latin-script language: show article + lemma text, no romanization.
      displayText =
          t.article != null ? '${t.article} ${t.lemmaText}' : t.lemmaText;
      readingSubtitle = null;
    }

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
