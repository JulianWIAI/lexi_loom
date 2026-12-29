/// Repository for persisting per-character kana trainer statistics.
///
/// Statistics are stored in SharedPreferences as a single JSON map keyed by
/// character string: `{"あ": {"correct": 5, "wrong": 1}, ...}`.  The key is
/// [kKanaStatsKey].
///
/// Architecture position: data/repositories layer — consumed by
/// [KanaTrainerNotifier] in the kana-trainer feature.
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/kana_char_stats.dart';
import '../models/kana_entry.dart';

/// SharedPreferences key for the kana stats JSON map.
const String kKanaStatsKey = 'kana_stats';

/// Repository that reads and writes kana character stats to SharedPreferences.
class KanaStatsRepository {
  /// Creates the repository backed by [prefs].
  const KanaStatsRepository(this._prefs);

  final SharedPreferences _prefs;

  /// Factory that opens SharedPreferences and returns an instance.
  static Future<KanaStatsRepository> create() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return KanaStatsRepository(prefs);
  }

  // ── Read ──────────────────────────────────────────────────────────────────

  /// Returns the stats map for all characters that have been practised.
  ///
  /// Characters that have never been practised are absent from the map;
  /// callers should treat a missing key as [KanaCharStats()].
  Map<String, KanaCharStats> getAll() {
    final String? raw = _prefs.getString(kKanaStatsKey);
    if (raw == null) return {};
    final Map<String, dynamic> decoded =
        jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (k, v) => MapEntry(k, KanaCharStats.fromJson(v as Map<String, dynamic>)),
    );
  }

  /// Returns stats for a single [character], or empty stats if unseen.
  KanaCharStats getFor(String character) =>
      getAll()[character] ?? const KanaCharStats();

  /// Returns entries from [all] whose stats qualify as weak.
  ///
  /// A character is weak when [KanaCharStats.isWeak] is true.
  List<KanaEntry> weakEntries(List<KanaEntry> all) {
    final Map<String, KanaCharStats> stats = getAll();
    return all
        .where((e) => (stats[e.character] ?? const KanaCharStats()).isWeak)
        .toList();
  }

  // ── Write ─────────────────────────────────────────────────────────────────

  /// Records [correct] or wrong for [character] and persists immediately.
  Future<void> record(String character, {required bool correct}) async {
    final Map<String, KanaCharStats> all = getAll();
    final KanaCharStats prev = all[character] ?? const KanaCharStats();
    all[character] = correct ? prev.withCorrect() : prev.withWrong();
    await _prefs.setString(
      kKanaStatsKey,
      jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  /// Clears all stored stats.
  Future<void> clearAll() => _prefs.remove(kKanaStatsKey);
}

/// Provider for [KanaStatsRepository].
///
/// The repository is a [FutureProvider] because [SharedPreferences.getInstance]
/// is asynchronous on first access.
final kanaStatsRepositoryProvider = FutureProvider<KanaStatsRepository>(
  (ref) => KanaStatsRepository.create(),
);
