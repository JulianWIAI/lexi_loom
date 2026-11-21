/// Flashcard widget for the vocabulary practice feature.
///
/// Renders a two-sided card with a 3D flip animation.  The front face shows
/// the question side (determined by [direction]) and the back face shows the
/// answer.  A category-colored header band identifies the word's topic.  The
/// user taps "Reveal" to flip the card, then taps the correct / wrong button.
///
/// Answer recording triggers [onCorrect] / [onWrong]; both auto-advance to
/// the next item.
///
/// Architecture position: features/practice layer.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/user_database.dart';
import '../../ui/theme/app_colors.dart';
import '../../ui/theme/category_colors.dart';
import '../word_detail/speaker_button.dart';

/// A two-sided flashcard with a 3D flip animation for one [VocabEntry].
class FlashcardWidget extends StatefulWidget {
  /// Creates a flashcard widget.
  const FlashcardWidget({
    super.key,
    required this.entry,
    required this.direction,
    required this.flipped,
    required this.onFlip,
    required this.onCorrect,
    required this.onWrong,
  });

  /// The vocabulary entry being tested.
  final VocabEntry entry;

  /// Practice direction ([kPracticeDirectionForeignFirst] or
  /// [kPracticeDirectionEnFirst]).
  final String direction;

  /// Whether the card is currently showing its back (answer) face.
  ///
  /// When this changes from false → true the flip animation plays forward;
  /// when reset (true → false) the animation reverses.
  final bool flipped;

  /// Called when the user taps "Reveal".
  final VoidCallback onFlip;

  /// Called when the user taps "Correct".
  final VoidCallback onCorrect;

  /// Called when the user taps "Wrong".
  final VoidCallback onWrong;

  @override
  State<FlashcardWidget> createState() => _FlashcardWidgetState();
}

class _FlashcardWidgetState extends State<FlashcardWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      // Start at 1.0 when the card is built in the already-flipped state.
      value: widget.flipped ? 1.0 : 0.0,
    );
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didUpdateWidget(FlashcardWidget old) {
    super.didUpdateWidget(old);
    // Drive the animation when the external flipped state changes.
    if (widget.flipped && !old.flipped) {
      _controller.forward();
    } else if (!widget.flipped && old.flipped) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool foreignFirst = widget.direction == kPracticeDirectionForeignFirst;
    final String frontText = foreignFirst
        ? widget.entry.headwordText
        : (widget.entry.englishGloss.isEmpty ? '—' : widget.entry.englishGloss);
    final String backText = foreignFirst
        ? (widget.entry.englishGloss.isEmpty ? '—' : widget.entry.englishGloss)
        : widget.entry.headwordText;
    final String frontLabel =
        foreignFirst ? widget.entry.language.toUpperCase() : 'EN';
    final String backLabel =
        foreignFirst ? 'EN' : widget.entry.language.toUpperCase();

    // Sense definition shown on the back face of a foreign-first card so the
    // user can confirm they recalled the right meaning.
    final String? backDefinition =
        foreignFirst ? widget.entry.senseDefinition : null;

    final CategoryAccent accent =
        CategoryAccent.ofCategoryName(widget.entry.categoryName);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Expanded(
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) {
                final double t = _animation.value;
                // The front face is "facing" the viewer when t < 0.5;
                // the back face is "facing" the viewer when t >= 0.5.
                return Stack(
                  children: [
                    if (t < 0.5)
                      _animatedFace(
                        context,
                        rotation: t * math.pi,
                        child: _CardFace(
                          text: frontText,
                          label: frontLabel,
                          accent: accent,
                          entry: widget.entry,
                          speakForeign: foreignFirst,
                          hint: 'Tap to reveal',
                        ),
                      ),
                    if (t >= 0.5)
                      _animatedFace(
                        context,
                        // Rotates from -π (at t=0.5) to 0 (at t=1.0).
                        rotation: (t - 1) * math.pi,
                        child: _CardFace(
                          text: backText,
                          label: backLabel,
                          accent: accent,
                          entry: widget.entry,
                          speakForeign: !foreignFirst,
                          definition: backDefinition,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          if (!widget.flipped)
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: widget.onFlip,
                child: const Text('Reveal'),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.onWrong,
                    style: FilledButton.styleFrom(
                      backgroundColor: practiceWrong,
                      foregroundColor: practiceOnWrong,
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('Wrong'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.onCorrect,
                    style: FilledButton.styleFrom(
                      backgroundColor: practiceCorrect,
                      foregroundColor: practiceOnCorrect,
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text('Correct'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// Wraps [child] in a perspective-correct Y-axis rotation.
  Widget _animatedFace(
    BuildContext context, {
    required double rotation,
    required Widget child,
  }) {
    return SizedBox.expand(
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          // Add perspective so the rotation looks 3-D, not flat.
          ..setEntry(3, 2, 0.001)
          ..rotateY(rotation),
        child: child,
      ),
    );
  }
}

// ── Private card-face widget ──────────────────────────────────────────────────

/// One face of the flashcard (front or back).
///
/// Displays a [category-colored header band], the [text] in large type, and an
/// optional [definition] or [hint].  The speaker button speaks the foreign
/// side when [speakForeign] is true.
class _CardFace extends StatelessWidget {
  const _CardFace({
    required this.text,
    required this.label,
    required this.accent,
    required this.entry,
    required this.speakForeign,
    this.hint,
    this.definition,
  });

  final String text;
  final String label;
  final CategoryAccent accent;
  final VocabEntry entry;

  /// When true the speaker button speaks [entry.headwordText] in [entry.language];
  /// when false it speaks [entry.englishGloss] in 'en'.
  final bool speakForeign;

  /// Prompt shown when the card has not been revealed yet.
  final String? hint;

  /// Sense definition shown below the answer on the back face.
  final String? definition;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Brightness brightness = theme.brightness;
    final Color bandColor = accent.colorFor(brightness);
    // Choose header text color based on luminance so it always contrasts.
    final Color bandText = bandColor.computeLuminance() > 0.35
        ? const Color(0xFF1C1B1F)
        : const Color(0xFFFFFFFF);

    return Card(
      elevation: 6,
      shadowColor: theme.colorScheme.shadow.withAlpha(80),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Category-colored header band with language / direction label.
          Container(
            height: 56,
            color: bandColor,
            alignment: Alignment.center,
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: bandText,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // Card body: large word, speaker, optional hint / definition.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    text,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  // Speaker button: speaks the word on this face in its language.
                  SpeakerButton(
                    text: speakForeign ? entry.headwordText : entry.englishGloss,
                    langCode: speakForeign ? entry.language : 'en',
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      hint!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (definition != null && definition!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      definition!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
