/// Tests for persisted daily goals, foreground-time tracking and progress.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/daily_study_provider.dart';
import 'package:lexi_loom/features/learn/daily_study_progress.dart';
import 'package:lexi_loom/features/learn/daily_study_tracker.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/settings_service.dart';

/// Returns the same local-day key persisted by [SettingsService].
String _dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('daily goal defaults to 15 and persists a selected preset', () async {
    final SettingsService service = await SettingsService.create();
    expect(service.getDailyMinuteGoal(), 15);

    await service.setDailyMinuteGoal(30);
    expect((await SettingsService.create()).getDailyMinuteGoal(), 30);
  });

  test('daily study time resets on a new local calendar day', () async {
    final SettingsService service = await SettingsService.create();
    final DateTime dayOne = DateTime(2026, 3, 10, 9);
    final DateTime dayTwo = DateTime(2026, 3, 11, 8);

    expect(await service.addDailyStudySeconds(70, dayOne), 70);
    expect(service.getDailyStudySeconds(dayOne), 70);
    expect(service.getDailyStudySeconds(dayTwo), 0);
    expect(await service.addDailyStudySeconds(10, dayTwo), 10);
  });

  testWidgets('progress card shows calm completion at the daily target', (
    tester,
  ) async {
    final DateTime now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      kPrefDailyMinuteGoal: 15,
      kPrefDailyStudyDate: _dayKey(now),
      kPrefDailyStudySeconds: 900,
    });
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: DailyStudyProgress()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('15 / 15 min · Goal met'), findsOneWidget);
    final LinearProgressIndicator indicator = tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(indicator.value, 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tracker accrues while resumed and pauses while backgrounded', (
    tester,
  ) async {
    DateTime clock = DateTime(2026, 3, 10, 12);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: DailyStudyTracker(
            flushInterval: const Duration(milliseconds: 50),
            clock: () => clock,
            child: const SizedBox(),
          ),
        ),
      ),
    );
    clock = clock.add(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 50));
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(DailyStudyTracker)),
    );
    await tester.pumpAndSettle();
    final int whileResumed =
        container.read(dailyStudyProvider).asData?.value.seconds ?? 0;
    expect(whileResumed, greaterThan(0));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    final int pausedAt =
        container.read(dailyStudyProvider).asData?.value.seconds ?? 0;
    clock = clock.add(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      container.read(dailyStudyProvider).asData?.value.seconds ?? 0,
      pausedAt,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
}
