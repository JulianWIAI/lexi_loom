/// Widget test for the speech-model list entries for the four new languages.
///
/// The fake manager avoids filesystem and download access while preserving
/// the same status values that the screen renders from the real notifier.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/features/settings/speech_models_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';
import 'package:lexi_loom/services/speech_model_manager.dart';
import 'package:lexi_loom/services/speech_model_manager_provider.dart';
import 'package:lexi_loom/services/speech_model_status.dart';

/// Creates the downloadable statuses used by the speech-model screen test.
class _FakeSpeechModelManager extends SpeechModelManagerNotifier {
  @override
  Map<String, SpeechModelStatus> build() => {
    for (final String code in ['zh', 'vi', 'ru'])
      code: const SpeechModelStatus(
        stage: SpeechModelStage.notDownloaded,
        approxBytes: 40 * 1024 * 1024,
      ),
  };
}

/// Runs the speech-model screen test.
void main() {
  testWidgets('lists zh, ko, vi, and ru with honest availability status', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechModelManagerProvider.overrideWith(_FakeSpeechModelManager.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SpeechModelsScreen(),
        ),
      ),
    );

    const List<({String name, String status})> expected = [
      (name: 'Chinese', status: '~40 MB · not downloaded'),
      (name: 'Korean', status: 'No offline model available'),
      (name: 'Vietnamese', status: '~40 MB · not downloaded'),
      (name: 'Russian', status: '~40 MB · not downloaded'),
    ];
    for (final entry in expected) {
      await tester.scrollUntilVisible(find.text(entry.name), 250);
      final Finder tile = find.ancestor(
        of: find.text(entry.name),
        matching: find.byType(ListTile),
      );
      expect(find.text(entry.name), findsOneWidget);
      expect(
        find.descendant(of: tile, matching: find.text(entry.status)),
        findsOneWidget,
      );
    }
  });
}
