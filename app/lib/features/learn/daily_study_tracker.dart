/// Root lifecycle observer that records active foreground study time.
///
/// Architecture position: features/learn layer — wraps the app router from
/// [LexiLoomApp] so timing remains independent of the current route.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/daily_study_provider.dart';

/// Flush interval for a running foreground session.
const Duration kDailyStudyFlushInterval = Duration(seconds: 15);

/// Tracks time only while the app lifecycle is resumed.
class DailyStudyTracker extends ConsumerStatefulWidget {
  /// Creates a tracker around [child].
  const DailyStudyTracker({
    required this.child,
    this.flushInterval = kDailyStudyFlushInterval,
    this.clock,
    super.key,
  });

  /// Application widget whose foreground lifetime is observed.
  final Widget child;

  /// Persistence interval, overridable for focused widget tests.
  final Duration flushInterval;

  /// Optional clock source for deterministic lifecycle tests.
  final DateTime Function()? clock;

  @override
  ConsumerState<DailyStudyTracker> createState() => _DailyStudyTrackerState();
}

class _DailyStudyTrackerState extends ConsumerState<DailyStudyTracker>
    with WidgetsBindingObserver {
  Timer? _flushTimer;
  DateTime? _foregroundStartedAt;
  int _remainderMilliseconds = 0;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _foregroundStartedAt = _now();
    }
    _flushTimer = Timer.periodic(widget.flushInterval, (_) => _flush());
  }

  @override
  void didUpdateWidget(DailyStudyTracker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flushInterval != widget.flushInterval) {
      _flushTimer?.cancel();
      _flushTimer = Timer.periodic(widget.flushInterval, (_) => _flush());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foregroundStartedAt ??= _now();
    } else {
      _flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flushTimer?.cancel();
    super.dispose();
  }

  /// Persists complete elapsed seconds and anchors the next interval.
  void _flush() {
    final DateTime? startedAt = _foregroundStartedAt;
    if (startedAt == null) return;
    final DateTime now = _now();
    final int elapsedMilliseconds =
        now.difference(startedAt).inMilliseconds + _remainderMilliseconds;
    final int elapsed = elapsedMilliseconds ~/ Duration.millisecondsPerSecond;
    _remainderMilliseconds =
        elapsedMilliseconds % Duration.millisecondsPerSecond;
    _foregroundStartedAt =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
            WidgetsBinding.instance.lifecycleState == null
        ? now
        : null;
    if (elapsed <= 0) return;
    unawaited(ref.read(dailyStudyProvider.notifier).addSeconds(elapsed));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
