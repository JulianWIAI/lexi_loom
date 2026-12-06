/// About & Legal screen for Lexi Loom.
///
/// Shows the app version, required data-source attributions (Wiktionary and
/// Tatoeba), a privacy statement, and a button that opens Flutter's built-in
/// [LicensePage] listing all open-source packages used by the app.
///
/// Architecture position: features/settings layer — pushed from [SettingsScreen].
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../l10n/app_localizations.dart';

/// About & Legal screen.
class AboutScreen extends StatelessWidget {
  /// Creates the about screen.
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // ── App identity ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Column(
              children: [
                // Logo
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    kLogoPath,
                    width: 80,
                    height: 80,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.translate,
                        size: 40,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(kAppName, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  l10n.aboutVersion(kAppVersion),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          const Divider(indent: 16, endIndent: 16),

          // ── Data sources / attributions ──────────────────────────────────
          _SectionHeader(label: l10n.aboutDataSources, theme: theme),

          // Wiktionary
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(l10n.aboutWiktionaryLabel),
            subtitle: Text(l10n.aboutWiktionaryDetail),
          ),

          // Tatoeba
          ListTile(
            leading: const Icon(Icons.format_quote_outlined),
            title: Text(l10n.aboutTatoebaLabel),
            subtitle: Text(l10n.aboutTatoebaDetail),
          ),

          // FrequencyWords — used for vocabulary frequency rankings in the packs
          ListTile(
            leading: const Icon(Icons.bar_chart_outlined),
            title: Text(l10n.aboutFrequencyLabel),
            subtitle: Text(l10n.aboutFrequencyDetail),
          ),

          const Divider(indent: 16, endIndent: 16),

          // ── Privacy ──────────────────────────────────────────────────────
          _SectionHeader(label: l10n.aboutPrivacy, theme: theme),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              l10n.aboutPrivacyDetail,
              style: theme.textTheme.bodyMedium,
            ),
          ),

          const Divider(indent: 16, endIndent: 16),

          // ── Open-source licenses ─────────────────────────────────────────
          ListTile(
            leading: const Icon(Icons.gavel_outlined),
            title: Text(l10n.aboutLicenses),
            subtitle: Text(l10n.aboutLicensesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: kAppName,
              applicationVersion: kAppVersion,
              applicationIcon: Padding(
                padding: const EdgeInsets.all(8),
                child: Image.asset(
                  kLogoPath,
                  width: 48,
                  height: 48,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.translate, size: 48),
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Private helper ────────────────────────────────────────────────────────────

/// A colored label that visually groups related tiles.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.theme});

  final String label;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      label,
      style: theme.textTheme.labelLarge?.copyWith(
        color: theme.colorScheme.primary,
        letterSpacing: 0.5,
      ),
    ),
  );
}
