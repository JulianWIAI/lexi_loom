/// Kana chart screen — hiragana and katakana reference grid.
///
/// Shows all kana characters organised into four type sections (basic, voiced,
/// semivoiced, combined).  Within each section characters are grouped by their
/// gojuon row.  A hiragana/katakana switch chip at the top of the screen
/// controls which script is displayed.
///
/// Tapping any character tile opens [KanaDetailSheet] as a modal bottom sheet.
///
/// Architecture position: features/learn/kana layer — pushed from [LearnScreen]
/// via [kRouteKanaChart].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/kana_entry.dart';
import '../../../data/repositories/kana_repository.dart';
import '../../../l10n/app_localizations.dart';
import 'kana_detail_sheet.dart';

// ── Type ordering ─────────────────────────────────────────────────────────────

/// Display order for kana types on the chart.
const List<String> _kTypeOrder = [
  'basic',
  'voiced',
  'semivoiced',
  'combined',
];

/// Kana chart screen widget.
///
/// Uses [ConsumerStatefulWidget] to hold the selected script toggle locally
/// while reading [kanaEntriesProvider] from Riverpod.
class KanaChartScreen extends ConsumerStatefulWidget {
  /// Creates the kana chart screen.
  const KanaChartScreen({super.key});

  @override
  ConsumerState<KanaChartScreen> createState() => _KanaChartScreenState();
}

class _KanaChartScreenState extends ConsumerState<KanaChartScreen> {
  /// Currently displayed script: 'hiragana' or 'katakana'.
  String _script = 'hiragana';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final AsyncValue<List<KanaEntry>> entriesAsync =
        ref.watch(kanaEntriesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.kanaChartTitle)),
      body: entriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (List<KanaEntry> all) => _buildChart(context, l10n, all),
      ),
    );
  }

  Widget _buildChart(
    BuildContext context,
    AppLocalizations l10n,
    List<KanaEntry> all,
  ) {
    // Filter to the selected script.
    final List<KanaEntry> entries =
        all.where((e) => e.script == _script).toList();

    // Group by type, then by row within each type.
    final Map<String, Map<String, List<KanaEntry>>> grouped = {};
    for (final String type in _kTypeOrder) {
      final List<KanaEntry> ofType =
          entries.where((e) => e.type == type).toList();
      if (ofType.isEmpty) continue;
      // Preserve insertion order: encounter rows in gojuon order because the
      // JSON is already in gojuon order.
      final Map<String, List<KanaEntry>> byRow = {};
      for (final KanaEntry e in ofType) {
        byRow.putIfAbsent(e.row, () => []).add(e);
      }
      grouped[type] = byRow;
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        // ── Script selector chips ─────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(l10n.kanaChartHiragana),
                selected: _script == 'hiragana',
                onSelected: (_) => setState(() => _script = 'hiragana'),
              ),
              ChoiceChip(
                label: Text(l10n.kanaChartKatakana),
                selected: _script == 'katakana',
                onSelected: (_) => setState(() => _script = 'katakana'),
              ),
            ],
          ),
        ),

        // ── Type sections ─────────────────────────────────────────────────
        for (final String type in _kTypeOrder)
          if (grouped.containsKey(type)) ...[
            _TypeSectionHeader(type: type, l10n: l10n),
            for (final String row in grouped[type]!.keys)
              _RowTile(
                entries: grouped[type]![row]!,
                onTap: (KanaEntry entry) => _openDetail(context, entry),
              ),
          ],
      ],
    );
  }

  /// Opens the detail sheet for [entry].
  void _openDetail(BuildContext context, KanaEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => KanaDetailSheet(entry: entry),
    );
  }
}

// ── Private helpers ───────────────────────────────────────────────────────────

/// Section header for one kana type group (basic, voiced, etc.).
class _TypeSectionHeader extends StatelessWidget {
  const _TypeSectionHeader({required this.type, required this.l10n});

  final String type;
  final AppLocalizations l10n;

  String _label() => switch (type) {
    'basic' => l10n.kanaTypeBasic,
    'voiced' => l10n.kanaTypeVoiced,
    'semivoiced' => l10n.kanaTypeSemivoiced,
    'combined' => l10n.kanaTypeCombined,
    _ => type,
  };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        _label(),
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// One gojuon row displayed as a horizontal Wrap of [_CharTile]s.
class _RowTile extends StatelessWidget {
  const _RowTile({required this.entries, required this.onTap});

  final List<KanaEntry> entries;
  final void Function(KanaEntry) onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final KanaEntry e in entries)
            _CharTile(entry: e, onTap: () => onTap(e)),
        ],
      ),
    );
  }
}

/// A single tappable kana character tile.
///
/// Shows the character and its romaji in a card-shaped container.
/// Minimum size 56 × 56 dp to meet the 48 dp touch-target requirement with
/// padding.
class _CharTile extends StatelessWidget {
  const _CharTile({required this.entry, required this.onTap});

  final KanaEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.character,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 2),
              Text(
                entry.romaji,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Route registration helper ─────────────────────────────────────────────────

/// Route path for the kana chart screen.
///
/// Registered in [router.dart] under [kRouteKanaChart].
const String kKanaChartPath = '/kana-chart';
