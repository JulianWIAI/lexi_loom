/// Tests Word of the Day script display and narrow-screen text wrapping.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lexi_loom/core/constants.dart';
import 'package:lexi_loom/core/kana_to_romaji.dart';
import 'package:lexi_loom/data/models/headword.dart';
import 'package:lexi_loom/data/script_display_provider.dart';
import 'package:lexi_loom/features/browse/explore_header.dart';
import 'package:lexi_loom/features/browse/explore_providers.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

void main() {
  testWidgets(
    'Word of the Day follows all script modes for supported languages',
    (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const Map<String, ({String native, String? reading, String? romaji})>
      words = {
        'ja': (native: '東京', reading: 'とうきょう', romaji: null),
        'zh': (native: '你好', reading: null, romaji: 'nǐ hǎo'),
        'ko': (native: '안녕하세요', reading: null, romaji: 'annyeonghaseyo'),
        'vi': (
          native: 'xin chào mừng bạn đến với thế giới',
          reading: null,
          romaji: 'xin chao mung ban den voi the gioi',
        ),
        'ru': (
          native: 'достопримечательность',
          reading: null,
          romaji: 'dostoprimechatelnost',
        ),
      };
      const List<String> modes = [
        kScriptDisplayNative,
        kScriptDisplayLatin,
        kScriptDisplayBoth,
      ];

      for (final MapEntry<
            String,
            ({String native, String? reading, String? romaji})
          >
          entry
          in words.entries) {
        final String latin =
            entry.value.romaji ?? kanaToRomaji(entry.value.reading!);
        final Headword headword = Headword(
          text: entry.value.native,
          textSort: entry.value.native,
          isCore: true,
          posList: const ['noun'],
          reading: entry.value.reading,
          romaji: entry.value.romaji,
        );

        for (final String mode in modes) {
          SharedPreferences.setMockInitialValues({kPrefScriptDisplay: mode});
          final ProviderContainer container = ProviderContainer(
            overrides: [
              wordOfTheDayProvider(entry.key)
                  .overrideWith((ref) async => headword),
              exploreStatsProvider(entry.key).overrideWith(
                (ref) =>
                    Stream.value(const ExploreStats(explored: 0, total: 1)),
              ),
            ],
          );
          addTearDown(container.dispose);
          expect(await container.read(scriptDisplayProvider.future), mode);

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(body: ExploreHeader(dictLang: entry.key)),
              ),
            ),
          );
          await tester.pumpAndSettle();

          if (mode == kScriptDisplayNative) {
            expect(find.text(entry.value.native), findsOneWidget);
            expect(find.text(latin), findsNothing);
          } else if (mode == kScriptDisplayLatin) {
            expect(
              find.text(latin),
              findsOneWidget,
              reason:
                  '${entry.key} in $mode mode: '
                  '${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).toList()}',
            );
            expect(
              find.text(entry.value.native),
              findsNothing,
              reason: '${entry.key} in $mode mode',
            );
          } else {
            expect(find.text(entry.value.native), findsOneWidget);
            expect(find.text(latin), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
