/// Kana trainer screen — three-phase practice session for hiragana and katakana.
///
/// Phase setup: the user picks mode (typing/choice), script filter, and the
/// weak-only flag, then presses Start.
/// Phase session: one character is shown at a time; the user types romaji or
/// picks from four distractor choices.  Wrong answers are re-added to the queue
/// so every character must be answered correctly at least once.
/// Phase summary: score and options to restart or leave.
///
/// Architecture position: features/learn/kana layer — pushed from [LearnScreen]
/// via [kRouteKanaTrainer].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/kana_entry.dart';
import '../../../l10n/app_localizations.dart';
import '../../../ui/theme/app_colors.dart';
import '../../browse/language_motif_painter.dart';
import 'kana_card_painter.dart';
import 'kana_trainer_notifier.dart';
import 'kana_trainer_state.dart';
import 'sakura_painter.dart';

/// Full-screen kana practice session driven by [KanaTrainerNotifier].
class KanaTrainerScreen extends ConsumerStatefulWidget {
  /// Creates the kana trainer screen.
  const KanaTrainerScreen({super.key});

  @override
  ConsumerState<KanaTrainerScreen> createState() => _KanaTrainerScreenState();
}

class _KanaTrainerScreenState extends ConsumerState<KanaTrainerScreen> {
  /// Current setup selections — initialised from notifier state so preferences
  /// persist between sessions.
  String _mode = 'typing';
  String _script = 'hiragana';
  bool _weakOnly = false;

  /// Maximum initial queue size per session.  0 = all matching characters.
  int _sessionLength = 20;

  /// Text field controller for typing mode answers.
  final TextEditingController _typingController = TextEditingController();

  /// The character the user selected in choice mode (null before answering).
  String? _selectedChoice;

  @override
  void initState() {
    super.initState();
    // Seed setup controls from the last-used session values.
    final KanaTrainerState initial = ref.read(kanaTrainerNotifierProvider);
    _mode = initial.mode;
    _script = initial.script;
    _weakOnly = initial.weakOnly;
    _sessionLength = initial.sessionLength;
  }

  @override
  void dispose() {
    _typingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context)!;
    final KanaTrainerState state = ref.watch(kanaTrainerNotifierProvider);
    final KanaTrainerNotifier notifier = ref.read(
      kanaTrainerNotifierProvider.notifier,
    );

