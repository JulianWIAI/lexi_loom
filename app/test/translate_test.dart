/// Unit tests for [TranslationHistoryNotifier].
///
/// Tests verify: initial state is empty, add() prepends, add() caps at 20,
/// and clear() resets to empty. Uses [ProviderContainer] to test the notifier
/// directly without widgets.
///
/// Architecture position: test layer.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/models/translation_entry.dart';
import 'package:lexi_loom/features/translate/translation_history_notifier.dart';

/// Creates a [TranslationEntry] with the given [sourceText] and dummy values
/// for the other fields, to keep test setup concise.
TranslationEntry _entry(String sourceText) => TranslationEntry(
  sourceText: sourceText,
  translatedText: 'translated:$sourceText',
  fromLang: 'en',
  toLang: 'de',
  timestamp: DateTime(2026, 1, 1),
);

void main() {
  group('TranslationHistoryNotifier', () {
    test('starts empty', () {
      // A ProviderContainer creates an isolated Riverpod scope for the test.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(translationHistoryProvider);
      expect(state.entries, isEmpty);
    });

    test('add() prepends an entry', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(translationHistoryProvider.notifier).add(_entry('hello'));
      container.read(translationHistoryProvider.notifier).add(_entry('world'));

      final entries = container.read(translationHistoryProvider).entries;
      // Most-recently added entry is first.
      expect(entries.length, 2);
      expect(entries.first.sourceText, 'world');
      expect(entries[1].sourceText, 'hello');
    });

    test('add() caps history at 20 entries', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Add 21 entries; the 21st is the most recent.
      for (int i = 1; i <= 21; i++) {
        container
            .read(translationHistoryProvider.notifier)
            .add(_entry('word$i'));
      }

      final entries = container.read(translationHistoryProvider).entries;
      // Length must not exceed 20.
      expect(entries.length, 20);
      // The last added entry ('word21') must be first (prepend semantics).
      expect(entries.first.sourceText, 'word21');
    });

    test('clear() resets history to empty', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(translationHistoryProvider.notifier).add(_entry('hello'));
      container.read(translationHistoryProvider.notifier).clear();

      expect(container.read(translationHistoryProvider).entries, isEmpty);
    });

    test('remove() deletes only the selected entry', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final TranslationEntry first = _entry('hello');
      final TranslationEntry second = _entry('hello');
      final TranslationHistoryNotifier notifier = container.read(
        translationHistoryProvider.notifier,
      );
      notifier
        ..add(first)
        ..add(second)
        ..remove(first);

      expect(container.read(translationHistoryProvider).entries, [second]);
    });
  });
}
