/// Accessibility tests for SettingsScreen icon-only controls.
///
/// Verifies that every icon that carries no visible text label also has:
///   - a [Tooltip] whose message comes from the ARB file (so long-press and
///     hover show human-readable text), and
///   - a [Icon.semanticLabel] so screen-readers can announce the control name.
///
/// Tested controls:
///   - Theme SegmentedButton: three segments (System/Light/Dark), each using an
///     icon with [Icon.semanticLabel] and wrapped in [Tooltip].
///   - Font-size reset [IconButton]: tooltip = "Reset to default".
///
/// Provider override: [packManagerProvider] uses [StubPackManagerNotifier]
/// backed by in-memory fixture databases.  SharedPreferences is mocked empty
/// so all settings take their default values.
///
/// Architecture position: test layer — not part of the production build.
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

import 'fixtures/db_builder.dart';
import 'fixtures/stub_pack_manager.dart';

void main() {
  late Database baseDb;
  late Database packEn;
  late Database packDe;
  late Database packEs;
  late PackManager pm;

  setUp(() {
    SharedPreferences.setMockInitialValues({});

    baseDb = DbBuilder.buildFromFixture('base');
    packEn = DbBuilder.buildFromFixture('pack_en');
    packDe = DbBuilder.buildFromFixture('pack_de');
    packEs = DbBuilder.buildFromFixture('pack_es');

    pm = PackManager.forTest(
      baseDb: baseDb,
      packDbs: {'en': packEn, 'de': packDe, 'es': packEs},
      availableLanguages: const [],
    );
  });

  tearDown(() {
    packEs.close();
    packDe.close();
    packEn.close();
    baseDb.close();
  });

  // Helper: pump SettingsScreen with English localizations.
  Widget buildSettings() => ProviderScope(
    overrides: [
      packManagerProvider.overrideWith(() => StubPackManagerNotifier(pm)),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsScreen(),
    ),
  );

  group('SettingsScreen icon-only controls — tooltips and semantics', () {
    testWidgets('theme segment icons each have a tooltip from the ARB file', (
      tester,
    ) async {
      await tester.pumpWidget(buildSettings());
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Scroll moderately to bring the Display section (Theme + Font) into the
      // viewport.  A -5000 drag was used previously but the settings list grew
      // (TTS / Compare / Developer sections were added after this test), so
      // -5000 now overshoots the Display section and virtualizes it out of the
      // widget tree.  -500 dp is enough to clear the Language / Vocabulary
      // sections while keeping Display visible.
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();

      // Tooltip.message comes from l10n.settingsThemeSystem/Light/Dark.
      expect(find.byTooltip('System'), findsOneWidget);
      expect(find.byTooltip('Light'), findsOneWidget);
      expect(find.byTooltip('Dark'), findsOneWidget);
    });

    testWidgets('font-size reset IconButton has a tooltip from the ARB file', (
      tester,
    ) async {
      await tester.pumpWidget(buildSettings());
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Same scroll as above: bring Display into view without overshooting.
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();

      // Tooltip.message comes from l10n.settingsFontSizeReset.
      expect(find.byTooltip('Reset to default'), findsOneWidget);
    });

    testWidgets(
      'theme segment icons carry a semanticLabel for screen readers',
      (tester) async {
        // ensureSemantics must be disposed before the test ends — addTearDown
        // fires after the framework's end-of-test checks, so dispose inline.
        final SemanticsHandle handle = tester.ensureSemantics();

        await tester.pumpWidget(buildSettings());
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // See tooltip test above: -500 brings Display into view without
        // virtualizing it.
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await tester.pumpAndSettle();

        // Icon.semanticLabel values are announced by screen readers.
        // find.bySemanticsLabel searches semantics nodes; findsWidgets because
        // the button tree may expose the node under multiple merge points.
        expect(find.bySemanticsLabel('System'), findsWidgets);
        expect(find.bySemanticsLabel('Light'), findsWidgets);
        expect(find.bySemanticsLabel('Dark'), findsWidgets);

        handle.dispose();
      },
    );
  });
}
