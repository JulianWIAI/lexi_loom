/// Winding-path visual for the structured learning path.
///
/// Renders all lessons across all levels as circular nodes arranged in a
/// winding column: nodes alternate left and right, connected by organic curves
/// drawn with [PathNodePainter]. A [PathLevelTrophy] appears after the last
/// lesson of each level.
///
/// The widget is non-scrollable itself; it is inserted into the outer
/// [ListView] of [LearnScreen] and contributes a fixed computed height so the
/// parent can scroll past it.
///
/// **Layout constants** (all in logical pixels):
///   - [_kNodeSpacing]: vertical distance between consecutive node centres (88 dp)
///   - [_kLeftFraction] / [_kRightFraction]: horizontal positions of left/right nodes
///   - [_kTrophySlotHeight]: vertical space reserved for each level trophy (64 dp)
///
/// Architecture position: features/learn/path layer — rendered by [PathSection].
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import '../../../data/repositories/path_progress_repository.dart';
import '../../../ui/theme/category_colors.dart';
import '../lesson/lesson_args.dart';
import '../lesson/lesson_navigation.dart';
import 'learning_path.dart';
import 'path_lesson_node.dart';
import 'path_level.dart';
import 'path_level_trophy.dart';
import 'path_node_painter.dart';
import 'path_unit.dart';

// ── Layout constants ──────────────────────────────────────────────────────────

/// Vertical distance between consecutive node centres.
const double _kNodeSpacing = 88.0;

/// Radius of a node circle (half of [kPathNodeSize]).
const double _kNodeRadius = kPathNodeSize / 2;

/// Fraction of the available width to use as the left edge of a left-side node.
const double _kLeftFraction = 0.12;

/// Fraction of the available width to use as the left edge of a right-side node.
const double _kRightFraction = 0.60;

/// Vertical space (in dp) reserved for a trophy slot between levels.
const double _kTrophySlotHeight = 64.0;

/// Top padding before the first node.
const double _kTopPadding = 24.0;

/// Bottom padding after the last trophy.
const double _kBottomPadding = 24.0;

// ── Public widget ─────────────────────────────────────────────────────────────

/// Winding column of lesson nodes for a [LearningPath].
///
/// Pass [path] and [completedLessons] from [PathSection].  Tapping a node
/// pushes the lesson route via [GoRouter].
class PathWindingView extends StatelessWidget {
  /// Creates the winding path view.
  const PathWindingView({
    super.key,
    required this.path,
    required this.completedLessons,
    required this.language,
    this.pathMode = 'guided',
    this.previewLessonCount,
  });

  /// The structured learning path to render.
  final LearningPath path;

  /// Set of completed lessons used to determine node and line states.
  final Set<LessonKey> completedLessons;

  /// BCP-47 language code forwarded to [LessonArgs].
  final String language;

  /// 'guided' locks lessons whose predecessor is not yet complete.
  /// 'free' opens every lesson unconditionally.
  final String pathMode;

  /// Shows this many lessons starting at the active lesson when non-null.
  ///
  /// When every lesson is complete, the preview shows the final lessons.
  final int? previewLessonCount;

