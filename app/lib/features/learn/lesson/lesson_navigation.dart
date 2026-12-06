/// Single call-site for pushing the lesson route.
///
/// Every path entry point (winding-view node, lesson tile, Continue button)
/// must call [pushLesson] so that all navigation goes through the named route
/// builder in router.dart, which wraps [LessonScreen] in a [ProviderScope]
/// that overrides both [lessonArgsProvider] and [lessonFlowProvider].
///
/// Architecture position: features/learn/lesson layer.
library;

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants.dart';
import 'lesson_args.dart';

/// Pushes the lesson route with [args] onto the navigation stack.
///
/// Never navigate to the lesson screen via [Navigator.push] or any other
/// method: bypassing the named route skips the [ProviderScope] override and
/// causes an [UnimplementedError] when [LessonFlowNotifier] reads
/// [lessonArgsProvider] from the outer container where it is not overridden.
void pushLesson(BuildContext context, LessonArgs args) {
  context.pushNamed(kRouteLesson, extra: args);
}
