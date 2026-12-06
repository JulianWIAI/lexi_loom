/// Explore tab — the default landing screen of the Dictionary section.
///
/// Shows:
///   1. [ExploreHeader] — Word of the Day, progress ring, Surprise me.
///   2. Most Common shelf — six Level chips (Level 1–6, 500 words each).
///   3. By Category shelf — horizontal chip row with all categories.
///   4. Recently Viewed shelf — the last few headwords the user opened.
///   5. Saved shelf — the most recently saved vocabulary words.
///
/// Each shelf has a "See all" button that navigates to the corresponding
/// full screen: A-Z browse (levels), Categories, History, or Vocabulary.
///
/// Architecture position: features/browse layer — routed to by [kRouteExplore].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/models/category_info.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_typography.dart';
import '../categories/category_detail_args.dart';
import '../word_detail/word_detail_args.dart';
import 'explore_header.dart';
import 'shelf_providers.dart';

/// Number of level bands on the Most Common shelf.
const int _kLevelCount = 6;

/// Explore screen: hero header + four content shelves.
class ExploreScreen extends ConsumerWidget {
  /// Creates the explore screen.
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final dictLangAsync = ref.watch(dictLanguageProvider);
    final String dictLang = dictLangAsync.asData?.value ?? 'en';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // ── Hero header ─────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: ExploreHeader(dictLang: dictLang),
            ),

            // ── Most Common shelf ───────────────────────────────────────────
            SliverToBoxAdapter(
              child: _ShelfSection(
                title: l10n.exploreShelfMostCommon,
                onSeeAll: () => context.goNamed(kRouteBrowse),
                seeAllLabel: l10n.exploreSeeAll,
                child: _LevelChipsRow(dictLang: dictLang, l10n: l10n),
              ),
            ),

            // ── By Category shelf ───────────────────────────────────────────
            SliverToBoxAdapter(
              child: _ShelfSection(
                title: l10n.exploreShelfCategories,
                onSeeAll: () => context.goNamed(kRouteCategories),
                seeAllLabel: l10n.exploreSeeAll,
                child: _CategoriesRow(dictLang: dictLang),
              ),
            ),

            // ── Recently Viewed shelf ───────────────────────────────────────
            SliverToBoxAdapter(
              child: _ShelfSection(
                title: l10n.exploreShelfRecent,
                onSeeAll: () => context.goNamed(kRouteHistory),
                seeAllLabel: l10n.exploreSeeAll,
                child: _WordChipsRow(
                  words: ref
                          .watch(
                            recentlyViewedShelfProvider(
                              RecentlyViewedShelfArgs(dictLang: dictLang),
                            ),
                          )
                          .asData
                          ?.value ??
                      const [],
                  dictLang: dictLang,
                  emptyMessage: l10n.exploreShelfRecentEmpty,
                ),
              ),
            ),

            // ── Saved shelf ─────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _ShelfSection(
                title: l10n.exploreShelfSaved,
                onSeeAll: () => context.goNamed(kRouteVocab),
                seeAllLabel: l10n.exploreSeeAll,
                child: _WordChipsRow(
                  words: ref
                          .watch(
                            savedShelfProvider(
                              SavedShelfArgs(dictLang: dictLang),
                            ),
                          )
                          .asData
                          ?.value ??
                      const [],
                  dictLang: dictLang,
                  emptyMessage: l10n.exploreShelfSavedEmpty,
                ),
              ),
            ),

            // Bottom padding for navigation bar.
            const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          ],
        ),
      ),
    );
  }
}

// ── Section wrapper ───────────────────────────────────────────────────────────

/// Card-shaped shelf section with a title row and a "See all" button.
class _ShelfSection extends StatelessWidget {
  const _ShelfSection({
    required this.title,
    required this.seeAllLabel,
    required this.onSeeAll,
    required this.child,
  });

  final String title;
  final String seeAllLabel;
  final VoidCallback onSeeAll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Section header row ────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onSeeAll,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      seeAllLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

// ── Level chips row ───────────────────────────────────────────────────────────

/// Horizontal row of six Level chips, one per 500-word frequency band.
///
/// Tapping a chip navigates to the A-Z browse screen, which the user can then
/// filter by that level (future work: direct level filter on browse).
class _LevelChipsRow extends ConsumerWidget {
  const _LevelChipsRow({required this.dictLang, required this.l10n});

  final String dictLang;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int level = 1; level <= _kLevelCount; level++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _LevelChip(
                level: level,
                dictLang: dictLang,
                l10n: l10n,
                accentColor: _levelColor(level, colors),
              ),
            ),
        ],
      ),
    );
  }

  /// Returns a distinct accent color per level using the theme's tonal palette.
  Color _levelColor(int level, ColorScheme colors) {
    // Levels progress warm→cool to give a natural easy→hard gradient.
    return switch (level) {
      1 => colors.tertiary,
      2 => colors.tertiary.withAlpha(220),
      3 => colors.secondary,
      4 => colors.secondary.withAlpha(220),
      5 => colors.primary,
      6 => colors.primary.withAlpha(220),
      _ => colors.primary,
    };
  }
}