  @override
  Widget build(BuildContext context) {
    final List<_PathItem> allItems = _buildItems(
      path,
      completedLessons,
      language,
      pathMode,
      Theme.of(context).brightness,
    );
    final List<_PathItem> items = previewLessonCount == null
        ? allItems
        : _buildLessonPreview(allItems, previewLessonCount!);
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        return _buildStack(context, items, width);
      },
    );
  }

  // ── Stack builder ────────────────────────────────────────────────────────────

  Widget _buildStack(
    BuildContext context,
    List<_PathItem> items,
    double width,
  ) {
    final List<_PositionedItem> positioned = _layout(items, width);
    if (positioned.isEmpty) return const SizedBox.shrink();

    // Total canvas height: last item's y + nodeRadius + bottom padding.
    final double totalHeight =
        positioned.last.y + _kNodeRadius + _kBottomPadding;

    // Collect all lesson node centres in order for the line painter.
    final List<Offset> centers = positioned
        .whereType<_PositionedLesson>()
        .map((p) => Offset(p.cx, p.y))
        .toList();

    // Build per-segment accent colors.  Segment i runs from lesson node i to
    // lesson node i+1; we use the destination node's unit accent color so the
    // thread "arrives" at each node in its own hue.
    final List<_PositionedLesson> lessonNodes = positioned
        .whereType<_PositionedLesson>()
        .toList();
    final List<Color> segmentColors = [
      for (int i = 0; i < lessonNodes.length - 1; i++)
        lessonNodes[i + 1].item.accentColor,
    ];

    final ThemeData theme = Theme.of(context);

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ── Lines layer (behind everything) ───────────────────────────────
          Positioned.fill(
            child: CustomPaint(
              painter: PathNodePainter(
                centers: centers,
                nodeStates: lessonNodes.map((node) => node.item.state).toList(),
                nodeRadius: _kNodeRadius,
                segmentColors: segmentColors,
                pendingColor: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          // ── Nodes and trophies ────────────────────────────────────────────
          for (final _PositionedItem p in positioned)
            _buildPositioned(context, p),
        ],
      ),
    );
  }

  /// Wraps a [_PositionedItem] in a [Positioned] widget.
  Widget _buildPositioned(BuildContext context, _PositionedItem p) {
    if (p is _PositionedLesson) {
      return Positioned(
        left: p.left,
        top: p.y - _kNodeRadius,
        child: PathLessonNode(
          lessonNumber: p.globalNumber,
          state: p.item.state,
          accentColor: p.item.accentColor,
          locked: p.item.locked,
          tooltip: p.item.description,
          semanticLabel: p.item.locked
              ? 'Lesson ${p.globalNumber}, locked'
              : 'Lesson ${p.globalNumber}, ${_stateLabel(p.item.state)}',
          // In guided mode locked lessons cannot be opened until the previous
          // lesson is completed.  onTap becomes null so taps are ignored.
          onTap: p.item.locked ? null : () => pushLesson(context, p.item.args),
        ),
      );
    }
    if (p is _PositionedTrophy) {
      return Positioned(
        left: 0,
        right: 0,
        top: p.y - _kTrophySlotHeight / 2,
        height: _kTrophySlotHeight,
        child: PathLevelTrophy(level: p.item.level, lit: p.item.lit),
      );
    }
    return const SizedBox.shrink();
  }

  // ── Layout ────────────────────────────────────────────────────────────────

  /// Assigns y coordinates and x positions to all [_PathItem]s.
  ///
  /// Lessons alternate left/right by global lesson index (even = left,
  /// odd = right).  Trophies are centred.  Lessons advance [_kNodeSpacing]
  /// per slot; trophies advance [_kTrophySlotHeight].
  List<_PositionedItem> _layout(List<_PathItem> items, double width) {
    final List<_PositionedItem> result = [];
    double y = _kTopPadding + _kNodeRadius;

    for (final _PathItem item in items) {
      if (item is _LessonItem) {
        final bool isLeft = (item.globalNumber - 1).isEven;
        final double left = isLeft
            ? width * _kLeftFraction
            : width * _kRightFraction;
        result.add(
          _PositionedLesson(
            item: item,
            y: y,
            left: left,
            cx: left + _kNodeRadius, // centre x in canvas coordinates
            globalNumber: item.globalNumber,
          ),
        );
        y += _kNodeSpacing;
      } else if (item is _TrophyItem) {
        // Trophy sits between the last lesson of one level and the first of
        // the next; use half the spacing above and half below.
        result.add(_PositionedTrophy(item: item, y: y));
        y += _kTrophySlotHeight;
      }
    }
    return result;
  }

  // ── Item builder (static; no Flutter dependency) ─────────────────────────

  /// Flattens [path] into an ordered list of [_LessonItem]s and [_TrophyItem]s.
  ///
  /// The first incomplete lesson receives [LessonNodeState.next]; all earlier
  /// lessons are [LessonNodeState.completed]; all later ones are
  /// [LessonNodeState.notStarted].
  static List<_PathItem> _buildItems(
    LearningPath path,
    Set<LessonKey> completedLessons,
    String language,
    String pathMode,
    Brightness brightness,
  ) {
    final List<_PathItem> items = [];
    bool nextAssigned = false;
    int globalLessonNumber = 0;
    // Previous lesson's completion state, used for guided-mode lock check.
    // A lesson is locked when the previous lesson exists and is not done.
    bool previousDone = true;

    for (final PathLevel level in path.levels) {
      for (final PathUnit unit in level.units) {
        for (final lesson in unit.lessons) {
          globalLessonNumber++;
          final Color categoryAccent = unit.categoryKey != null
              ? CategoryAccent.of(unit.categoryKey!).colorFor(brightness)
              : CategoryAccent.fallback.colorFor(brightness);
          // Every five lessons shifts very slightly toward its surface, giving
          // long trails a quiet rhythm without introducing another semantic
          // state or a hard-to-read color.
          final int tonalBatch = ((globalLessonNumber - 1) ~/ 5) % 3;
          final Color accentTone = Color.lerp(
            categoryAccent,
            brightness == Brightness.dark
                ? const Color(0xFF0D1510)
                : Colors.white,
            tonalBatch * 0.045,
          )!;
          final LessonKey key = LessonKey(
            language: language,
            level: level.number,
            unitKey: unit.key,
            lessonIndex: lesson.index,
          );
          final bool done = completedLessons.contains(key);

          final LessonNodeState state;
          if (done) {
            state = LessonNodeState.completed;
          } else if (!nextAssigned) {
            state = LessonNodeState.next;
            nextAssigned = true;
          } else {
            state = LessonNodeState.notStarted;
          }

          // Guided mode: lock any lesson whose predecessor is not yet done
          // (and that itself is not done).  Free mode: never lock.
          final bool locked = pathMode == 'guided' && !done && !previousDone;

          items.add(
            _LessonItem(
              args: LessonArgs(
                language: language,
                level: level.number,
                unitKey: unit.key,
                unitName: unit.name,
                lessonIndex: lesson.index,
                words: lesson.words,
              ),
              globalNumber: globalLessonNumber,
              state: state,
              accentColor: accentTone,
              locked: locked,
              description: lesson.description,
            ),
          );
          previousDone = done;
        }
      }

      // Determine whether the whole level is complete for the trophy.
      final int totalInLevel = level.units.fold(
        0,
        (s, u) => s + u.lessons.length,
      );
      final int doneInLevel = completedLessons
          .where((k) => k.language == language && k.level == level.number)
          .length;

      items.add(
        _TrophyItem(
          level: level.number,
          lit: doneInLevel >= totalInLevel && totalInLevel > 0,
        ),
      );
    }
    return items;
  }

  /// Selects a compact sequence beginning at the next incomplete lesson.
  ///
  /// If the path is complete, the preview instead shows its final lessons.
  static List<_PathItem> _buildLessonPreview(
    List<_PathItem> items,
    int lessonCount,
  ) {
    final List<_LessonItem> lessons = items.whereType<_LessonItem>().toList();
    if (lessons.isEmpty || lessonCount <= 0) return const [];

    final int activeIndex = lessons.indexWhere(
      (lesson) => lesson.state == LessonNodeState.next,
    );
    final int startIndex = activeIndex >= 0
        ? activeIndex
        : (lessons.length > lessonCount ? lessons.length - lessonCount : 0);
    return lessons.skip(startIndex).take(lessonCount).toList();
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Returns a short English label for [state] used in semantic strings.
  static String _stateLabel(LessonNodeState state) => switch (state) {
    LessonNodeState.completed => 'completed',
    LessonNodeState.next => 'start next',
    LessonNodeState.notStarted => 'not started',
  };
}

