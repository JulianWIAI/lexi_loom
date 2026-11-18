/// A-Z browse screen for Lexi Loom.
///
/// Phase 1A: placeholder scaffold. The full implementation — letter-index
/// strip, lazy lemma list, search bar and dictionary-language selector — is
/// built in Phase 1 (see CLAUDE.md section 15).
///
/// Architecture position: features/browse layer — routed to by core/router.dart.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// Placeholder screen for the A-Z browse tab.
///
/// Shows an [AppBar] with the correct title and an empty body ready to be
/// filled with the letter-index strip and lemma list in Phase 1.
class BrowseScreen extends StatelessWidget {
  /// Creates the browse screen.
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.browseTitle)),
      body: Center(
        child: Text(
          l10n.browseTitle,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}
