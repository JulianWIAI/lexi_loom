/// Circular node widget representing one lesson in the winding path view.
///
/// Four visual states are supported:
///   - [LessonNodeState.completed]: accent-coloured fill, check-mark icon,
///     full progress ring.
///   - [LessonNodeState.next]: accent-coloured fill, play icon, pulsing
///     breathing animation. Respects [MediaQueryData.disableAnimations].
///   - [LessonNodeState.notStarted]: grey surface fill, lesson number, no ring.
///   - locked ([PathLessonNode.locked] == true): muted grey surface fill with
///     ONLY a lock icon — no lesson number is shown, since the content is
///     inaccessible until the predecessor is completed.
///
/// The outer diameter is [kPathNodeSize].  A [CircularProgressIndicator] ring
/// (strokeWidth 3.5 dp) sits at the perimeter; the inner circle is
/// [kPathNodeSize] − 9 dp.
///
/// Architecture position: features/learn/path layer — rendered by
/// [PathWindingView].
library;

import 'package:flutter/material.dart';

import '../../../core/constants.dart';

/// Possible visual states for a [PathLessonNode].
enum LessonNodeState {
  /// The lesson has been completed successfully.
  completed,

  /// This is the next lesson to start (highlighted with a pulse animation).
  next,

  /// The lesson has not been started yet.
  notStarted,
}

/// Circular node representing one lesson in the winding learning path.
///
/// Pass [lessonNumber] as the 1-based global sequence number shown inside
/// not-started nodes.  [accentColor] should come from [CategoryAccent.of]
/// for the unit's category key so nodes reflect their topic colour.
class PathLessonNode extends StatefulWidget {
  /// Creates a lesson node.
  const PathLessonNode({
    super.key,
    required this.lessonNumber,
    required this.state,
    required this.accentColor,
    required this.semanticLabel,
    this.onTap,
    this.locked = false,
    this.tooltip,
  });

  /// 1-based global lesson number, displayed inside not-started nodes.
  final int lessonNumber;

  /// Visual state controlling colour, icon and animation.
  final LessonNodeState state;

  /// Accent colour derived from the unit's category.  Used for the node body
  /// and the progress ring when [state] is not [LessonNodeState.notStarted].
  final Color accentColor;

  /// Accessibility label read by screen readers.
  final String semanticLabel;

  /// Called when the user taps the node.
  final VoidCallback? onTap;

  /// When true the node shows only a lock icon (muted grey) and taps are
  /// disabled.  The lesson number is hidden to make clear that the content
  /// is inaccessible until the predecessor is completed.
  final bool locked;

  /// Optional tooltip text shown on long-press/hover.  Used to surface the
  /// lesson description (unit name + word preview) without opening the lesson.
  final String? tooltip;

  @override
  State<PathLessonNode> createState() => _PathLessonNodeState();
}

class _PathLessonNodeState extends State<PathLessonNode>
    with SingleTickerProviderStateMixin {
  /// Drives the gentle scale pulse for the [LessonNodeState.next] state.
  late final AnimationController _controller;

  /// Scale animation: a restrained 1.0 ↔ 1.04 breath.
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _scale = Tween<double>(
      begin: 1.0,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(PathLessonNode old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) _syncAnimation();
  }

  /// Starts or stops the pulse based on the current state and reduce-motion
  /// preference.
  void _syncAnimation() {
    if (widget.state == LessonNodeState.next &&
        !MediaQuery.of(context).disableAnimations) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // ── Resolve colors and center child from state ──────────────────────────
    final Color ringColor;
    final Color bodyColor;
    final Widget centerChild;
    final double ringValue; // progress ring fill fraction (0.0 or 1.0)

    // Locked state overrides all visual state: show only a lock icon on a
    // muted surface so the user clearly sees the lesson is inaccessible.
    if (widget.locked) {
      ringColor = theme.colorScheme.outlineVariant;
      bodyColor = theme.colorScheme.surfaceContainerHigh;
      ringValue = 0.0;
      centerChild = Icon(
        Icons.lock_outline,
        size: 18,
        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
        semanticLabel: null,
      );
    } else {
      switch (widget.state) {
        case LessonNodeState.completed:
          ringColor = widget.accentColor;
          bodyColor = widget.accentColor;
          ringValue = 1.0;
          centerChild = const Icon(
            Icons.check_rounded,
            size: 22,
            color: Colors.white,
            semanticLabel: null,
          );
        case LessonNodeState.next:
          ringColor = widget.accentColor;
          bodyColor = Color.lerp(
            widget.accentColor,
            theme.colorScheme.surface,
            0.08,
          )!;
          ringValue = 0.0; // ring track visible but not filled
          centerChild = const Icon(
            Icons.play_arrow_rounded,
            size: 24,
            color: Colors.white,
            semanticLabel: null,
          );
        case LessonNodeState.notStarted:
          ringColor = theme.colorScheme.outlineVariant;
          bodyColor = theme.colorScheme.surfaceContainerHigh;
          ringValue = 0.0;
          centerChild = Text(
            '${widget.lessonNumber}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          );
      }
    }

    Widget node = SizedBox(
      width: kPathNodeSize,
      height: kPathNodeSize,
      child: Semantics(
        label: widget.semanticLabel,
        button: widget.onTap != null,
        excludeSemantics: true,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Outer progress ring drawn with CircularProgressIndicator.
            // value=1.0 → full ring (completed); value=0.0 → track only.
            SizedBox(
              width: kPathNodeSize,
              height: kPathNodeSize,
              child: CircularProgressIndicator(
                value: ringValue,
                strokeWidth: 3.5,
                color: ringColor,
                backgroundColor: theme.colorScheme.outlineVariant.withValues(
                  alpha: 0.25,
                ),
                strokeCap: StrokeCap.round,
              ),
            ),
            // Inner filled circle (node body).
            GestureDetector(
              onTap: widget.onTap,
              child: Container(
                width: kPathNodeSize - 9,
                height: kPathNodeSize - 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: bodyColor,
                  boxShadow: widget.state != LessonNodeState.notStarted
                      ? [
                          BoxShadow(
                            color: widget.accentColor.withValues(alpha: 0.30),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(child: centerChild),
              ),
            ),
          ],
        ),
      ),
    );

    // Wrap in a ScaleTransition for the restrained "next" breathing animation.
    // Locked nodes never pulse regardless of their underlying state.
    if (widget.state == LessonNodeState.next && !widget.locked) {
      node = ScaleTransition(scale: _scale, child: node);
    }

    // When a tooltip is provided, wrap so the description is discoverable.
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      node = Tooltip(message: widget.tooltip!, child: node);
    }

    return node;
  }
}