    // During a session, intercept the system/AppBar back action and return to
    // the setup view rather than popping the KanaTrainerScreen route entirely.
    return PopScope(
      canPop: state.phase != KanaTrainerPhase.session,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop && state.phase == KanaTrainerPhase.session) {
          notifier.resetToSetup();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.kanaTrainerTitle),
          actions: state.phase == KanaTrainerPhase.session
              ? [
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Center(
                      child: Text(
                        l10n.kanaTrainerProgress(
                          state.correctCount,
                          state.totalInSession,
                        ),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ]
              : null,
        ),
        body: switch (state.phase) {
          KanaTrainerPhase.setup => _buildSetup(context, l10n, notifier),
          KanaTrainerPhase.session => _buildSession(
            context,
            l10n,
            state,
            notifier,
          ),
          KanaTrainerPhase.summary => _buildSummary(
            context,
            l10n,
            state,
            notifier,
          ),
        },
      ),
    );
  }

  // ── Setup phase ──────────────────────────────────────────────────────────────

  Widget _buildSetup(
    BuildContext context,
    AppLocalizations l10n,
    KanaTrainerNotifier notifier,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionLabel(l10n.kanaTrainerModeLabel),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(l10n.kanaTrainerTyping),
              selected: _mode == 'typing',
              onSelected: (_) => setState(() => _mode = 'typing'),
            ),
            ChoiceChip(
              label: Text(l10n.kanaTrainerChoice),
              selected: _mode == 'choice',
              onSelected: (_) => setState(() => _mode = 'choice'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SectionLabel(l10n.kanaTrainerScriptLabel),
        Wrap(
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
            ChoiceChip(
              label: Text(l10n.kanaTrainerBoth),
              selected: _script == 'both',
              onSelected: (_) => setState(() => _script = 'both'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          title: Text(l10n.kanaTrainerWeakOnly),
          subtitle: Text(l10n.kanaTrainerWeakOnlyHint),
          value: _weakOnly,
          onChanged: (v) => setState(() => _weakOnly = v),
          contentPadding: EdgeInsets.zero,
        ),
        const SizedBox(height: 16),
        _SectionLabel(l10n.kanaTrainerSessionLengthLabel),
        Wrap(
          spacing: 8,
          children: [
            for (final int len in const [10, 20, 50])
              ChoiceChip(
                label: Text(l10n.kanaTrainerSessionCards(len)),
                selected: _sessionLength == len,
                onSelected: (_) => setState(() => _sessionLength = len),
              ),
            ChoiceChip(
              label: Text(l10n.kanaTrainerSessionAll),
              selected: _sessionLength == 0,
              onSelected: (_) => setState(() => _sessionLength = 0),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => notifier.startSession(
            mode: _mode,
            script: _script,
            weakOnly: _weakOnly,
            sessionLength: _sessionLength,
          ),
          child: Text(l10n.kanaTrainerStart),
        ),
      ],
    );
  }

  // ── Session phase ─────────────────────────────────────────────────────────────

  Widget _buildSession(
    BuildContext context,
    AppLocalizations l10n,
    KanaTrainerState state,
    KanaTrainerNotifier notifier,
  ) {
    final KanaEntry card = state.current!;
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // ── Character card ─────────────────────────────────────────────────
          Card(
            color: lightBackground,
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Warm-paper texture drawn at very low opacity behind the
                  // character so the card feels like a physical study card.
                  Positioned.fill(
                    child: CustomPaint(
                      painter: KanaCardPaperPainter(
                        Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: state.mode == 'typing'
                        ? Text(
                            card.character,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontSize: 72,
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.kanaTrainerWhichCharacter(card.romaji),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleLarge,
                              ),
                              if (card.romajiVariants.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '(${card.romajiVariants.join(', ')})',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  // Hanko seal stamp — appears in the top-right corner only
                  // after the user answers correctly.
                  if (state.answered && state.lastCorrect)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Semantics(
                        label: 'Correct',
                        child: const SizedBox(
                          width: 56,
                          height: 56,
                          child: CustomPaint(painter: HankoSealPainter()),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // ── Answer area ────────────────────────────────────────────────────
          if (state.mode == 'typing')
            _TypingArea(
              controller: _typingController,
              enabled: !state.answered,
              l10n: l10n,
              onCheck: () => notifier.checkTyping(_typingController.text),
            )
          else
            _ChoiceArea(
              choices: state.choices,
              correct: card,
              answered: state.answered,
              selectedCharacter: _selectedChoice,
              onSelect: (entry) {
                setState(() => _selectedChoice = entry.character);
                notifier.selectChoice(entry);
              },
            ),

          const SizedBox(height: 16),

          // ── Feedback row ──────────────────────────────────────────────────
          if (state.answered)
            _FeedbackRow(
              correct: state.lastCorrect,
              expectedRomaji: card.romaji,
              l10n: l10n,
              theme: theme,
            ),

          const Spacer(),

          // ── Next button ───────────────────────────────────────────────────
          if (state.answered)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  _typingController.clear();
                  setState(() => _selectedChoice = null);
                  notifier.next();
                },
                child: Text(l10n.kanaTrainerNext),
              ),
            ),
        ],
      ),
    );
  }

  // ── Summary phase ─────────────────────────────────────────────────────────────

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    KanaTrainerState state,
    KanaTrainerNotifier notifier,
  ) {
    final ThemeData theme = Theme.of(context);

    // Stack: sakura decoration fills the entire screen behind the centred
    // summary content so the celebration feel doesn't overflow any container.
    return Stack(
      fit: StackFit.expand,
      children: [
        const CustomPaint(painter: SakuraPainter()),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.kanaTrainerSummaryTitle,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.kanaTrainerScore(
                    state.correctCount,
                    state.totalInSession,
                  ),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _typingController.clear();
                        _selectedChoice = null;
                      });
                      notifier.resetToSetup();
                    },
                    child: Text(l10n.kanaTrainerPracticeAgain),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => context.pop(),
                    child: Text(l10n.kanaTrainerDone),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Private helper widgets ─────────────────────────────────────────────────────

/// Bold primary-colour label used above each setup section.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

/// Typing input field plus the Check button.
///
/// Disabled while [enabled] is false (after the answer has been evaluated).
class _TypingArea extends StatelessWidget {
  const _TypingArea({
    required this.controller,
    required this.enabled,
    required this.l10n,
    required this.onCheck,
  });

  final TextEditingController controller;
  final bool enabled;
  final AppLocalizations l10n;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: controller,
        enabled: enabled,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: l10n.kanaTrainerTypingHint,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: enabled ? (_) => onCheck() : null,
      ),
      if (enabled) ...[
        const SizedBox(height: 8),
        FilledButton(onPressed: onCheck, child: Text(l10n.kanaTrainerCheck)),
      ],
    ],
  );
}

