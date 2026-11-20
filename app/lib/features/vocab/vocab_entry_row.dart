/// List tile widget for one vocabulary entry on the Vocabulary screen.
///
/// Displays the headword, English gloss, and a speaker button.  Tapping the
/// tile navigates to the word detail screen for the saved headword.
///
/// Architecture position: features/vocab layer — rendered by [VocabScreen].
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/user_database.dart';
import '../../l10n/app_localizations.dart';
import '../word_detail/speaker_button.dart';
import '../word_detail/word_detail_args.dart';

/// One row in the vocabulary list.
///
/// [entry] provides all display data.  The tile uses [pushNamed] so the user
/// can return to the vocabulary list with the Back button.
class VocabEntryRow extends StatelessWidget {
  /// Creates a vocabulary entry row.
  const VocabEntryRow({super.key, required this.entry});

  /// The vocabulary entry to display.
  final VocabEntry entry;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    // Show the gloss only when it is non-empty (migrated favorites have '').
    final String? gloss = entry.englishGloss.isEmpty
        ? null
        : entry.englishGloss;
    final AppLocalizations l10n = AppLocalizations.of(context)!;

    return ListTile(
      leading: _LangBadge(lang: entry.language),
      title: Text(entry.headwordText, style: textTheme.bodyLarge),
      subtitle: gloss != null
          ? Text(
              gloss,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: SpeakerButton(
        text: entry.headwordText,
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
