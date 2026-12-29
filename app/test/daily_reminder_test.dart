/// Widget tests for calm daily-reminder permission handling.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:lexi_loom/data/pack_manager.dart';
import 'package:lexi_loom/data/pack_manager_provider.dart';
import 'package:lexi_loom/features/settings/settings_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/notification_service.dart';
import 'package:lexi_loom/services/notification_service_provider.dart';

import 'fixtures/db_builder.dart';
import 'fixtures/stub_pack_manager.dart';

/// Notification fake that records scheduling and can deny permission.
class _FakeNotificationService implements NotificationService {
  _FakeNotificationService({required this.permissionGranted});

  final bool permissionGranted;
  int scheduleCalls = 0;
  int cancelCalls = 0;

  @override
  Future<void> cancelReminder() async => cancelCalls++;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> scheduleDailyReminder({
    required int hour,
    required int minute,
  }) async {
    scheduleCalls++;
  }
}

void main() {
  testWidgets('denied reminder permission stays off and explains why', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final Database base = DbBuilder.buildFromFixture('base');
    final Database pack = DbBuilder.buildFromFixture('pack_en');
    addTearDown(base.close);
    addTearDown(pack.close);
    final PackManager manager = PackManager.forTest(
      baseDb: base,
      packDbs: {'en': pack},
      availableLanguages: const [],
    );
    final _FakeNotificationService notifications = _FakeNotificationService(
      permissionGranted: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          packManagerProvider.overrideWith(
            () => StubPackManagerNotifier(manager),
          ),
          notificationServiceProvider.overrideWithValue(notifications),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Daily practice reminder'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final SwitchListTile toggle = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Daily practice reminder'),
    );
    expect(toggle.value, isFalse);

    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Daily practice reminder'),
    );
    await tester.pumpAndSettle();

    expect(notifications.scheduleCalls, 0);
    expect(
      find.text('Notifications are not enabled. Your reminder remains off.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
