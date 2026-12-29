/// Flashcard widget for the vocabulary practice feature.
///
/// Renders a two-sided card with a 3D flip animation.  The front face shows
/// the question side (determined by [direction]) with a gradient background,
/// a language motif drawn as a [CustomPaint] background, and the word in the
/// Fraunces serif font.  The back face shows the English gloss and sense
/// definition on a [surfaceContainerLow] surface.
///
/// A configurable number of "phantom" cards stack behind the main card, giving
/// a visual deck-depth cue that shrinks as [deckCount] decreases.
///
/// Answer recording triggers [onCorrect] / [onWrong]; both auto-advance to
/// the next item.  Correct triggers a slide-out animation; wrong triggers a
/// horizontal shake.  Both animations are skipped when
/// [MediaQuery.disableAnimations] is true.
///
/// Architecture position: features/practice layer.
library;

import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/kana_to_romaji.dart';
import '../../core/language_theme.dart';
import '../../data/headword_romanization_provider.dart';
import '../../data/lemma_repository_provider.dart';
import '../../data/script_display_provider.dart';
import '../../data/user_database.dart';
import '../../data/word_display_provider.dart';
import '../../ui/theme/app_colors.dart';
import '../../ui/theme/app_typography.dart';
import '../word_detail/script_display.dart';
import '../word_detail/speaker_button.dart';
import '../word_detail/word_meaning.dart';

// ── Phantom-card layout constants ────────────────────────────────────────────

/// Vertical offset (dp) each phantom card is shifted down from the one above.
const double _kPhantomOffset = 8.0;

/// Scale reduction applied to the first phantom card behind the main card.
const double _kPhantomScale1 = 0.95;

/// Scale reduction applied to the second phantom card (furthest back).
const double _kPhantomScale2 = 0.90;

// ── Animation durations ──────────────────────────────────────────────────────

/// Duration of the 3-D flip animation (front → back).
const Duration _kFlipDuration = Duration(milliseconds: 350);

/// Duration of the slide-out-and-fade animation played on a correct answer.
const Duration _kSlideDuration = Duration(milliseconds: 300);

/// Duration of the horizontal shake animation played on a wrong answer.
const Duration _kShakeDuration = Duration(milliseconds: 300);

/// Horizontal distance (dp) the card travels before fading out on correct.
const double _kSlideDistance = 400.0;

/// Amplitude (dp) of each oscillation in the shake animation.
const double _kShakeAmplitude = 12.0;

/// Number of oscillations in the shake animation.
const int _kShakeOscillations = 3;

// ── Widget ────────────────────────────────────────────────────────────────────

