/// Custom [ThemeExtension] carrying semantic colors not in Material 3's
/// [ColorScheme].
///
/// Access via [Theme.of(context).extension<AppColorExtension>()!].
///
/// ## Tokens
/// - [gold]: rewards only — streaks, trophies, level completions.
///   Never use for text or interactive controls; always pair with an icon or
///   label (never color alone for accessibility).
/// - [practiceCorrect] / [practiceOnCorrect]: correct-answer feedback.
/// - [practiceWrong] / [practiceOnWrong]: wrong-answer feedback.
///
/// Architecture position: ui/theme layer — added to [ThemeData.extensions]
/// by [AppTheme].
library;

import 'package:flutter/material.dart';

/// Semantic color tokens that extend [ColorScheme].
@immutable
class AppColorExtension extends ThemeExtension<AppColorExtension> {
  /// Creates the extension.
  const AppColorExtension({
    required this.gold,
    required this.practiceCorrect,
    required this.practiceOnCorrect,
    required this.practiceWrong,
    required this.practiceOnWrong,
  });

  /// Gold used for rewards (streaks, trophies, level completions).
  final Color gold;

  /// Background for correct-answer feedback chips and buttons.
  final Color practiceCorrect;

  /// Text/icon color on [practiceCorrect] backgrounds.
  final Color practiceOnCorrect;

  /// Background for wrong-answer feedback chips and buttons.
  final Color practiceWrong;

  /// Text/icon color on [practiceWrong] backgrounds.
  final Color practiceOnWrong;

  /// Light mode defaults.
  static const AppColorExtension light = AppColorExtension(
    gold: Color(0xFFE9B44C),          // kGold
    practiceCorrect: Color(0xFF2E7D32),
    practiceOnCorrect: Color(0xFFFFFFFF),
    practiceWrong: Color(0xFFB02A3A),  // kGarnet
    practiceOnWrong: Color(0xFFFFFFFF),
  );

  /// Dark mode defaults — gold reads well on dark surfaces; no adjustment.
  static const AppColorExtension dark = AppColorExtension(
    gold: Color(0xFFE9B44C),          // kGold
    practiceCorrect: Color(0xFF2E7D32),
    practiceOnCorrect: Color(0xFFFFFFFF),
    practiceWrong: Color(0xFFB02A3A),  // kGarnet
    practiceOnWrong: Color(0xFFFFFFFF),
  );

  @override
  AppColorExtension copyWith({
    Color? gold,
    Color? practiceCorrect,
    Color? practiceOnCorrect,
    Color? practiceWrong,
    Color? practiceOnWrong,
  }) => AppColorExtension(
    gold: gold ?? this.gold,
    practiceCorrect: practiceCorrect ?? this.practiceCorrect,
    practiceOnCorrect: practiceOnCorrect ?? this.practiceOnCorrect,
    practiceWrong: practiceWrong ?? this.practiceWrong,
    practiceOnWrong: practiceOnWrong ?? this.practiceOnWrong,
  );

  @override
  AppColorExtension lerp(AppColorExtension? other, double t) {
    if (other == null) return this;
    return AppColorExtension(
      gold: Color.lerp(gold, other.gold, t)!,
      practiceCorrect: Color.lerp(practiceCorrect, other.practiceCorrect, t)!,
      practiceOnCorrect:
          Color.lerp(practiceOnCorrect, other.practiceOnCorrect, t)!,
      practiceWrong: Color.lerp(practiceWrong, other.practiceWrong, t)!,
      practiceOnWrong:
          Color.lerp(practiceOnWrong, other.practiceOnWrong, t)!,
    );
  }
}
