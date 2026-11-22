/// Per-character statistics for the kana trainer.
///
/// Tracks correct and wrong answer counts for one kana character so the
/// trainer can identify weak characters and repeat them more often.
///
/// Architecture position: data/models layer — stored by [KanaStatsRepository].
library;

import 'package:flutter/foundation.dart';

/// Immutable per-character stats record.
@immutable
class KanaCharStats {
  /// Creates a stats record with [correct] and [wrong] counts.
  const KanaCharStats({this.correct = 0, this.wrong = 0});

  /// Builds a [KanaCharStats] from a JSON map stored in SharedPreferences.
  factory KanaCharStats.fromJson(Map<String, dynamic> json) => KanaCharStats(
    correct: (json['correct'] as int?) ?? 0,
    wrong: (json['wrong'] as int?) ?? 0,
  );

  /// Number of times the character was answered correctly.
  final int correct;

  /// Number of times the character was answered incorrectly.
  final int wrong;

  /// Total attempts for this character.
  int get total => correct + wrong;

  /// Error rate in [0, 1].  Returns 0 when [total] is 0.
  double get errorRate => total == 0 ? 0.0 : wrong / total;

  /// Whether this character is considered weak (error rate > 30 %).
  ///
  /// A character is marked weak only once it has at least two attempts, so
  /// a single wrong answer on a first try does not immediately flag it.
  bool get isWeak => total >= 2 && errorRate > 0.30;

  /// Returns a copy with one more correct answer recorded.
  KanaCharStats withCorrect() =>
      KanaCharStats(correct: correct + 1, wrong: wrong);

  /// Returns a copy with one more wrong answer recorded.
  KanaCharStats withWrong() =>
      KanaCharStats(correct: correct, wrong: wrong + 1);

  /// Serialises to a JSON map for SharedPreferences storage.
  Map<String, dynamic> toJson() => {'correct': correct, 'wrong': wrong};

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KanaCharStats &&
          correct == other.correct &&
          wrong == other.wrong;

  @override
  int get hashCode => Object.hash(correct, wrong);

  @override
  String toString() => 'KanaCharStats(correct: $correct, wrong: $wrong)';
}
