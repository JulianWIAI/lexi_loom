/// Ranked headwords for a Most Common band in the dictionary.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/empty_view.dart';
import '../../core/router.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/models/headword.dart';
import '../../data/script_display_provider.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../word_detail/word_detail_args.dart';
import 'headword_tile.dart';

/// Displays a single 500-rank frequency band in rank order.
class FrequencyLevelScreen extends ConsumerWidget {
  /// Creates the screen for the 1-based frequency [level].
  const FrequencyLevelScreen({super.key, required this.level});

  /// The selected frequency band.
  final int level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final lang = ref.watch(dictLanguageProvider).asData?.value ?? 'en';
    final repo = ref.watch(lemmaRepositoryProvider(lang));
    final scriptMode = ref.watch(scriptDisplayProvider).asData?.value;
    final from = (level - 1) * 500 + 1;
    final to = level * 500;

    return Scaffold(
      appBar: AppBar(
        title: Text('${l10n.exploreLevelLabel(level)} · $from–$to'),
      ),
      body: repo == null
          ? EmptyView(message: l10n.errorGeneric)
          : FutureBuilder<List<Headword>>(
              future: repo.headwordsForLevel(level, limit: 0x7fffffff),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyView(message: l10n.errorGeneric);
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final words = snapshot.requireData;
                if (words.isEmpty) {
                  return EmptyView(message: l10n.browseNoWords);
                }
                return ListView.builder(
                  itemCount: words.length,
                  itemBuilder: (context, index) {
                    final word = words[index];
                    return HeadwordTile(
                      headword: word,
                      dictLang: lang,
                      scriptDisplayMode: scriptMode,
                      onTap: () => context.pushNamed(
                        kRouteWordDetail,
                        extra: WordDetailArgs(text: word.text, dictLang: lang),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
