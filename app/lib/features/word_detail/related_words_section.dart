/// Widget for the "Related words" section at the bottom of the word detail screen.
///
/// Reads [relatedWordsProvider] for the current word and renders a row of
/// tappable [ActionChip]s, one per related headword. The section is hidden
/// entirely when the provider returns an empty list (no category links found,
/// pack not installed, or still loading).
///
/// Architecture position: features/word_detail layer — added by
/// [_WordDetailBody] in word_detail_screen.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import 'related_words_provider.dart';
import 'word_detail_args.dart';

/// Displays related headwords for [args], grouped under a section heading.
///
/// Returns [SizedBox.shrink] when the related-words list is empty so the
/// caller does not need to handle the empty case explicitly.
class RelatedWordsSection extends ConsumerWidget {
  /// Creates the related-words section.
  const RelatedWordsSection({super.key, required this.args});

  /// The word whose related words are shown; also used as the navigation
  /// source so tapping a chip stays in the same dictionary language.
  final WordDetailArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(relatedWordsProvider(args)).asData?.value;

    // Hide the section while loading, on error, or when there are no results.
    if (related == null || related.isEmpty) return const SizedBox.shrink();

    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: 8),
          // Section heading.
          Text(
            l10n.relatedWordsSectionTitle,
            style: textTheme.titleSmall?.copyWith(
              color: colors.onSurfaceVariant,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          // Wrapped row of tappable chips, one per related headword.
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final item in related)
                ActionChip(
                  label: Text(item.text),
                  tooltip: item.pos,
                  onPressed: () => context.pushNamed(
                    kRouteWordDetail,
                    extra: WordDetailArgs(
                      text: item.text,
                      dictLang: args.dictLang,
                      // Append the current word to the trail so the new screen
                      // can render the full breadcrumb chain.
                      trail: [
                        ...args.trail,
                        (text: args.text, dictLang: args.dictLang),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
