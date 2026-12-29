/// Responsive card for one translation-history entry.
///
/// Resolves exact-word readings from language packs and applies the shared
/// Native / Latin / Both display preference to each side independently.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../data/models/translation_entry.dart';
import '../../data/script_display_provider.dart';
import '../../l10n/app_localizations.dart';
import '../history/history_date_format.dart';
import '../history/recall_time_label.dart';
import '../word_detail/latin_reading.dart';
import '../word_detail/script_display.dart';

/// Languages whose native scripts benefit from stacked Both-mode readings.
const Set<String> _kNonLatinScriptLanguages = {'ja', 'zh', 'ko', 'ru'};

/// Card showing a source and translated text from history.
class TranslationHistoryCard extends ConsumerWidget {
  /// Creates a card for [entry].
  const TranslationHistoryCard({required this.entry, this.onRemove, super.key});

  /// Translation-history data to display.
  final TranslationEntry entry;

  /// Called when the user chooses to remove this single history entry.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String mode =
        ref.watch(scriptDisplayProvider).asData?.value ?? kScriptDisplayBoth;
    final String? sourceLatin = watchLatinReading(
      ref,
      entry.sourceText,
      entry.fromLang,
    );
    final String? targetLatin = watchLatinReading(
      ref,
      entry.translatedText,
      entry.toLang,
    );
    final String sourceText = scriptDisplayText(
      nativeText: entry.sourceText,
      latinText: sourceLatin,
      displayMode: mode,
    );
    final String targetText = scriptDisplayText(
      nativeText: entry.translatedText,
      latinText: targetLatin,
      displayMode: mode,
    );
    final String? sourceSubtitle = scriptDisplaySubtitle(
      nativeText: entry.sourceText,
      latinText: sourceLatin,
      displayMode: mode,
    );
    final String? targetSubtitle = scriptDisplaySubtitle(
      nativeText: entry.translatedText,
      latinText: targetLatin,
      displayMode: mode,
    );
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      color: colors.surfaceContainerHighest,
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${entry.fromLang} → ${entry.toLang}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  historyTimeLabel(
                    Localizations.localeOf(context).toLanguageTag(),
                    entry.timestamp,
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: MaterialLocalizations.of(context)
                        .deleteButtonTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: onRemove,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              recallTimeLabel(AppLocalizations.of(context), entry.timestamp),
              style: textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool stackSides =
                    mode == kScriptDisplayBoth &&
                        (_kNonLatinScriptLanguages.contains(entry.fromLang) ||
                            _kNonLatinScriptLanguages.contains(entry.toLang)) ||
                    !_sidesFitHorizontally(
                      context,
                      constraints.maxWidth,
                      sourceText,
                      sourceSubtitle,
                      targetText,
                      targetSubtitle,
                      textTheme.bodyMedium,
                      textTheme.bodySmall,
                    );

                if (!stackSides) {
                  return Row(
                    key: const ValueKey('translation-history-horizontal'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _textSide(
                          sourceText,
                          sourceSubtitle,
                          textTheme,
                          colors,
                          stacked: false,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text('→', style: textTheme.bodyMedium),
                      ),
                      Expanded(
                        child: _textSide(
                          targetText,
                          targetSubtitle,
                          textTheme,
                          colors,
                          stacked: false,
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  key: const ValueKey('translation-history-stacked'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _textSide(
                      sourceText,
                      sourceSubtitle,
                      textTheme,
                      colors,
                      stacked: true,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Center(
                        child: Text(
                          '→',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    _textSide(
                      targetText,
                      targetSubtitle,
                      textTheme,
                      colors,
                      stacked: true,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  bool _sidesFitHorizontally(
    BuildContext context,
    double width,
    String source,
    String? sourceSubtitle,
    String target,
    String? targetSubtitle,
    TextStyle? primaryStyle,
    TextStyle? subtitleStyle,
  ) {
    final TextDirection direction = Directionality.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double sourceWidth = math.max(
      _measureWidth(source, primaryStyle, direction, scaler),
      sourceSubtitle == null
          ? 0
          : _measureWidth(sourceSubtitle, subtitleStyle, direction, scaler),
    );
    final double targetWidth = math.max(
      _measureWidth(target, primaryStyle, direction, scaler),
      targetSubtitle == null
          ? 0
          : _measureWidth(targetSubtitle, subtitleStyle, direction, scaler),
    );
    final double arrowWidth = _measureWidth(
      '→',
      primaryStyle,
      direction,
      scaler,
    );
    final double sideWidth = (width - arrowWidth - 32) / 2;
    return sideWidth > 0 &&
        sourceWidth <= sideWidth &&
        targetWidth <= sideWidth;
  }

  double _measureWidth(
    String text,
    TextStyle? style,
    TextDirection direction,
    TextScaler scaler,
  ) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  Widget _textSide(
    String primary,
    String? subtitle,
    TextTheme textTheme,
    ColorScheme colors, {
    required bool stacked,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          primary,
          maxLines: stacked ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium,
        ),
        if (subtitle != null)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
