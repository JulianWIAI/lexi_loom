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

import '../../core/constants.dart';
import '../../core/empty_view.dart';
import '../../core/error_view.dart';
import '../../core/kana_to_romaji.dart';
import '../../data/models/lemma_row.dart';
import '../../data/models/sense_group.dart';
import '../../data/models/word_detail.dart';
import '../../data/script_display_provider.dart';
import '../../data/user_database.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../compare/compare_entry.dart';
import '../compare/compare_tray_notifier.dart';
import '../vocab/add_to_list_sheet.dart';
import '../vocab/add_vocab_button.dart';
import 'pos_section_widget.dart';
import 'related_words_section.dart';
import 'script_display.dart';
import 'speaker_button.dart';
import 'word_breadcrumb.dart';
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
        body: ErrorView(
          message: AppLocalizations.of(context)!
              .wordDetailCouldNotLoad(args.text),
          detail: error is StateError
              ? AppLocalizations.of(context)!.wordDetailPackUnavailable
              : error.toString(),
          action: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context)!.errorGoBack),
          ),
        ),
      ),
      AsyncData(:final value) => _WordDetailScaffold(args: args, detail: value),
    };
  }
}

/// Scaffold rendered once the [WordDetail] data has loaded successfully.
///
/// Records the headword in the history table on first build (via
/// [addPostFrameCallback] so the DB write does not block the frame).
class _WordDetailScaffold extends ConsumerStatefulWidget {
  const _WordDetailScaffold({required this.args, required this.detail});

  final WordDetailArgs args;
  final WordDetail detail;

  @override
  ConsumerState<_WordDetailScaffold> createState() =>
      _WordDetailScaffoldState();
}

