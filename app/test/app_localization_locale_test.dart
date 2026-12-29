/// Tests generated UI localization coverage for the newly supported locales.
///
/// Each locale must load through Flutter's delegate and expose translated
/// script-mode and speech-model labels used by the updated settings screens.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/l10n/app_localizations.dart';

/// Runs locale delegate and translated-label checks.
void main() {
  for (final ({String code, String scriptLabel, String speechLabel}) locale in [
    (code: 'zh', scriptLabel: '文字显示方式', speechLabel: '语音模型'),
    (code: 'ko', scriptLabel: '문자 표시', speechLabel: '음성 모델'),
    (
      code: 'vi',
      scriptLabel: 'Cách hiển thị chữ',
      speechLabel: 'Mô hình giọng nói',
    ),
    (
      code: 'ru',
      scriptLabel: 'Отображение письменности',
      speechLabel: 'Речевые модели',
    ),
  ]) {
    test('${locale.code} loads localized script and speech settings', () async {
      final AppLocalizations strings = await AppLocalizations.delegate.load(
        Locale(locale.code),
      );

      expect(strings.settingsScriptDisplay, locale.scriptLabel);
      expect(strings.speechModelsTitle, locale.speechLabel);
      expect(AppLocalizations.supportedLocales, contains(Locale(locale.code)));
    });
  }
}
