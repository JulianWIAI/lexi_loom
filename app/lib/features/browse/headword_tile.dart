/// Widget that displays one headword entry in the Browse list.
///
/// Shows the headword text in body-large style. When the headword has more
/// than one part of speech, small POS labels are shown below the main text.
/// Uses [ListTile] to ensure a minimum 48 dp touch target (Material spec).
///
/// ## Double-navigation guard
///
/// Two guards prevent duplicate pushes from rapid taps:
///   1. [_navigating] flag — set synchronously on the first tap (before any
///      await), cleared when the route that contains this tile becomes current
///      again (e.g. the user presses Back).  Blocks taps in the same frame or
///      before go_router has had a chance to push the new route.
///   2. [ModalRoute.isCurrent] check — catches taps that arrive after the
///      route is pushed but before [_navigating] is reset.
///
/// Architecture position: features/browse layer — rendered by [BrowseScreen]'s
/// [ListView.builder] and by [CategoryDetailScreen].
library;

import 'package:flutter/material.dart';

import '../../data/models/headword.dart';

/// List tile for one headword in the A-Z browse list.
class HeadwordTile extends StatefulWidget {
  /// Creates a headword tile.
  ///
  /// [headword] provides the display text, POS list and core flag.
  /// [onTap] is called when the user taps the tile.
  /// [onLongPress] is an optional callback for long-press actions (e.g.
  /// "Add to vocabulary").  When null, long-press is not handled.
  const HeadwordTile({
    super.key,
    required this.headword,
    required this.onTap,
    this.onLongPress,
  });

  /// The headword to display.
  final Headword headword;

  /// Callback invoked when the tile is tapped.
  final VoidCallback onTap;

  /// Optional callback invoked on a long-press.
  final VoidCallback? onLongPress;

  @override
  State<HeadwordTile> createState() => _HeadwordTileState();
}

class _HeadwordTileState extends State<HeadwordTile> {
  /// True while the detail route is being pushed or is on top of this tile's
  /// route.  Set synchronously at tap time so rapid taps in the same frame are
  /// blocked immediately — before go_router has updated [ModalRoute.isCurrent].
  bool _navigating = false;

  /// Resets [_navigating] when the tile's route becomes current again (e.g.
  /// after the user presses Back on the detail screen).
  ///
  /// [didChangeDependencies] is called whenever an [InheritedWidget] the widget
  /// depends on changes.  [ModalRoute] is an [InheritedWidget], so this fires
  /// when the route stack changes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_navigating && (ModalRoute.of(context)?.isCurrent ?? true)) {
      setState(() => _navigating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    // Build the optional subtitle only when there are multiple POS entries.
    Widget? subtitle;
    if (widget.headword.posList.length > 1) {
      subtitle = Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Wrap(
          spacing: 4,
          children: [
            for (final String pos in widget.headword.posList)
              Text(
                pos,
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      );
    }

    return Semantics(
      label: widget.headword.posList.length > 1
          ? '${widget.headword.text}, ${widget.headword.posList.join(', ')}'
          : widget.headword.text,
      button: true,
      child: ListTile(
        title: Text(widget.headword.text, style: textTheme.bodyLarge),
        subtitle: subtitle,
        onTap: () {
          // Guard 1: flag set synchronously — blocks same-frame rapid taps.
          if (_navigating) return;
          // Guard 2: route check — blocks taps after the route is pushed.
          if (ModalRoute.of(context)?.isCurrent == false) return;
          setState(() => _navigating = true);
          widget.onTap();
        },
        onLongPress: widget.onLongPress,
        dense: false,
      ),
    );
  }
}
