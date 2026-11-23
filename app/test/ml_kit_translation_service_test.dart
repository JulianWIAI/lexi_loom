/// Unit tests for ML Kit language registration and model-download policy.
///
/// The injected model downloader keeps these tests independent of Android
/// platform channels and real network access.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import 'package:lexi_loom/services/ml_kit_translation_service.dart';

void main() {
  test('Japanese model download requires Wi-Fi by default', () async {
    String? requestedModel;
    bool? requestedWifiRequirement;
    final MlKitTranslationService service = MlKitTranslationService(
      downloadModel: (String modelCode, {required bool isWifiRequired}) async {
        requestedModel = modelCode;
        requestedWifiRequirement = isWifiRequired;
        return true;
      },
    );

    await service.ensureModel('ja');

    expect(service.supportedLanguages, contains('ja'));
    expect(requestedModel, TranslateLanguage.japanese.bcpCode);
    expect(requestedWifiRequirement, isTrue);
  });

  test('Japanese model download allows cellular only after opt-in', () async {
    bool? requestedWifiRequirement;
    final MlKitTranslationService service = MlKitTranslationService(
      downloadModel: (String modelCode, {required bool isWifiRequired}) async {
        requestedWifiRequirement = isWifiRequired;
        return true;
      },
    );

    await service.ensureModel('ja', allowCellularDownload: true);

    expect(requestedWifiRequirement, isFalse);
  });
}
