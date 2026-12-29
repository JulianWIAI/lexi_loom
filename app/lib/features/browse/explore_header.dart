/// Hero header shown at the top of the Browse screen's default (non-search) view.
///
/// Displays three sections:
///   1. Word of the Day card: today's core headword with a speaker button and
///      add-to-vocabulary action.
///   2. Progress ring: circular indicator showing how many of the pack's core
///      headwords the user has opened.
///   3. "Surprise me" button: navigates to a random core headword.
///
/// Architecture position: features/browse layer — rendered by [BrowseScreen].
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/kana_to_romaji.dart';
import '../../core/language_theme.dart';
import '../../core/router.dart';
import '../../data/models/headword.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/script_display_provider.dart';
import '../../data/user_database_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/theme/app_typography.dart';
import '../word_detail/speaker_button.dart';
import '../word_detail/script_display.dart';
import '../word_detail/word_detail_args.dart';
import 'explore_providers.dart';

/// Hero header for the Browse screen, showing WOTD, progress, and Surprise me.
///
/// The card background shows a subtle language-specific geometric motif drawn
/// by [LanguageThemeData.createPainter] from [core/language_theme.dart].
///
/// Accepts [dictLang] to fetch language-specific data from the providers.
class ExploreHeader extends ConsumerStatefulWidget {
  /// Creates the explore header for [dictLang].
  const ExploreHeader({required this.dictLang, super.key});

  /// The active dictionary language code (e.g. 'de').
  final String dictLang;

  @override
  ConsumerState<ExploreHeader> createState() => _ExploreHeaderState();
}

class _ExploreHeaderState extends ConsumerState<ExploreHeader> {
  /// True while the "Surprise me" async action is running.
  bool _surpriseLoading = false;

  /// Navigates to a random core headword when "Surprise me" is tapped.
  ///
  /// Uses the current time in milliseconds as the seed so successive taps
  /// produce different words.  Guards against unmounted-context navigation.
  Future<void> _onSurpriseMe() async {
    if (_surpriseLoading) return;
    setState(() => _surpriseLoading = true);
    try {
      final repo = ref.read(lemmaRepositoryProvider(widget.dictLang));
      if (repo == null || !mounted) return;
      final int seed = DateTime.now().millisecondsSinceEpoch;
      final Headword? hw = await repo.randomCoreHeadword(seed);
      if (hw == null || !mounted) return;
      context.pushNamed(
        kRouteWordDetail,
        extra: WordDetailArgs(text: hw.text, dictLang: widget.dictLang),
      );
    } finally {
      if (mounted) setState(() => _surpriseLoading = false);
    }
  }

  /// Saves [hw] to the user's vocabulary via [vocabRepositoryProvider].
  Future<void> _onSave(BuildContext context, Headword hw) async {
    await ref
        .read(vocabRepositoryProvider)
        .add(
          language: widget.dictLang,
          headwordText: hw.text,
          englishGloss: '',
        );
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.vocabAdded),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: l10n.vocabUndo,
          onPressed: () => ref
              .read(vocabRepositoryProvider)
              .removeByKey(widget.dictLang, hw.text, ''),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final wotdAsync = ref.watch(wordOfTheDayProvider(widget.dictLang));
    final statsAsync = ref.watch(exploreStatsProvider(widget.dictLang));
    final String scriptMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;