/// Four character-choice buttons for choice mode.
///
/// After answering, the correct button turns green and the wrong selection
/// turns red; the other buttons remain neutral.  To satisfy WCAG color-not-
/// sole-signal requirements, a small icon is also shown in the bottom-right
/// corner of the relevant tile after answering.  Each tile is wrapped in a
/// [Semantics] node so screen readers announce the character, its romaji,
/// and the result.
class _ChoiceArea extends StatelessWidget {
  const _ChoiceArea({
    required this.choices,
    required this.correct,
    required this.answered,
    required this.selectedCharacter,
    required this.onSelect,
  });

  final List<KanaEntry> choices;
  final KanaEntry correct;
  final bool answered;

  /// The character the user tapped, or null before answering.
  final String? selectedCharacter;

  final ValueChanged<KanaEntry> onSelect;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: choices.map((entry) {
        final bool isCorrect = entry.character == correct.character;
        final bool wasSelected = entry.character == selectedCharacter;

        Color? bgColor;
        if (answered) {
          if (isCorrect) {
            bgColor = theme.colorScheme.secondaryContainer;
          } else if (wasSelected) {
            bgColor = theme.colorScheme.errorContainer;
          }
        }

        // Build the accessibility label for this tile.
        // Unanswered: "[character], [romaji]"
        // Correct tile: "[character], [romaji], correct answer"
        // Wrong-selection tile: "[character], [romaji], your selection, wrong answer"
        final String semanticsLabel = answered
            ? (isCorrect
                  ? '${entry.character}, ${entry.romaji}, correct answer'
                  : wasSelected
                  ? '${entry.character}, ${entry.romaji}, your selection, wrong answer'
                  : '${entry.character}, ${entry.romaji}')
            : '${entry.character}, ${entry.romaji}';

        // Each choice tile is a 88×88 dp rounded square with a seigaiha
        // pattern at very low opacity behind the character, so the Japanese
        // identity of the screen is reinforced without distracting from the
        // answer choice.
        return Semantics(
          label: semanticsLabel,
          // After answering, tiles are no longer interactive — exclude the
          // button role so assistive tech does not announce them as buttons.
          button: !answered,
          // Suppress child semantics so the tile announces as one unit.
          excludeSemantics: true,
          child: SizedBox(
            width: 88,
            height: 88,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Material(
                color: bgColor ?? theme.colorScheme.secondaryContainer,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Seigaiha wave-scale pattern at alpha 16 — barely visible,
                    // just enough to give each tile texture.
                    Positioned.fill(
                      child: CustomPaint(
                        painter: JapaneseMotifPainter(
                          theme.colorScheme.onSurface.withAlpha(16),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: answered ? null : () => onSelect(entry),
                      child: Center(
                        child: Text(
                          entry.character,
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                    ),
                    // ── Feedback icon (color-not-sole-signal fix) ──────────────
                    // After answering, a small icon in the bottom-right corner
                    // provides a non-color signal: check for the correct tile,
                    // cancel for the wrong selection.  This satisfies WCAG 1.4.1
                    // (Use of Color) without cluttering the unanswered state.
                    if (answered && isCorrect)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Icon(
                          Icons.check_circle_outline,
                          size: 20,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    if (answered && wasSelected && !isCorrect)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Icon(
                          Icons.cancel_outlined,
                          size: 20,
                          color: theme.colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// One-line feedback row shown after the user has answered.
///
/// Displays a check or cross icon, a correct/wrong label, and — for wrong
/// answers — the expected romaji.
class _FeedbackRow extends StatelessWidget {
  const _FeedbackRow({
    required this.correct,
    required this.expectedRomaji,
    required this.l10n,
    required this.theme,
  });

  final bool correct;
  final String expectedRomaji;
  final AppLocalizations l10n;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(
        correct ? Icons.check_circle_outline : Icons.cancel_outlined,
        color: correct ? theme.colorScheme.secondary : theme.colorScheme.error,
      ),
      const SizedBox(width: 8),
      Text(
        correct ? l10n.kanaTrainerCorrectBanner : l10n.kanaTrainerWrongBanner,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: correct
              ? theme.colorScheme.secondary
              : theme.colorScheme.error,
        ),
      ),
      if (!correct) ...[
        const SizedBox(width: 8),
        Text(
          l10n.kanaTrainerExpected(expectedRomaji),
          style: theme.textTheme.bodyMedium,
        ),
      ],
    ],
  );
}
