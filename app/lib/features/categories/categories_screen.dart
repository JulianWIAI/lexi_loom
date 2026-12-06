/// Categories screen for Lexi Loom.
///
/// Displays a grid of all categories from base.db. Each cell shows the
/// category icon and localised name. Tapping a cell navigates to
/// [CategoryDetailScreen] for that category.
///
/// Architecture position: features/categories layer — routed to by
/// [kRouteCategories] in core/router.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/category_repository_provider.dart';
import '../../data/models/category_info.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/settings_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme/category_colors.dart';
import 'category_detail_args.dart';

/// Categories tab: grid of dictionary categories backed by base.db.
class CategoriesScreen extends ConsumerWidget {
  /// Creates the categories screen.
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final String dictLang =
        ref.watch(dictLanguageProvider).asData?.value ?? 'en';
    final String uiLang = ref.watch(uiLanguageProvider).asData?.value ?? 'en';
    final repo = ref.watch(categoryRepositoryProvider(dictLang));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.categoriesTitle)),
      body: repo == null
          ? const Center(child: CircularProgressIndicator())
          : _CategoryGrid(repo: repo, uiLang: uiLang, dictLang: dictLang),
    );
  }
}

/// Grid of [CategoryInfo] cells loaded via [FutureBuilder].
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.repo,
    required this.uiLang,
    required this.dictLang,
  });

  final CategoryRepository repo;
  final String uiLang;
  final String dictLang;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CategoryInfo>>(
      future: repo.listCategories(uiLang: uiLang),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error: ${snapshot.error}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }

        final List<CategoryInfo> categories = snapshot.data ?? const [];
        if (categories.isEmpty) {
          return Center(
            child: Text(
              AppLocalizations.of(context)!.categoriesTitle,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          );
        }

        // Responsive grid: 2 columns on narrow, up to 4 on wide screens.
        final double width = MediaQuery.sizeOf(context).width;
        final int crossAxisCount = switch (width) {
          < 400 => 2,
          < 700 => 3,
          _ => 4,
        };

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.1,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            return _CategoryCell(
              category: categories[index],
              dictLang: dictLang,
            );
          },
        );
      },
    );
  }
}

/// Single cell in the category grid.
///
/// Shows the Material icon and localised name; tapping navigates to the
/// category detail screen.
class _CategoryCell extends StatelessWidget {
  const _CategoryCell({required this.category, required this.dictLang});

  final CategoryInfo category;
  final String dictLang;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Brightness brightness = theme.brightness;

    // Resolve the Material icon by name; use the accent's fallback if unknown.
    final CategoryAccent accent = CategoryAccent.of(category.key);
    final IconData iconData =
        _materialIconByName(category.icon) ?? accent.icon;
    final Color accentColor = accent.colorFor(brightness);

    return Semantics(
      label: category.name,
      button: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.pushNamed(
            kRouteCategoryDetail,
            extra: CategoryDetailArgs(
              categoryId: category.id,
              categoryName: category.name,
              dictLang: dictLang,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Category-tinted icon — text label below ensures the color is
                // never the sole means of identifying the category.
                Icon(iconData, size: 36, color: accentColor),
                const SizedBox(height: 8),
                Text(
                  category.name,
                  style: theme.textTheme.labelMedium,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Maps a category icon name string to a [IconData] constant.
  ///
  /// The icon names come from the [category] table in base.db and are set
  /// by the data pipeline. Only the icons used in the fixture data and the
  /// real base_app.db are mapped here; unmapped names return null so the
  /// caller can substitute a fallback.
  static IconData? _materialIconByName(String name) => switch (name) {
    'accessibility' => Icons.accessibility,
    'people' => Icons.people,
    'restaurant' => Icons.restaurant,
    'flight' => Icons.flight,
    'numbers' => Icons.numbers,
    'palette' => Icons.palette,
    'pets' => Icons.pets,
    'home' => Icons.home,
    'work' => Icons.work,
    'park' => Icons.park,
    'sentiment_satisfied' => Icons.sentiment_satisfied,
    'account_balance' => Icons.account_balance,
    'directions_car' => Icons.directions_car,
    'health_and_safety' => Icons.health_and_safety,
    'school' => Icons.school,
    'sports' => Icons.sports,
    'shopping_bag' => Icons.shopping_bag,
    'music_note' => Icons.music_note,
    'wb_sunny' => Icons.wb_sunny,
    'language' => Icons.language,
    _ => null,
  };
}
