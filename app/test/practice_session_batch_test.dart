/// Tests practice batching, SRS updates, and full-cycle replay.
///
/// Uses an in-memory user database so no filesystem or platform services are
/// involved.
library;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/data/repositories/drift_vocab_repository.dart';
import 'package:lexi_loom/data/settings_providers.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/practice/practice_session_args.dart';
import 'package:lexi_loom/features/practice/practice_session_notifier.dart';
import 'package:lexi_loom/features/practice/practice_session_state.dart';
import 'package:lexi_loom/services/settings_service.dart';

void main() {
  for (final int cap in kPracticeCapOptions) {
    test('cap $cap loads the next unreviewed SRS batch', () async {
      final UserDatabase db = UserDatabase.forTesting(NativeDatabase.memory());
      final DriftVocabRepository repo = DriftVocabRepository(db);
      await _addWords(repo, 35);
      final ProviderContainer container = await _createContainer(repo, cap);
      addTearDown(() {
        container.dispose();
        db.close();
      });

      final PracticeSessionState first = await container.read(
        practiceSessionProvider.future,
      );
      expect(first.batchSize, cap);
      expect(first.items, hasLength(cap));
      final Set<int> firstIds = first.items
          .map((item) => item.entry.id)
          .toSet();

      await _answerCurrentBatch(container, first.items.length);

      final List<VocabEntry> savedFirst = await repo.findByWord(
        'de',
        first.items.first.entry.headwordText,
      );
      expect(savedFirst.single.box, 1);
      expect(savedFirst.single.lastReviewedAt, isNotNull);

      await container.read(practiceSessionProvider.notifier).restart();
      final PracticeSessionState next = container
          .read(practiceSessionProvider)
          .requireValue;
      expect(next.items, hasLength(35 - cap < cap ? 35 - cap : cap));
      expect(
        next.items.map((item) => item.entry.id).toSet().intersection(firstIds),
        isEmpty,
      );
    });
  }

  test(
    'full cycle replays only after its remaining batch is complete',
    () async {
      final UserDatabase db = UserDatabase.forTesting(NativeDatabase.memory());
      final DriftVocabRepository repo = DriftVocabRepository(db);
      await _addWords(repo, 12);
      final ProviderContainer container = await _createContainer(repo, 10);
      addTearDown(() {
        container.dispose();
        db.close();
      });

      final PracticeSessionState first = await container.read(
        practiceSessionProvider.future,
      );
      final List<int> firstIds = first.items
          .map((item) => item.entry.id)
          .toList();
      await _answerCurrentBatch(container, first.items.length);

      await container.read(practiceSessionProvider.notifier).restart();
      final PracticeSessionState remaining = container
          .read(practiceSessionProvider)
          .requireValue;
      expect(remaining.items, hasLength(2));
      expect(
        remaining.items
            .map((item) => item.entry.id)
            .toSet()
            .intersection(firstIds.toSet()),
        isEmpty,
      );

      await _answerCurrentBatch(container, remaining.items.length);
      await container.read(practiceSessionProvider.notifier).restart();
      final PracticeSessionState replay = container
          .read(practiceSessionProvider)
          .requireValue;
      expect(replay.items.map((item) => item.entry.id), firstIds);
    },
  );

  test('legacy unsupported batch cap falls back to the default', () async {
    SharedPreferences.setMockInitialValues({kPrefPracticeCap: 50});
    final SettingsService settings = SettingsService(
      await SharedPreferences.getInstance(),
    );

    expect(settings.getPracticeCap(), kPracticeCapDefault);
  });
}

Future<void> _addWords(DriftVocabRepository repo, int count) async {
  for (int index = 0; index < count; index++) {
    await repo.add(
      language: 'de',
      headwordText: 'Wort $index',
      lemmaId: index + 1,
      englishGloss: 'word $index',
    );
  }
}

Future<ProviderContainer> _createContainer(
  DriftVocabRepository repo,
  int cap,
) async {
  SharedPreferences.setMockInitialValues({
    kPrefPracticeCap: cap,
    kPrefPracticeMode: kPracticeModeFlashcard,
    kPrefPracticeDirection: kPracticeDirectionForeignFirst,
  });
  final SharedPreferences preferences = await SharedPreferences.getInstance();
  return ProviderContainer(
    overrides: [
      practiceSessionArgsProvider.overrideWithValue(
        const PracticeSessionArgs(language: 'de'),
      ),
      vocabRepositoryProvider.overrideWithValue(repo),
      settingsServiceProvider.overrideWith(
        (ref) async => SettingsService(preferences),
      ),
    ],
  );
}

Future<void> _answerCurrentBatch(
  ProviderContainer container,
  int itemCount,
) async {
  for (int index = 0; index < itemCount; index++) {
    await container
        .read(practiceSessionProvider.notifier)
        .answerFlashcard(true);
  }
}
