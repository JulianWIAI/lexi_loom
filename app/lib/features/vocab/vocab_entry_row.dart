/// List tile widget for one vocabulary entry on the Vocabulary screen.
///
/// Displays the headword, English gloss, and a speaker button.  Tapping the
/// tile navigates to the word detail screen for the saved headword.
///
/// Architecture position: features/vocab layer — rendered by [VocabScreen].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/kana_to_romaji.dart';
import '../../core/router.dart';
import '../../data/headword_romanization_provider.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/script_display_provider.dart';
import '../../data/user_database.dart';
import '../../data/word_display_provider.dart';
import '../../l10n/app_localizations.dart';
import '../history/recall_time_label.dart';
import '../word_detail/script_display.dart';
import '../word_detail/speaker_button.dart';
import '../word_detail/word_detail_args.dart';
import '../word_detail/word_meaning.dart';

/// One row in the vocabulary list.
///
/// [entry] provides all display data.  The tile uses [pushNamed] so the user
/// can return to the vocabulary list with the Back button.
class VocabEntryRow extends ConsumerWidget {
  /// Creates a vocabulary entry row.
  const VocabEntryRow({super.key, required this.entry});

  /// The vocabulary entry to display.
  final VocabEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String wordDisplayMode =
        ref.watch(wordDisplayProvider).asData?.value ?? kWordDisplayDefault;
    final WordMeaning meaning = resolveWordMeaning(
      translation: entry.englishGloss,
      definition: entry.senseDefinition,
      mode: wordDisplayMode,
    );
    final String? gloss = meaning.primary;
    final String? definition = meaning.secondary;
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    final String? reading =
        entry.reading ??
        (entry.language == 'ja'
            ? ref
                  .watch(
                    headwordReadingProvider((
                      text: entry.headwordText,
                      langCode: entry.language,
                    )),
                  )
                  .asData
                  ?.value
            : null);
    final String? latinText =
        entry.romanization ??
        ref
            .watch(
              headwordRomanizationProvider((
                text: entry.headwordText,
                langCode: entry.language,
              )),
            )
            .asData
            ?.value ??
        (reading != null ? kanaToRomaji(reading) : null);
    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final String displayText = scriptDisplayText(
      nativeText: entry.headwordText,
      latinText: latinText,
      displayMode: displayMode,
    );
    final String? latinSubtitle = scriptDisplaySubtitle(
      nativeText: entry.headwordText,
      latinText: latinText,
      displayMode: displayMode,
    );

    // Build a multi-line subtitle: Latin reading, English headwords,
    // and sense definition.  Show only when there is content to display.
    final DateTime? reviewTime = entry.lastReviewedAt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(entry.lastReviewedAt!);
    final Widget subtitle = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (latinSubtitle != null)
          Text(
            latinSubtitle,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (gloss != null)
          Text(
            gloss,
            style: textTheme.bodySmall?.copyWith(color: colors.onSurface),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (definition != null)
          Text(
            definition,
            style: textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        Text(
          reviewTime == null
              ? l10n.recallSaved(recallTimeLabel(l10n, entry.addedAt))
              : l10n.recallReviewed(recallTimeLabel(l10n, reviewTime)),
          style: textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return ListTile(
      leading: _LangBadge(lang: entry.language),
      title: Text(displayText, style: textTheme.bodyLarge),
      subtitle: subtitle,
      trailing: SpeakerButton(
        // TTS speaks kana for Japanese (avoids misreadings of kanji).
        text: entry.language == 'ja'
            ? (entry.reading ??
                  ref
                      .read(
                        headwordReadingProvider((
                          text: entry.headwordText,
                          langCode: 'ja',
                        )),
                      )
                      .asData
                      ?.value ??
                  entry.headwordText)
            : entry.headwordText,
        langCode: entry.language,
        semanticsLabel: l10n.vocabAddButton,
      ),
      onTap: () => context.pushNamed(
        kRouteWordDetail,
        extra: WordDetailArgs(
          text: entry.headwordText,
          dictLang: entry.language,
        ),
      ),
    );
  }
}

/// Small circular language badge shown as the leading widget.
class _LangBadge extends StatelessWidget {
  const _LangBadge({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return CircleAvatar(
      radius: 16,
      backgroundColor: theme.colorScheme.secondaryContainer,
      child: Text(
        lang.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
