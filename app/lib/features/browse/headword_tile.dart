/// Widget that displays one headword entry in the Browse list.
///
/// Renders the headword in Fraunces display font with:
///   – A POS pill for the primary part of speech.
///   – Frequency dots (1–5) derived from [Headword.freqRank].
///   – A mini speaker button on the trailing edge.
///   – A small status dot indicating saved/mastered/seen state.
///   – Swipe-right gesture that triggers an "add to vocabulary" action.
///
/// Uses a double-navigation guard (flag + route check) to prevent duplicate
/// pushes from rapid taps.
///
/// Architecture position: features/browse layer — rendered by [BrowseScreen]'s
/// [ListView.builder] and by [CategoryDetailScreen].
library;

import 'package:flutter/material.dart';

import '../../core/kana_to_romaji.dart';
import '../../data/models/headword.dart';
import '../../ui/theme/app_typography.dart';
import '../word_detail/language_card.dart';
import '../word_detail/speaker_button.dart';

// ── Headword status enum ──────────────────────────────────────────────────────

/// The vocabulary status of a headword.
///
/// Values are ordered from strongest to weakest so comparisons like
/// `max(a, b)` produce the most informative status.
enum HeadwordStatus {
  /// Not seen or saved.
  none,

  /// Appeared in the user's browse history.
  seen,

  /// Saved to the user's vocabulary list.
  saved,

  /// Fully mastered (SRS graduation complete).
  mastered,
}

// ── Tile widget ───────────────────────────────────────────────────────────────

/// List tile for one headword in the A-Z browse list.
class HeadwordTile extends StatefulWidget {
  /// Creates a headword tile.
  ///
  /// [headword] provides the display text, POS list, core flag and freq rank.
  /// [dictLang] is the BCP-47 language code used for TTS.
  /// [onTap] is called when the user taps the tile body.
  /// [onSwipeAdd] is called when the user swipes right on the tile (add to
  ///   vocabulary action).  Pass null to disable the swipe gesture.
  /// [status] is the vocabulary status shown as a small indicator dot.
  /// [japaneseDisplayMode] is the [kJapaneseDisplay*] constant for the current
  ///   Japanese display setting; pass null for non-Japanese languages.  When
  ///   set for a Japanese headword with a [Headword.reading], a kana/romaji
  ///   subtitle is shown below the main text.
  const HeadwordTile({
    super.key,
    required this.headword,
    required this.dictLang,
    required this.onTap,
    this.onSwipeAdd,
    this.status = HeadwordStatus.none,
    this.japaneseDisplayMode,
  });

  /// The headword to display.
  final Headword headword;

  /// BCP-47 language code for TTS (passed to [SpeakerButton]).
  final String dictLang;

  /// Callback invoked when the tile is tapped.
  final VoidCallback onTap;

  /// Optional callback invoked when the user swipes right on the tile.
  ///
  /// Typically adds the word to vocabulary.  When null, swipe is disabled.
  final VoidCallback? onSwipeAdd;

  /// Vocabulary status shown as a small colour indicator.
  final HeadwordStatus status;

  /// Japanese display mode constant; null for non-Japanese languages.
  final String? japaneseDisplayMode;

  @override
  State<HeadwordTile> createState() => _HeadwordTileState();
}

