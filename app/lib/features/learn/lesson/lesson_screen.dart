/// Stub lesson screen for the structured learning path.
///
/// Displays a loading indicator while the full lesson UI is being built in
/// Item 3.  The AppBar already shows the unit name and lesson number so the
/// user can verify navigation is working.
///
/// Architecture position: features/learn/lesson layer — routed to by
/// [kRouteLesson] in router.dart.
library;

import 'package:flutter/material.dart';

import 'lesson_args.dart';

/// Full-screen lesson view reached by tapping a [PathLessonTile].
///
/// This is a placeholder that will be replaced in Item 3 with the
/// interactive learn/quiz flow.
class LessonScreen extends StatelessWidget {
  /// Creates the lesson screen.
  const LessonScreen({super.key, required this.args});

  /// All data needed to run this lesson, passed via [GoRouterState.extra].
  final LessonArgs args;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Shows "Body · Lesson 2" style title so navigation can be verified
        // before the full lesson UI is implemented.
        title: Text('${args.unitName} · Lesson ${args.lessonIndex + 1}'),
      ),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}
