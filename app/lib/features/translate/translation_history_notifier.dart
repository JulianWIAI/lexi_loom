/// Riverpod notifier that holds the in-memory translation history (§3B).
///
/// The history is kept only for the current session — it is not persisted to
/// disk. It stores at most 20 entries in reverse-chronological order (newest
/// first), which is enough for the history ExpansionTile on TranslateScreen.
///
/// Architecture position: features/translate layer — provider exported here,
/// consumed by TranslateScreen.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/translation_entry.dart';

// ── State ─────────────────────────────────────────────────────────────────────

/// Immutable state for [TranslationHistoryNotifier].
///
/// Wraps the entry list in a class so it can be extended later (e.g. with a
/// loading or error flag) without changing the provider's value type.
class TranslationHistoryState {
  /// Creates the state with the given [entries].
  ///
  /// Defaults to an empty list on first build.
  const TranslationHistoryState({this.entries = const []});

  /// Completed translations, newest first. Never exceeds 20 items.
  final List<TranslationEntry> entries;
}

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Maximum number of entries kept in the history.
const int _kMaxHistory = 20;

/// Manages the in-memory translation history.
///
/// Provides [add] (prepend + cap at 20) and [clear] mutations.
/// Extending [Notifier] rather than [StateNotifier] is the Riverpod 2+
/// recommended style: [build] returns the initial state, and mutations call
/// [state] setter directly.
class TranslationHistoryNotifier extends Notifier<TranslationHistoryState> {
  @override
  TranslationHistoryState build() => const TranslationHistoryState();

  /// Prepends [entry] to the history, discarding the oldest entry when the
  /// list would exceed [_kMaxHistory] items.
  void add(TranslationEntry entry) {
    final List<TranslationEntry> next = [entry, ...state.entries];
    // Cap the list to avoid unbounded memory growth within the session.
    state = TranslationHistoryState(
      entries: next.length > _kMaxHistory
          ? next.sublist(0, _kMaxHistory)
          : next,
    );
  }

  /// Removes the exact [entry] instance while retaining all other entries.
  ///
  /// [TranslationEntry] does not define value equality, so identity matching
  /// prevents two identical translations produced at different times from
  /// removing the wrong row.
  void remove(TranslationEntry entry) {
    state = TranslationHistoryState(
      entries: [
        for (final TranslationEntry candidate in state.entries)
          if (!identical(candidate, entry)) candidate,
      ],
    );
  }

  /// Removes all entries from the history.
  void clear() => state = const TranslationHistoryState();
}

// ── Provider ──────────────────────────────────────────────────────────────────

/// Provides the [TranslationHistoryNotifier] and its [TranslationHistoryState].
///
/// A [NotifierProvider] is used so callers can both watch the state
/// (via [ref.watch]) and call mutations (via [ref.read(...).notifier]).
final translationHistoryProvider =
    NotifierProvider<TranslationHistoryNotifier, TranslationHistoryState>(
      TranslationHistoryNotifier.new,
    );
