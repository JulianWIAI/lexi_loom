/// Riverpod notifier that holds the compare tray state.
///
/// The tray stores up to [kCompareMaxWords] entries in memory (not persisted;
/// it does not need to survive an app restart per CLAUDE.md §10b).  Widgets
/// add and remove [CompareEntry] objects via the public methods.
///
/// Architecture position: features/compare layer — watched by [CompareTrayBar]
/// and [CompareScreen]; mutated by [WordDetailScreen].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart' show kCompareMaxWords;
import 'compare_entry.dart';

/// Immutable state for the compare tray.
///
/// [entries] is an unmodifiable list with at most [kCompareMaxWords] items.
class CompareTrayState {
  /// Creates the tray state.
  const CompareTrayState({this.entries = const []});

  /// The words currently in the tray (order = insertion order).
  final List<CompareEntry> entries;

  /// True when the tray has reached [kCompareMaxWords] entries.
  bool get isFull => entries.length >= kCompareMaxWords;

  /// True when [text]+[dictLang] is already in the tray.
  bool contains(String text, String dictLang) =>
      entries.any((e) => e.text == text && e.dictLang == dictLang);
}

/// Notifier that manages the compare tray.
class CompareTrayNotifier extends Notifier<CompareTrayState> {
  @override
  CompareTrayState build() => const CompareTrayState();

  /// Adds [entry] to the tray and returns true.
  ///
  /// Returns false without mutating state when:
  ///   - the tray is already full ([kCompareMaxWords] entries), or
  ///   - an identical entry is already present.
  bool add(CompareEntry entry) {
    if (state.isFull) return false;
    if (state.contains(entry.text, entry.dictLang)) return false;
    state = CompareTrayState(
      entries: List.unmodifiable([...state.entries, entry]),
    );
    return true;
  }

  /// Removes [entry] from the tray (no-op if not present).
  void remove(CompareEntry entry) {
    state = CompareTrayState(
      entries: List.unmodifiable(
        state.entries.where((e) => e != entry).toList(),
      ),
    );
  }

  /// Removes all entries from the tray.
  void clear() => state = const CompareTrayState();
}

/// Provider for the compare tray.
///
/// Usage:
/// ```dart
/// final tray = ref.watch(compareTrayProvider);
/// ref.read(compareTrayProvider.notifier).add(entry);
/// ```
final compareTrayProvider =
    NotifierProvider<CompareTrayNotifier, CompareTrayState>(
      CompareTrayNotifier.new,
    );