/// A two-sided flashcard with a 3D flip animation for one [VocabEntry].
///
/// [deckCount] controls how many phantom shadow cards appear behind the main
/// card (capped at 2 phantoms when [deckCount] ≥ 3; 1 phantom when
/// [deckCount] == 2; 0 when [deckCount] == 1).
///
/// The correct answer plays a slide-right-and-fade animation; the wrong
/// answer plays a horizontal shake, then calls [onWrong].  Both animations
/// are skipped when [MediaQuery.disableAnimations] is true, but
/// [HapticFeedback.lightImpact] is always fired on a correct answer
/// (accessibility-safe; it is a motor signal, not a visual one).
class FlashcardWidget extends ConsumerStatefulWidget {
  /// Creates a flashcard widget.
  const FlashcardWidget({
    super.key,
    required this.entry,
    required this.direction,
    required this.flipped,
    required this.onFlip,
    required this.onCorrect,
    required this.onWrong,
    this.deckCount = 1,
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

  /// Called when the user taps "Tap to reveal".
  final VoidCallback onFlip;

  /// Called after the slide-out animation completes on a correct answer.
  final VoidCallback onCorrect;

  /// Called after the shake animation completes on a wrong answer.
  final VoidCallback onWrong;

  /// Number of remaining cards in the deck, including the current card.
  ///
  /// Used to decide how many phantom shadow cards to show:
  /// - [deckCount] ≥ 3 → 2 phantoms
  /// - [deckCount] == 2 → 1 phantom
  /// - [deckCount] == 1 → 0 phantoms
  final int deckCount;

  @override
  ConsumerState<FlashcardWidget> createState() => _FlashcardWidgetState();
}

class _FlashcardWidgetState extends ConsumerState<FlashcardWidget>
    with TickerProviderStateMixin {
  // ── Three animation controllers ──────────────────────────────────────────────

  /// Drives the 3-D Y-axis flip between front and back faces.
  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;

  /// Drives the slide-right-and-fade on correct answer.
  late final AnimationController _slideController;
  late final Animation<double> _slideOffset;
  late final Animation<double> _slideFade;

  /// Drives the horizontal shake on wrong answer.
  late final AnimationController _shakeController;
  late final Animation<double> _shakeOffset;

  @override
  void initState() {
    super.initState();

    // Flip controller — plays forward (front→back) or reverse (back→front).
    _flipController = AnimationController(
      vsync: this,
      duration: _kFlipDuration,
      // Start at 1.0 when the card is built in an already-flipped state.
      value: widget.flipped ? 1.0 : 0.0,
    );
    _flipAnimation = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOut,
    );

    // Slide controller — single forward run on correct, then reset.
    _slideController = AnimationController(
      vsync: this,
      duration: _kSlideDuration,
    );
    _slideOffset = Tween<double>(
      begin: 0,
      end: _kSlideDistance,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeIn));
    _slideFade = Tween<double>(
      begin: 1,
      end: 0,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeIn));