class _HeadwordTileState extends State<HeadwordTile> {
  /// True while the detail route is being pushed or is on top of this route.
  bool _navigating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_navigating && (ModalRoute.of(context)?.isCurrent ?? true)) {
      setState(() => _navigating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget tile = _buildTileContent(context);

    // Wrap in Dismissible only when swipe is enabled (non-English langs).
    if (widget.onSwipeAdd == null) return tile;

    return Dismissible(
      // Key must be stable and unique across the list.
      key: ValueKey('swipe-${widget.headword.text}-${widget.dictLang}'),
      direction: DismissDirection.startToEnd,
      // confirmDismiss lets us trigger the action without removing the tile.
      confirmDismiss: (_) async {
        widget.onSwipeAdd!();
        return false; // keep the tile in the list
      },
      background: _SwipeBackground(colors: Theme.of(context).colorScheme),
      child: tile,
    );
  }

  Widget _buildTileContent(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    final String primaryPos =
        widget.headword.posList.isNotEmpty ? widget.headword.posList.first : '';
    final int? rank = widget.headword.freqRank;

    // Japanese reading subtitle: shown when dictLang is 'ja' and the headword
    // has a kana reading in the pack.  The display mode is passed in from the
    // parent (BrowseScreen/CategoryDetailScreen) via japaneseDisplayMode.
    String? jaReadingLine;
    if (widget.dictLang == 'ja' &&
        widget.headword.reading != null &&
        widget.japaneseDisplayMode != null) {
      final String romaji = kanaToRomaji(widget.headword.reading!);
      jaReadingLine = japaneseDisplaySubtitle(
        text: widget.headword.text,
        reading: widget.headword.reading,
        romaji: romaji,
        displayMode: widget.japaneseDisplayMode!,
      );
    }

    return Semantics(
      label: widget.headword.posList.length > 1
          ? '${widget.headword.text}, ${widget.headword.posList.join(', ')}'
          : widget.headword.text,
      button: true,
      child: InkWell(
        onTap: () {
          if (_navigating) return;
          if (ModalRoute.of(context)?.isCurrent == false) return;
          setState(() => _navigating = true);
          widget.onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ── Main text column ─────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Headword in Fraunces display font.
                    Text(
                      widget.headword.text,
                      style: textTheme.titleMedium?.copyWith(
                        fontFamily: kFraunces,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    // Reading subtitle for Japanese (kana / romaji per setting).
                    if (jaReadingLine != null && jaReadingLine.isNotEmpty)
                      Text(
                        jaReadingLine,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        // POS pill for the primary part of speech.
                        if (primaryPos.isNotEmpty)
                          _PosPill(pos: primaryPos, colors: colors,
                              textTheme: textTheme),
                        if (primaryPos.isNotEmpty) const SizedBox(width: 6),
                        // Status dot.
                        if (widget.status != HeadwordStatus.none)
                          _StatusDot(status: widget.status, colors: colors),
                        const Spacer(),
                        // Frequency dots (1–5).
                        if (rank != null) _FreqDots(freqRank: rank,
                            colors: colors),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 4),

              // ── Speaker button ───────────────────────────────────────────
              SpeakerButton(
                text: widget.headword.text,
                langCode: widget.dictLang,
                semanticsLabel: 'Speak ${widget.headword.text}',
                iconSize: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── POS pill ──────────────────────────────────────────────────────────────────

/// A small rounded chip showing the primary part of speech.
class _PosPill extends StatelessWidget {
  const _PosPill({
    required this.pos,
    required this.colors,
    required this.textTheme,
  });

  final String pos;
  final ColorScheme colors;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        pos,
        style: textTheme.labelSmall?.copyWith(
          color: colors.onSecondaryContainer,
        ),
      ),
    );
  }
}

// ── Frequency dots ────────────────────────────────────────────────────────────

/// Counts [freqRank] into 1–5 filled dots (5 = most frequent).
///
/// Mapping (600-word bands across the core 3 000):
///   rank 1–600   → 5 dots
///   rank 601–1200 → 4 dots
///   rank 1201–1800 → 3 dots
///   rank 1801–2400 → 2 dots
///   rank 2401–3000 → 1 dot
class _FreqDots extends StatelessWidget {
  const _FreqDots({required this.freqRank, required this.colors});

  final int freqRank;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    // dots = 5 − floor((rank − 1) / 600), clamped to [1, 5].
    final int filled = (5 - ((freqRank - 1) ~/ 600)).clamp(1, 5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 5; i >= 1; i--)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= filled
                    ? colors.primary
                    : colors.outlineVariant,
              ),
            ),
          ),
      ],
    );
  }
}

// ── Status dot ────────────────────────────────────────────────────────────────

/// A 7 dp circle indicating vocabulary status (seen / saved / mastered).
class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status, required this.colors});

  final HeadwordStatus status;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    final Color dotColor = switch (status) {
      HeadwordStatus.mastered => const Color(0xFFD4AC0D), // gold
      HeadwordStatus.saved => colors.primary,
      HeadwordStatus.seen => colors.outlineVariant,
      HeadwordStatus.none => Colors.transparent,
    };
    return Tooltip(
      message: switch (status) {
        HeadwordStatus.mastered => 'Mastered',
        HeadwordStatus.saved => 'Saved',
        HeadwordStatus.seen => 'Seen',
        HeadwordStatus.none => '',
      },
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
      ),
    );
  }
}

// ── Swipe background ──────────────────────────────────────────────────────────

/// Green background strip with a bookmark icon shown during a right-swipe.
class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({required this.colors});

  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(left: 20),
      decoration: BoxDecoration(
        color: colors.tertiary.withAlpha(60),
      ),
      child: Icon(
        Icons.bookmark_add_outlined,
        color: colors.tertiary,
      ),
    );
  }
}