/// A single tappable level chip showing the level number and word count hint.
class _LevelChip extends ConsumerWidget {
  const _LevelChip({
    required this.level,
    required this.dictLang,
    required this.l10n,
    required this.accentColor,
  });

  final int level;
  final String dictLang;
  final AppLocalizations l10n;
  final Color accentColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;

    // Load a few preview words to show inside the chip as a subtitle.
    final preview = ref
        .watch(
          levelHeadwordsProvider(
            LevelShelfArgs(level: level, dictLang: dictLang),
          ),
        )
        .asData
        ?.value;

    // Rank range label: "1–500", "501–1000", etc.
    final int rankFrom = (level - 1) * 500 + 1;
    final int rankTo = level * 500;

    return InkWell(
      onTap: () => context.goNamed(kRouteBrowse),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 110,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: accentColor.withAlpha(28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withAlpha(80)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Level label
            Text(
              l10n.exploreLevelLabel(level),
              style: textTheme.labelMedium?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '$rankFrom–$rankTo',
              style: textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (preview != null && preview.isNotEmpty) ...[
              const SizedBox(height: 4),
              // Show up to 2 sample words from this level.
              Text(
                preview.take(2).map((h) => h.text).join(', '),
                style: textTheme.labelSmall?.copyWith(
                  fontFamily: kFraunces,
                  color: colors.onSurface,
                  height: 1.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Category chips row ────────────────────────────────────────────────────────

/// Horizontally scrolling row of category action chips.
///
/// Each chip navigates to [CategoryDetailScreen] for that category.
class _CategoriesRow extends ConsumerWidget {
  const _CategoriesRow({required this.dictLang});

  final String dictLang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Derive UI language from the nearest AppLocalizations locale.
    final String uiLang =
        Localizations.localeOf(context).languageCode;

    final categories = ref
        .watch(
          categoriesShelfProvider(
            CategoriesShelfArgs(dictLang: dictLang, uiLang: uiLang),
          ),
        )
        .asData
        ?.value;

    if (categories == null) {
      return const SizedBox(
        height: 32,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final CategoryInfo cat in categories.take(kShelfPreviewLimit))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(cat.name),
                avatar: _buildCategoryIcon(cat.icon, context),
                onPressed: () => context.pushNamed(
                  kRouteCategoryDetail,
                  extra: CategoryDetailArgs(
                    categoryId: cat.id,
                    categoryName: cat.name,
                    dictLang: dictLang,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }

  /// Attempts to convert the icon key string into a Material icon.
  ///
  /// Falls back to [Icons.label_outlined] when the key is unrecognised.
  Widget _buildCategoryIcon(String iconKey, BuildContext context) {
    final IconData icon = switch (iconKey) {
      'restaurant' => Icons.restaurant,
      'family_restroom' || 'people' => Icons.people_outlined,
      'accessibility_new' || 'body' => Icons.accessibility_new,
      'flight' || 'travel' => Icons.flight_outlined,
      'schedule' || 'time' => Icons.schedule_outlined,
      'tag' || 'numbers' => Icons.tag,
      'palette' || 'colors' => Icons.palette_outlined,
      'pets' || 'animals' => Icons.pets_outlined,
      'home' => Icons.home_outlined,
      'work' => Icons.work_outline,
      'favorite' || 'health' => Icons.favorite_outline,
      'eco' || 'nature' => Icons.eco_outlined,
      'checkroom' || 'clothing' => Icons.checkroom_outlined,
      'sentiment_satisfied' || 'emotions' => Icons.sentiment_satisfied_outlined,
      _ => Icons.label_outlined,
    };
    return Icon(icon, size: 16);
  }
}

// ── Word chips row ────────────────────────────────────────────────────────────

/// Horizontally scrolling row of word chips for Recently Viewed or Saved.
///
/// Each chip navigates to [WordDetailScreen] for that headword.
class _WordChipsRow extends StatelessWidget {
  const _WordChipsRow({
    required this.words,
    required this.dictLang,
    required this.emptyMessage,
  });

  final List<String> words;
  final String dictLang;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (words.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          emptyMessage,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final String word in words)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(
                  word,
                  style: const TextStyle(fontFamily: kFraunces),
                ),
                onPressed: () => context.pushNamed(
                  kRouteWordDetail,
                  extra: WordDetailArgs(text: word, dictLang: dictLang),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
    );
  }
}
