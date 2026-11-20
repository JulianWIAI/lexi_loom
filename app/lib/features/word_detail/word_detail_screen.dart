/// Word detail screen for Lexi Loom.
///
/// Displays all POS sections for a headword: POS badge, IPA, gender/article,
/// sense-group chip bar, and translation cards per target language. Navigated
/// to from [BrowseScreen] by tapping a [HeadwordTile].
///
/// Architecture position: features/word_detail layer — routed to by
/// [kRouteWordDetail] in core/router.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/word_detail.dart';
import '../compare/compare_entry.dart';
import '../compare/compare_tray_notifier.dart';
import 'pos_section_widget.dart';
import 'speaker_button.dart';
import 'word_detail_args.dart';
import 'word_detail_providers.dart';

/// Screen that shows the full dictionary entry for one headword.
///
/// [args] carries the headword text and dictionary language from the route.
class WordDetailScreen extends ConsumerWidget {
  /// Creates the word detail screen.
  const WordDetailScreen({super.key, required this.args});

  /// Route arguments specifying which word and language to show.
  final WordDetailArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<WordDetail> detailAsync = ref.watch(
      wordDetailProvider(args),
    );

    return switch (detailAsync) {
      AsyncLoading() => Scaffold(
        appBar: AppBar(title: Text(args.text)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: Text(args.text)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Could not load word: $error'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ),
      AsyncData(:final value) => _WordDetailScaffold(args: args, detail: value),
    };
  }
}

/// Scaffold rendered once the [WordDetail] data has loaded successfully.
class _WordDetailScaffold extends ConsumerWidget {
  const _WordDetailScaffold({required this.args, required this.detail});

  final WordDetailArgs args;
  final WordDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CompareTrayState tray = ref.watch(compareTrayProvider);
    final bool inTray = tray.contains(detail.text, detail.dictLang);

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.text),
        actions: [
          // Compare button: adds this word to the compare tray.
          // Icon changes to indicate whether the word is already in the tray.
          Tooltip(
            message: inTray
                ? 'Remove from compare'
                : tray.isFull
                    ? 'Compare tray full (${tray.entries.length} words)'
                    : 'Add to compare',
            child: IconButton(
              icon: Icon(
                inTray ? Icons.compare_arrows : Icons.add_chart_outlined,
              ),
              onPressed: inTray
                  ? () => ref
                        .read(compareTrayProvider.notifier)
                        .remove(
                          CompareEntry(
                            text: detail.text,
                            dictLang: detail.dictLang,
                          ),
                        )
                  : tray.isFull
                      ? null
                      : () => ref
                            .read(compareTrayProvider.notifier)
                            .add(
                              CompareEntry(
                                text: detail.text,
                                dictLang: detail.dictLang,
                              ),
                            ),
            ),
          ),
          // Speaker button for the headword in its dictionary language.
          SpeakerButton(
            text: detail.text,
            langCode: detail.dictLang,
            semanticsLabel: 'Speak headword',
          ),
        ],
      ),
      body: detail.posSections.isEmpty
          ? Center(
              child: Text(
                'No entry found for "${detail.text}"',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            )
          : _WordDetailBody(detail: detail),
    );
  }
}

/// Scrollable body listing all [PosSection]s for the headword.
class _WordDetailBody extends StatelessWidget {
  const _WordDetailBody({required this.detail});

  final WordDetail detail;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final section in detail.posSections) ...[
            PosSectionWidget(section: section, dictLang: detail.dictLang),
            const Divider(),
          ],
        ],
      ),
    );
  }
}