    final langTheme = languageThemeFor(widget.dictLang);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // ── Language motif background ─────────────────────────────────────
          Positioned.fill(
            child: CustomPaint(
              painter: langTheme.createPainter(langTheme.accentColor),
            ),
          ),
          // ── Card content ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Title row ──────────────────────────────────────────────────
                Row(
                  children: [
                    // Flexible so the label can shrink/truncate on very narrow
                    // screens rather than overflowing into the date text.
                    Flexible(
                      child: Text(
                        l10n.exploreWordOfTheDay,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Date label
                    Text(
                      _formattedDate(),
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // ── Main content row: WOTD card + progress ring ────────────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // ── Word of the Day content ─────────────────────────────
                    Expanded(
                      child: _buildWotdContent(
                        context,
                        wotdAsync,
                        l10n,
                        scriptMode,
                      ),
                    ),

                    const SizedBox(width: 12),

                    // ── Progress ring ───────────────────────────────────────
                    _buildProgressRing(context, statsAsync, colors, textTheme),
                  ],
                ),

                const SizedBox(height: 4),

                // ── Surprise me button ─────────────────────────────────────────
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _surpriseLoading ? null : _onSurpriseMe,
                    icon: _surpriseLoading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primary,
                            ),
                          )
                        : const Icon(Icons.shuffle_outlined, size: 18),
                    label: Text(l10n.exploreSurpriseMe),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the word-of-the-day text, POS chip, and action buttons.
  Widget _buildWotdContent(
    BuildContext context,
    AsyncValue<Headword?> wotdAsync,
    AppLocalizations l10n,
    String scriptMode,
  ) {
    return wotdAsync.when(
      loading: () => const SizedBox(
        height: 48,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (err, st) => const SizedBox.shrink(),
      data: (Headword? hw) {
        if (hw == null) return const SizedBox.shrink();
        final colors = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        final String? latinText =
            hw.romaji ??
            (widget.dictLang == 'ja' && hw.reading != null
                ? kanaToRomaji(hw.reading!)
                : null);
        final String primaryText = scriptDisplayText(
          nativeText: hw.text,
          latinText: latinText,
          displayMode: scriptMode,
        );
        final String? latinSubtitle = scriptDisplaySubtitle(
          nativeText: hw.text,
          latinText: latinText,
          displayMode: scriptMode,
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.pushNamed(
            kRouteWordDetail,
            extra: WordDetailArgs(text: hw.text, dictLang: widget.dictLang),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Headword in Fraunces display font.
              Text(
                primaryText,
                softWrap: true,
                style: textTheme.headlineMedium?.copyWith(
                  fontFamily: kFraunces,
                  color: colors.onSurface,
                ),
              ),
              if (latinSubtitle != null)
                Text(
                  latinSubtitle,
                  softWrap: true,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),

              const SizedBox(height: 4),

              // POS chip(s) and action buttons in one row.
              // Flexible prevents overflow when a word has many POS tags
              // (e.g. "up": adj · adv · name · noun · prep · verb).
              Row(
                children: [
                  if (hw.posList.isNotEmpty)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          hw.posList.join(' · '),
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  // Speaker button (reuses existing SpeakerButton widget).
                  SpeakerButton(
                    text: hw.text,
                    langCode: widget.dictLang,
                    semanticsLabel: l10n.exploreSpeakWord,
                    iconSize: 20,
                  ),
                  // Save-to-vocab button (hidden for English dict lang).
                  if (widget.dictLang != 'en')
                    IconButton(
                      icon: const Icon(Icons.bookmark_add_outlined),
                      iconSize: 20,
                      tooltip: l10n.exploreSaveWord,
                      style: const ButtonStyle(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _onSave(context, hw),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Builds the circular progress ring with the explored/total label.
  Widget _buildProgressRing(
    BuildContext context,
    AsyncValue<ExploreStats> statsAsync,
    ColorScheme colors,
    TextTheme textTheme,
  ) {
    final ExploreStats stats =
        statsAsync.asData?.value ?? const ExploreStats(explored: 0, total: 0);

    final double progress = stats.total > 0
        ? stats.explored / stats.total
        : 0.0;

    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background track.
          CustomPaint(
            size: const Size(72, 72),
            painter: _RingPainter(
              progress: progress,
              trackColor: colors.surfaceContainerHighest,
              progressColor: colors.primary,
            ),
          ),
          // Explored count label inside the ring.
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${stats.explored}',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
              Text(
                // "of N" on the second line, using the ARB format with
                // an empty first part so we only get the denominator.
                'of ${stats.total}',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Returns today's date as a compact string, e.g. "22 Nov".
  String _formattedDate() {
    final now = DateTime.now();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${now.day} ${months[now.month - 1]}';
  }
}

// ── Ring painter ───────────────────────────────────────────────────────────────

/// [CustomPainter] that draws a circular progress ring.
///
/// [progress] is a value from 0.0 (empty) to 1.0 (full).
/// The ring is drawn clockwise starting from the top (−π/2 radians).
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final double strokeWidth = 5.0;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.shortestSide - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Full circle background track.
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final Paint progressPaint = Paint()
      ..color = progressColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Arc from −π/2 (top) clockwise by progress × 2π.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.trackColor != trackColor ||
      old.progressColor != progressColor;
}