// ── Private data classes ──────────────────────────────────────────────────────

/// Base class for items in the flat path item list.
sealed class _PathItem {}

/// One lesson in the flat item list.
final class _LessonItem extends _PathItem {
  _LessonItem({
    required this.args,
    required this.globalNumber,
    required this.state,
    required this.accentColor,
    this.locked = false,
    this.description = '',
  });

  final LessonArgs args;

  /// 1-based position within the path, preserved when a preview is sliced.
  final int globalNumber;

  final LessonNodeState state;
  final Color accentColor;

  /// True when guided mode locks this lesson until its predecessor is done.
  final bool locked;

  /// Short "UnitName: w1, w2, w3 and N more" description for tooltip.
  final String description;
}

/// A level-completion trophy in the flat item list.
final class _TrophyItem extends _PathItem {
  _TrophyItem({required this.level, required this.lit});

  final int level;
  final bool lit;
}

/// Base class for items with computed layout positions.
sealed class _PositionedItem {
  const _PositionedItem(this.y);

  /// Centre y coordinate within the [Stack].
  final double y;
}

/// A laid-out lesson node.
final class _PositionedLesson extends _PositionedItem {
  const _PositionedLesson({
    required this.item,
    required double y,
    required this.left,
    required this.cx,
    required this.globalNumber,
  }) : super(y);

  final _LessonItem item;

  /// Left edge of the node's bounding box.
  final double left;

  /// Centre x coordinate (left + nodeRadius).
  final double cx;

  /// 1-based global lesson sequence number.
  final int globalNumber;
}

/// A laid-out trophy.
final class _PositionedTrophy extends _PositionedItem {
  const _PositionedTrophy({required this.item, required double y}) : super(y);

  final _TrophyItem item;
}