    // Shake controller — single forward run on wrong, then reset.
    _shakeController = AnimationController(
      vsync: this,
      duration: _kShakeDuration,
    );
    // Oscillating curve: sin wave with [_kShakeOscillations] full cycles,
    // scaled to [_kShakeAmplitude].  The sin function starts and ends near 0.
    _shakeOffset = _ShakeTween(
      amplitude: _kShakeAmplitude,
      oscillations: _kShakeOscillations,
    ).animate(_shakeController);
  }

  @override
  void didUpdateWidget(FlashcardWidget old) {
    super.didUpdateWidget(old);
    // Drive the flip animation when the external flipped state changes.
    if (widget.flipped && !old.flipped) {
      _flipController.forward();
    } else if (!widget.flipped && old.flipped) {
      _flipController.reverse();
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    _slideController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  // ── Interaction handlers ─────────────────────────────────────────────────────

  /// Handles a correct-answer tap.
  ///
  /// Fires haptic feedback, then plays the slide-out animation (skipped when
  /// reduce-motion is active), then calls [widget.onCorrect].
  Future<void> _handleCorrect() async {
    // Read reduce-motion flag synchronously before any await so we don't
    // access BuildContext across an async gap.
    final bool skip = MediaQuery.of(context).disableAnimations;
    // Haptic is always fired regardless of reduce-motion — it is a motor
    // signal, not a visual one, so it aids accessibility rather than
    // duplicating color information.  Fire-and-forget: we do not await the
    // platform acknowledgement because (a) it carries no return value we need,
    // and (b) awaiting a platform channel in a test requires extra pump setup.
    unawaited(HapticFeedback.lightImpact());
    if (!skip) {
      _slideController.reset();
      await _slideController.forward();
    }
    widget.onCorrect();
  }

  /// Handles a wrong-answer tap.
  ///
  /// Plays the shake animation (skipped when reduce-motion is active), then
  /// calls [widget.onWrong].
  Future<void> _handleWrong() async {
    // Read reduce-motion flag synchronously before any await.
    final bool skip = MediaQuery.of(context).disableAnimations;
    if (!skip) {
      _shakeController.reset();
      await _shakeController.forward();
    }
    widget.onWrong();
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bool foreignFirst =
        widget.direction == kPracticeDirectionForeignFirst;
    final int phantomCount = (widget.deckCount >= 3)
        ? 2
        : (widget.deckCount == 2 ? 1 : 0);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Expanded(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                _flipAnimation,
                _slideController,
                _shakeController,
              ]),
              builder: (context, _) {
                // Slide and shake offsets are summed so they can theoretically
                // coexist, though in practice only one plays at a time.
                final double dx = _slideOffset.value + _shakeOffset.value;

                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: Opacity(
                    opacity: _slideFade.value,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // Phantom cards rendered first (behind) so they are
                        // painted below the main card.
                        if (phantomCount >= 2)
                          _PhantomCard(
                            offsetY: _kPhantomOffset * 2,
                            scale: _kPhantomScale2,
                          ),
                        if (phantomCount >= 1)
                          _PhantomCard(
                            offsetY: _kPhantomOffset,
                            scale: _kPhantomScale1,
                          ),
                        // Main card — 3-D flip.
                        _buildFlippingCard(context, foreignFirst),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          // Reveal button (front face) or answer buttons (back face).
          _buildActionRow(context),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// Builds the 3-D rotating card stack (front and back faces).
  Widget _buildFlippingCard(BuildContext context, bool foreignFirst) {
    final double t = _flipAnimation.value;

    final String displayMode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final String? jaReading = ref
        .watch(
          headwordReadingProvider((
            text: widget.entry.headwordText,
            langCode: widget.entry.language,
          )),
        )
        .asData
        ?.value;
    final String? latinReading =
        ref
            .watch(
              headwordRomanizationProvider((
                text: widget.entry.headwordText,
                langCode: widget.entry.language,
              )),
            )
            .asData
            ?.value ??
        (jaReading != null ? kanaToRomaji(jaReading) : null);

    // The front face is "facing" the viewer when t < 0.5;
    // the back face is "facing" the viewer when t >= 0.5.
    return Stack(
      children: [
        if (t < 0.5)
          _animatedFace(
            rotation: t * math.pi,
            child: _FrontCardFace(
              entry: widget.entry,
              foreignFirst: foreignFirst,
              scriptDisplayMode: displayMode,
              jaReading: jaReading,
              latinReading: latinReading,
            ),
          ),
        if (t >= 0.5)
          _animatedFace(
            // Rotates from -π (at t=0.5) to 0 (at t=1.0).
            rotation: (t - 1) * math.pi,
            child: _BackCardFace(
              entry: widget.entry,
              foreignFirst: foreignFirst,
              scriptDisplayMode: displayMode,
              wordDisplayMode:
                  ref.watch(wordDisplayProvider).asData?.value ??
                  kWordDisplayDefault,
              jaReading: jaReading,
              latinReading: latinReading,
            ),
          ),
      ],
    );
  }

  /// Builds the action area below the card.
  ///
  /// Shows a single "Tap to reveal" button on the front face, and "Again" /
  /// "Got it" buttons on the back face.
  Widget _buildActionRow(BuildContext context) {
    if (!widget.flipped) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.tonal(
          onPressed: widget.onFlip,
          child: const Text('Tap to reveal'),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'Again — word not recalled, return to deck',
            child: FilledButton.icon(
              onPressed: _handleWrong,
              style: FilledButton.styleFrom(
                backgroundColor: practiceWrong,
                foregroundColor: practiceOnWrong,
              ),
              icon: const Icon(Icons.refresh),
              label: const Text('Again'),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Semantics(
            label: 'Got it — word recalled correctly',
            child: FilledButton.icon(
              onPressed: _handleCorrect,
              style: FilledButton.styleFrom(
                backgroundColor: practiceCorrect,
                foregroundColor: practiceOnCorrect,
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Got it'),
            ),
          ),
        ),
      ],
    );
  }

  /// Wraps [child] in a perspective-correct Y-axis rotation.
  Widget _animatedFace({required double rotation, required Widget child}) {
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

// ── Phantom card ──────────────────────────────────────────────────────────────

/// A blank, slightly scaled-down card rendered behind the main card to give
/// the visual impression of a deck.
///
/// [offsetY] shifts the card down from the main card's position; [scale]
/// shrinks it uniformly from its center.
class _PhantomCard extends StatelessWidget {
  const _PhantomCard({required this.offsetY, required this.scale});

  final double offsetY;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final Color surface = Theme.of(context).colorScheme.surfaceContainerLow;
    return Positioned.fill(
      top: offsetY,
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.topCenter,
        child: Card(
          elevation: 2,
          color: surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        ),
      ),
    );
  }
}

// ── Front card face ───────────────────────────────────────────────────────────

/// Front face of the flashcard.
///
/// Displays a [LinearGradient] background tinted with the language's accent
/// color, a decorative language motif drawn via [CustomPaint], the word in
/// [kFraunces] serif font, a speaker button, and a "Tap to reveal" hint.
class _FrontCardFace extends StatelessWidget {
  const _FrontCardFace({
    required this.entry,
    required this.foreignFirst,
    required this.scriptDisplayMode,
    this.jaReading,
    this.latinReading,
  });

  /// The vocabulary entry providing the headword and language code.
  final VocabEntry entry;

  /// When true the front shows the foreign headword; when false it shows the
  /// English gloss.
  final bool foreignFirst;

  /// Shared native/Latin/Both display mode.
  final String scriptDisplayMode;

  /// Kana reading for the Japanese headword; null when unavailable or non-ja.
  final String? jaReading;

  /// Latin reading or romanization for the foreign headword.
  final String? latinReading;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final LanguageThemeData langTheme = languageThemeFor(entry.language);
    final Color accent = langTheme.accentColor;
    final String wordText = scriptDisplayText(
      nativeText: entry.headwordText,
      latinText: latinReading,
      displayMode: scriptDisplayMode,
    );
    final String displayText = foreignFirst
        ? wordText
        : (entry.englishGloss.isEmpty ? '—' : entry.englishGloss);
    final String langCode = foreignFirst ? entry.language : 'en';
    final String? latinSubtitle = foreignFirst
        ? scriptDisplaySubtitle(
            nativeText: entry.headwordText,
            latinText: latinReading,
            displayMode: scriptDisplayMode,
          )
        : null;

    // Wrap in Semantics so screen readers announce the face as one unit.
    // Label: "Front: <word>" so the user hears what face they are on and the
    // word they are being tested on, without hearing all child widget labels.
    return Semantics(
      container: true,
      label: 'Front: $displayText',
      child: Card(
        elevation: 6,
        shadowColor: theme.colorScheme.shadow.withAlpha(80),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // ── Gradient background ──────────────────────────────────────────────
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      // Top: accent color at ~24% alpha for subtle branding.
                      accent.withAlpha(60),
                      // Bottom: fully transparent so the card surface shows.
                      accent.withAlpha(0),
                    ],
                  ),
                ),
              ),
            ),
            // ── Language motif (low-alpha decorative background) ──────────────────
            Positioned.fill(
              child: Opacity(
                // Low opacity so the motif is a watermark-style hint, not a
                // competing element.
                opacity: 0.06,
                child: CustomPaint(painter: langTheme.createPainter(accent)),
              ),
            ),
            // ── Card content ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayText,
                            style: theme.textTheme.headlineLarge?.copyWith(
                              fontFamily: kFraunces,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          // Kana/romaji subtitle for Japanese headwords.
                          if (latinSubtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              latinSubtitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SpeakerButton(
                    // TTS speaks the kana reading for Japanese (avoids
                    // misreadings of kanji by the TTS engine).
                    text: (foreignFirst && jaReading != null)
                        ? jaReading!
                        : (foreignFirst
                              ? entry.headwordText
                              : entry.englishGloss),
                    langCode: langCode,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap to reveal',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ), // Semantics
    );
  }
}

// ── Back card face ────────────────────────────────────────────────────────────

/// Back face of the flashcard.
///
/// Displays the English gloss in [kFraunces] [headlineMedium], the sense
/// definition in [bodySmall onSurfaceVariant], and a speaker button.
/// Background is [surfaceContainerLow] for a calm, low-emphasis look.
class _BackCardFace extends StatelessWidget {
  const _BackCardFace({
    required this.entry,
    required this.foreignFirst,
    required this.scriptDisplayMode,
    required this.wordDisplayMode,
    this.jaReading,
    this.latinReading,
  });

  /// The vocabulary entry providing the gloss and sense definition.
  final VocabEntry entry;

  /// Word / Definition vs Word + Definition ([kWordDisplayPair] etc.).
  final String wordDisplayMode;

  /// When true, the back shows the English gloss; when false it shows the
  /// foreign headword.
  final bool foreignFirst;

  /// Shared native/Latin/Both display mode.
  final String scriptDisplayMode;

  /// Kana reading for the Japanese headword; null when unavailable or non-ja.
  final String? jaReading;

  /// Latin reading or romanization for the foreign headword.
  final String? latinReading;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String wordText = scriptDisplayText(
      nativeText: entry.headwordText,
      latinText: latinReading,
      displayMode: scriptDisplayMode,
    );
    final WordMeaning meaning = resolveWordMeaning(
      translation: entry.englishGloss,
      definition: entry.senseDefinition,
      mode: wordDisplayMode,
    );
    final bool isPair = wordDisplayMode == kWordDisplayPair;
    final String displayText = foreignFirst
        ? (meaning.primary ?? '—')
        : wordText;
    // Word + Definition: the side that was NOT the answer is repeated as a
    // context line, so the back is always a complete word/meaning pairing.
    final String? contextLine = !isPair
        ? null
        : (foreignFirst ? wordText : meaning.primary);
    final String? definition = isPair ? meaning.secondary : null;
    final String langCode = foreignFirst ? 'en' : entry.language;
    // TTS speaks kana for Japanese (avoids misreadings of kanji).
    final String speakText = (!foreignFirst && jaReading != null)
        ? jaReading!
        : (foreignFirst ? entry.englishGloss : entry.headwordText);

    final String? latinSubtitle = !foreignFirst
        ? scriptDisplaySubtitle(
            nativeText: entry.headwordText,
            latinText: latinReading,
            displayMode: scriptDisplayMode,
          )
        : null;

    // Build the semantic label for the back face.
    // Format: "Back: <answer>. <context>. <definition>" (parts appended when present).
    // This announces the answer face clearly without exposing every child widget.
    final String semanticsLabel = [
      'Back: $displayText',
      ?contextLine,
      ?definition,
    ].join('. ');

    // Wrap in Semantics so screen readers announce the back face as one unit.
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: Card(
        elevation: 6,
        shadowColor: theme.colorScheme.shadow.withAlpha(80),
        color: theme.colorScheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayText,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontFamily: kFraunces,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      // Kana/romaji subtitle for Japanese (en-first back face).
                      if (latinSubtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          latinSubtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (contextLine != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          contextLine,
                          key: const ValueKey<String>('flashcard-back-context'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (definition != null && definition.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          definition,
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
              const SizedBox(height: 12),
              SpeakerButton(text: speakText, langCode: langCode),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ), // Semantics
    );
  }
}

// ── Shake tween ───────────────────────────────────────────────────────────────

/// A [Tween] that produces a damped horizontal oscillation.
///
/// At animation value 0.0 and 1.0 the output is 0 (card at rest).  Between
/// those values the output oscillates ±[amplitude] with [oscillations]
/// complete sine cycles.  The sin curve starts and ends near zero which makes
/// the shake look natural without an abrupt snap.
class _ShakeTween extends Tween<double> {
  _ShakeTween({required this.amplitude, required this.oscillations})
    : super(begin: 0, end: 0);

  /// Maximum horizontal displacement in logical pixels.
  final double amplitude;

  /// Number of full back-and-forth oscillations.
  final int oscillations;

  @override
  double lerp(double t) {
    // sin(2π * oscillations * t) gives [oscillations] full cycles over t∈[0,1].
    // Multiply by amplitude to scale the displacement.
    return amplitude * math.sin(2 * math.pi * oscillations * t);
  }
}
