/// Categories screen for Lexi Loom.
///
/// Phase 1A: placeholder scaffold. The full implementation — category grid,
/// then lemma list for the chosen category — is built in Phase 2
/// (see CLAUDE.md section 15).
///
/// Architecture position: features/categories layer — routed to by core/router.dart.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder screen for the Categories tab.
///
/// Shows an [AppBar] with the correct title and an empty body ready to be
/// filled with the category grid in Phase 2.
class CategoriesScreen extends StatelessWidget {
  /// Creates the categories screen.
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.categoriesTitle)),
      body: Center(
        child: Text(
          l10n.categoriesTitle,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}