class _WordDetailScaffoldState extends ConsumerState<_WordDetailScaffold> {
  @override
  void initState() {
    super.initState();
    // Record this visit once the first frame has rendered, so the DB write
    // does not delay the UI.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(historyRepositoryProvider)
          .record(widget.detail.text, widget.detail.dictLang);
    });
  }

  @override
  Widget build(BuildContext context) {
    final CompareTrayState tray = ref.watch(compareTrayProvider);
    final bool inTray = tray.contains(
      widget.detail.text,
      widget.detail.dictLang,
    );

    // English gloss for the add-to-vocab button: use the first sense group's
    // englishGlossLabel (English headword(s) if available, else the concept
    // description).  The per-sense button inside PosSectionWidget can override
    // this for a specific sense.
    final SenseGroup? firstGroup =
        widget.detail.posSections.isNotEmpty &&
            widget.detail.posSections.first.senseGroups.isNotEmpty
        ? widget.detail.posSections.first.senseGroups.first
        : null;
    final String firstGloss = firstGroup?.englishGlossLabel ?? '';
    final String? firstSenseDefinition = firstGroup?.label;

    // Prefer the pack romanization; Japanese can fall back to its kana reading.
    final LemmaRow? primaryLemma = widget.detail.posSections.isNotEmpty
        ? widget.detail.posSections.first.lemmaRow
        : null;
    final String? jaReading = primaryLemma?.reading;
    final String? latinReading =
        primaryLemma?.romaji ??
        (widget.detail.dictLang == 'ja' && jaReading != null
            ? kanaToRomaji(jaReading)
            : null);
    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final Widget appBarTitle;
    if (latinReading != null) {
      final String primary = scriptDisplayText(
        nativeText: widget.detail.text,
        latinText: latinReading,
        displayMode: displayMode,
      );
      final String? subtitle = scriptDisplaySubtitle(
        nativeText: widget.detail.text,
        latinText: latinReading,
        displayMode: displayMode,
      );
      appBarTitle = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            primary,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontFamily: 'Fraunces', fontWeight: FontWeight.w700),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      );
    } else {
      appBarTitle = Text(
        widget.detail.text,
        style: Theme.of(context).textTheme.headlineMedium
            ?.copyWith(fontFamily: 'Fraunces', fontWeight: FontWeight.w700),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: appBarTitle,
        actions: [
          // Add-to-vocabulary button — only shown for non-English headwords.
          // English is the pivot/gloss language; saving English words to the
          // vocabulary list is not useful for a language learner.
          if (widget.detail.dictLang != 'en')
            AddVocabButton(
              language: widget.detail.dictLang,
              headwordText: widget.detail.text,
              englishGloss: firstGloss,
              senseDefinition: firstSenseDefinition,
              lemmaId: widget.detail.posSections.isNotEmpty
                  ? widget.detail.posSections.first.lemmaRow.id
                  : null,
            ),
          // Speaker button for the headword in its dictionary language.
          SpeakerButton(
            text: widget.detail.text,
            langCode: widget.detail.dictLang,
            semanticsLabel: 'Speak headword',
          ),
          // "More" overflow menu: compare and add-to-list actions that are used
          // less frequently go here to keep the AppBar uncluttered.
          PopupMenuButton<_WordDetailMenuAction>(
            tooltip: 'More options',
            onSelected: (action) => _handleMenuAction(action, ref, context),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: inTray
                    ? _WordDetailMenuAction.removeFromCompare
                    : _WordDetailMenuAction.addToCompare,
                enabled: !tray.isFull || inTray,
                child: Row(
                  children: [
                    Icon(
                      inTray ? Icons.compare_arrows : Icons.add_chart_outlined,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      inTray
                          ? 'Remove from compare'
                          : tray.isFull
                          ? 'Compare tray full'
                          : 'Add to compare',
                    ),
                  ],
                ),
              ),
              if (widget.detail.dictLang != 'en')
                const PopupMenuItem(
                  value: _WordDetailMenuAction.addToList,
                  child: Row(
                    children: [
                      Icon(Icons.playlist_add_outlined),
                      SizedBox(width: 12),
                      Text('Add to list'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: widget.detail.posSections.isEmpty
          ? EmptyView(
              icon: Icons.search_off,
              message: AppLocalizations.of(context)!
                  .wordDetailNotFound(widget.detail.text),
            )
          : _WordDetailBody(args: widget.args, detail: widget.detail),
    );
  }

  /// Dispatches [PopupMenuButton] selection from the AppBar overflow menu.
  Future<void> _handleMenuAction(
    _WordDetailMenuAction action,
    WidgetRef ref,
    BuildContext context,
  ) async {
    switch (action) {
      case _WordDetailMenuAction.addToCompare:
        ref
            .read(compareTrayProvider.notifier)
            .add(
              CompareEntry(
                text: widget.detail.text,
                dictLang: widget.detail.dictLang,
              ),
            );
      case _WordDetailMenuAction.removeFromCompare:
        ref
            .read(compareTrayProvider.notifier)
            .remove(
              CompareEntry(
                text: widget.detail.text,
                dictLang: widget.detail.dictLang,
              ),
            );
      case _WordDetailMenuAction.addToList:
        final String gloss =
            widget.detail.posSections.isNotEmpty &&
                widget.detail.posSections.first.senseGroups.isNotEmpty
            ? (widget
                  .detail
                  .posSections
                  .first
                  .senseGroups
                  .first
                  .englishGlossLabel)
            : '';
        await _openAddToListSheet(
          context,
          ref,
          language: widget.detail.dictLang,
          headwordText: widget.detail.text,
          englishGloss: gloss,
        );
    }
  }
}

/// Actions available in the word detail AppBar overflow menu.
enum _WordDetailMenuAction {
  /// Add this word to the compare tray.
  addToCompare,

  /// Remove this word from the compare tray.
  removeFromCompare,

  /// Open the add-to-list sheet for this word.
  addToList,
}

/// Scrollable body listing all [PosSection]s for the headword.
///
/// When a headword has more than one POS section (e.g. noun + verb "bank"),
/// a labeled divider is inserted between sections so the user can see at a
/// glance that the second set of language cards belongs to a different part
/// of speech — not a duplicate of the first.
///
/// [args] carries the full route args including the breadcrumb [trail], which
/// is forwarded to [WordBreadcrumb] and [RelatedWordsSection].
class _WordDetailBody extends StatelessWidget {
  const _WordDetailBody({required this.args, required this.detail});

  final WordDetailArgs args;
  final WordDetail detail;

  @override
  Widget build(BuildContext context) {
    final bool multiSection = detail.posSections.length > 1;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Breadcrumb trail — only visible when the user arrived via a
          // related-word link (trail is non-empty).
          WordBreadcrumb(trail: args.trail),
          for (int i = 0; i < detail.posSections.length; i++) ...[
            // Between sections in a multi-POS word: labeled divider so the
            // second "DE / ES / IT" group is clearly attributed to its POS.
            if (multiSection && i > 0)
              _PosSectionDivider(pos: detail.posSections[i].pos),
            PosSectionWidget(
              section: detail.posSections[i],
              dictLang: detail.dictLang,
            ),
            if (i < detail.posSections.length - 1) const Divider(),
          ],
          // Related words section — hidden automatically when the list is empty.
          RelatedWordsSection(args: args),
        ],
      ),
    );
  }
}

/// Ensures [headwordText] is in the vocabulary then opens [AddToListSheet].
///
/// Shared by [_AddToListButton] (AppBar icon) and [_handleMenuAction]
/// (overflow menu) so the two entry points have identical behaviour.
Future<void> _openAddToListSheet(
  BuildContext context,
  WidgetRef ref, {
  required String language,
  required String headwordText,
  required String englishGloss,
}) async {
  final vocabRepo = ref.read(vocabRepositoryProvider);
  List<VocabEntry> entries = await vocabRepo.findByWord(language, headwordText);
  if (entries.isEmpty) {
    // Auto-add so the sheet always has an entry to assign to lists.
    await vocabRepo.add(
      language: language,
      headwordText: headwordText,
      englishGloss: englishGloss,
    );
    entries = await vocabRepo.findByWord(language, headwordText);
  }
  if (entries.isEmpty || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddToListSheet(
      entryIds: entries.map((e) => e.id).toList(),
      language: language,
    ),
  );
}

/// Horizontal rule with a POS label in the center, shown between POS sections
/// when a headword has multiple parts of speech.
class _PosSectionDivider extends StatelessWidget {
  const _PosSectionDivider({required this.pos});

  /// Part-of-speech label (e.g. 'verb', 'noun').
  final String pos;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              pos,
              style: textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}
