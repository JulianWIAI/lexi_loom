/// Japanese learning section card for the Learn screen.
///
/// Provides a visually distinct card with a paper texture, ink-wash header
/// CustomPainter, seigaiha-patterned entry tiles, and an achievement seal
/// that shows how many kana characters the user has practised successfully.
///
/// Architecture position: features/learn layer — embedded in [LearnScreen].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/kana_stats_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_colors.dart';
import '../browse/language_motif_painter.dart';
import 'kana/kana_card_painter.dart';

// ── Layout constants ──────────────────────────────────────────────────────────

/// Height of the ink-wash header band at the top of the Japanese card.
const double _kHeaderHeight = 72.0;

/// Minimum correct answers for a kana character to count as "mastered".
const int _kMasteredThreshold = 3;

/// Maximum error rate for a kana character to count as "mastered".
const double _kMasteredMaxError = 0.20;

/// Diameter of the kana-mastery achievement seal.
const double _kSealSize = 52.0;

/// Font size for the count label inside the achievement seal.
const double _kSealFontSize = 11.0;

/// Traditional Japanese vermilion used for the achievement seal.
const Color _kSealRed = Color(0xFFCC2222);

// ── Providers ─────────────────────────────────────────────────────────────────

/// Number of kana characters the user has mastered (correct ≥ 3, error ≤ 20 %).
///
/// Returns 0 when stats have not yet been loaded.
final _masteredKanaProvider = FutureProvider.autoDispose<int>((ref) async {
  final repo = await ref.watch(kanaStatsRepositoryProvider.future);
  final stats = repo.getAll();
  return stats.values
      .where(
        (s) =>
            s.correct >= _kMasteredThreshold &&
            (s.total == 0 || s.wrong / s.total <= _kMasteredMaxError),
      )
      .length;
});

// ── Public widget ─────────────────────────────────────────────────────────────

/// Full Japanese learning section card with ink-wash header and seigaiha tiles.
///
/// [kanaChartRoute] and [kanaTrainerRoute] are the named route strings passed
/// to [GoRouter.context.pushNamed] when the respective tile is tapped.  Pass
/// [onKanaChart] / [onKanaTrainer] callbacks instead of route names so this
/// widget stays independent of the router.
class JapaneseSectionCard extends ConsumerWidget {
  /// Creates the card.
  const JapaneseSectionCard({
    super.key,
    required this.onKanaChart,
    required this.onKanaTrainer,
  });

  /// Called when the user taps the Kana Chart entry tile.
  final VoidCallback onKanaChart;

  /// Called when the user taps the Kana Trainer entry tile.
  final VoidCallback onKanaTrainer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final ThemeData theme = Theme.of(context);
    final int mastered = ref.watch(_masteredKanaProvider).asData?.value ?? 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Card(
        color: lightBackground,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Ink-wash header band ───────────────────────────────────────
            SizedBox(
              height: _kHeaderHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Paper fiber texture as background.
                  CustomPaint(
                    painter: KanaCardPaperPainter(theme.colorScheme.onSurface),
                  ),
                  // Ink-wash brushstroke layer.
                  CustomPaint(
                    painter: _InkWashPainter(theme.colorScheme.onSurface),
                  ),
                  // Section title.
                  Positioned(
                    left: 16,
                    bottom: 12,
                    child: Text(
                      l10n.learnJapanese,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  // Achievement seal — shown when at least one kana is mastered.
                  if (mastered > 0)
                    Positioned(
                      right: 12,
                      top: 10,
                      child: Semantics(
                        label: '$mastered kana mastered',
                        child: _KanaMasterySeal(count: mastered),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),

            // ── Kana Chart tile ────────────────────────────────────────────
            _SeigaihaTile(
              icon: Icons.grid_view_outlined,
              title: l10n.kanaChartTitle,
              subtitle: l10n.kanaChartSubtitle,
              accentColor: const Color(kJapaneseAccentHex),
              onTap: onKanaChart,
            ),

            // ── Kana Trainer tile ──────────────────────────────────────────
            _SeigaihaTile(
              icon: Icons.fitness_center_outlined,
              title: l10n.kanaTrainerTitle,
              subtitle: l10n.kanaTrainerSubtitle,
              accentColor: const Color(kJapaneseAccentHex),
              onTap: onKanaTrainer,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Private widgets ───────────────────────────────────────────────────────────

/// A `ListTile`-style row with a [JapaneseMotifPainter] seigaiha backdrop.
class _SeigaihaTile extends StatelessWidget {
  const _SeigaihaTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Stack(
      children: [
        // Seigaiha pattern at very low opacity behind the tile content.
        Positioned.fill(
          child: CustomPaint(
            painter: JapaneseMotifPainter(
              theme.colorScheme.onSurface.withAlpha(10),
            ),
          ),
        ),
        ListTile(
          leading: Icon(icon, color: accentColor),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          tileColor: Colors.transparent,
          onTap: onTap,
        ),
      ],
    );
  }
}

/// A red hanko-style achievement seal showing [count] mastered kana.
///
/// Renders a double-circle border in [_kSealRed] with the count and 'かな'
/// label stacked inside.  Uses [CustomPaint] with [HankoSealPainter] as the
/// border layer.
class _KanaMasterySeal extends StatelessWidget {
  const _KanaMasterySeal({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _kSealSize,
      height: _kSealSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Double-circle border via HankoSealPainter (but sized at 52dp).
          const CustomPaint(painter: HankoSealPainter()),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$count',
                style: const TextStyle(
                  color: _kSealRed,
                  fontSize: _kSealFontSize + 2,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
              const Text(
                'かな',
                style: TextStyle(
                  color: _kSealRed,
                  fontSize: _kSealFontSize,
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Painters ──────────────────────────────────────────────────────────────────

/// Paints a simple ink-wash effect — two broad translucent brushstroke paths.
///
/// Strokes are drawn at low alpha so the paper texture and content remain
/// legible.  The color is derived from [ink] so the effect adapts to both
/// light and dark surfaces.
class _InkWashPainter extends CustomPainter {
  /// Creates the painter with the given ink [color].
  const _InkWashPainter(this.ink);

  /// Base color for the brushstrokes (usually `onSurface`).
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    // Two overlapping brushstrokes give depth; each is a quadratic bezier
    // path that bows slightly to suggest a natural brush motion.
    final Paint paint = Paint()
      ..color = ink.withAlpha(14)
      ..style = PaintingStyle.fill;

    // Stroke 1 — lower, wider band.
    final Path s1 = Path()
      ..moveTo(0, size.height * 0.42)
      ..quadraticBezierTo(
        size.width * 0.55,
        size.height * 0.18,
        size.width,
        size.height * 0.50,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(s1, paint);

    // Stroke 2 — upper, narrower accent.
    final Paint paint2 = Paint()
      ..color = ink.withAlpha(9)
      ..style = PaintingStyle.fill;
    final Path s2 = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(
        size.width * 0.40,
        size.height * 0.65,
        size.width,
        size.height * 0.25,
      )
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(s2, paint2);
  }

  @override
  bool shouldRepaint(_InkWashPainter old) => old.ink != ink;
}

// ── Constants ─────────────────────────────────────────────────────────────────

/// Accent color for the Japanese section — deep cherry-blossom pink.
///
/// Used as the icon color for the kana tiles.  Also available in
/// [LanguageThemeData] via `languageThemeFor('ja')`.
const int kJapaneseAccentHex = 0xFFAD1457;
