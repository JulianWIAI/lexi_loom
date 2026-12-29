/// Root MediaQuery that applies the user's font scale and stays live.
///
/// Architecture position: core layer — wrapped around [MaterialApp.router] in
/// app.dart.
library;

import 'package:flutter/widgets.dart';

/// Provides a [MediaQuery] that follows the window's real metrics while
/// overriding only the text scale.
///
/// A one-off `MediaQueryData.fromView` snapshot would go stale: status-bar and
/// cutout insets that arrive after the first frame, or change on rotation or
/// folding, would never reach the screens, leaving headers and back buttons
/// under the status bar. [MediaQuery.fromView] subscribes to those changes.
class AppMediaQuery extends StatelessWidget {
  /// Creates the wrapper; [fontScale] is the user's text scale factor.
  const AppMediaQuery({
    super.key,
    required this.fontScale,
    required this.child,
  });

  /// Linear text scale applied to every descendant.
  final double fontScale;

  /// The app subtree.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.fromView(
      view: View.of(context),
      child: Builder(
        // Re-read the live data here and change only the text scale.
        builder: (BuildContext inner) => MediaQuery(
          data: MediaQuery.of(inner)
              .copyWith(textScaler: TextScaler.linear(fontScale)),
          child: child,
        ),
      ),
    );
  }
}
