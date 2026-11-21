/// Learn tab screen for Lexi Loom.
///
/// Presents three sections:
///   1. **My Vocabulary** — taps into the saved-words screen ([kRouteVocab]).
///   2. **Practice** — opens the practice-start sheet so the user can choose
///      a mode and begin a session.
///   3. **Japanese** (conditional) — a placeholder section shown only when the
///      Japanese pack is installed; it will be fleshed out in Phase 2.
///
/// Architecture position: features/learn layer — routed to by [kRouteLearn].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router.dart';
import '../../data/pack_manager_provider.dart';
import '../../data/settings_providers.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../practice/practice_start_sheet.dart';
import 'path/path_section.dart';

/// Total number of saved vocab entries (all languages, no filter).
///
/// Used to decide whether multiple-choice mode is available in
/// [PracticeStartSheet] (needs at least 4 entries for distractors).
final _totalVocabProvider = StreamProvider.autoDispose<int>((ref) {
  return ref
      .watch(vocabRepositoryProvider)
      .watchAll()
      .map((entries) => entries.length);
});

/// Learn tab: vocabulary management and practice entry points.
class LearnScreen extends ConsumerWidget {
  /// Creates the learn screen.
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);

    // Watch total vocab count so PracticeStartSheet can enable or disable
    // multiple-choice mode (requires ≥ 4 entries for distractors).
    final int vocabTotal = ref.watch(_totalVocabProvider).asData?.value ?? 0;

    // Determine whether the Japanese pack is installed so we can show the
    // Japanese section placeholder.
    final packState = ref.watch(packManagerProvider);
    final bool jaInstalled = packState.asData?.value.packFor('ja') != null;

    // The learning path is only available for non-English dictionary languages.
    // English ('en') has no path because it is the UI language and the app
    // ships no English pack with a learning path at this stage.
    final String? dictLang = ref.watch(dictLanguageProvider).asData?.value;
    final bool showPath = dictLang != null && dictLang != 'en';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navLearn)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // ── Learning Path ─────────────────────────────────────────────────
          if (showPath) PathSection(language: dictLang),

          const Divider(indent: 16, endIndent: 16),

          // ── My Vocabulary ─────────────────────────────────────────────────
          _SectionHeader(label: l10n.learnMyVocab, theme: theme),
          _LearnTile(
            icon: Icons.bookmark_outline,
            title: l10n.navVocab,
            subtitle: 'Browse and manage your saved words',
            onTap: () => context.goNamed(kRouteVocab),
          ),

          const Divider(indent: 16, endIndent: 16),

          // ── Practice ──────────────────────────────────────────────────────
          _SectionHeader(label: l10n.learnPractice, theme: theme),
          _LearnTile(
            icon: Icons.school_outlined,
            title: 'Start Practice',
            subtitle: 'Flashcard, multiple-choice, typing, or dictation',
            onTap: () => _openPracticeSheet(context, vocabTotal),
          ),

          // ── Japanese (Phase 2 placeholder) ────────────────────────────────
          if (jaInstalled) ...[
            const Divider(indent: 16, endIndent: 16),
            _SectionHeader(label: l10n.learnJapanese, theme: theme),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                l10n.learnJaPlaceholder,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Opens the practice-start bottom sheet, then navigates to the practice
  /// screen once the user confirms mode and direction.
  Future<void> _openPracticeSheet(BuildContext context, int vocabTotal) async {
    final bool? start = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PracticeStartSheet(vocabTotal: vocabTotal),
    );
    if (start == true && context.mounted) {
      context.pushNamed(kRoutePractice);
    }
  }
}

// ── Private helper widgets ────────────────────────────────────────────────────

/// Section heading row.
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

/// A single tappable row in the Learn screen.
class _LearnTile extends StatelessWidget {
  const _LearnTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
