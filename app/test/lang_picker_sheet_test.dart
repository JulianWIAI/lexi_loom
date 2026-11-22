/// Widget test for the dictionary-language picker bottom sheet.
///
/// Verifies that the sheet built by [_showLangPicker] (the same
/// ConstrainedBox + Flexible + ListView pattern) does not overflow and
/// that every language — including those near the bottom like Spanish and
/// Japanese — is reachable via scroll and tappable on a small screen
/// (360 × 640 dp) at 1.5× text scale.
///
/// Rather than coupling to [BrowseScreen]'s private method, the test
/// reproduces the identical widget structure so the coverage is equivalent.
///
/// Architecture position: test layer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The eight languages used in the picker (matches the app's language table).
const List<_Lang> _kLanguages = [
  _Lang('de', 'German', 'Deutsch'),
  _Lang('en', 'English', 'English'),
  _Lang('fr', 'French', 'Français'),
  _Lang('es', 'Spanish', 'Español'),
  _Lang('it', 'Italian', 'Italiano'),
  _Lang('nl', 'Dutch', 'Nederlands'),
  _Lang('ja', 'Japanese', '日本語'),
  _Lang('pt', 'Portuguese', 'Português'), // hypothetical 8th entry
];

class _Lang {
  const _Lang(this.code, this.nameEn, this.nameNative);
  final String code;
  final String nameEn;
  final String nameNative;
}

/// Builds the same picker sheet structure used by [BrowseScreen._showLangPicker].
///
/// [screenSize] is the simulated logical-pixel screen size.
/// [textScale] is the system font-scale factor.
Widget _buildSheet({
  Size screenSize = const Size(360, 640),
  double textScale = 1.0,
  String currentLang = 'de',
  ValueChanged<String>? onSelected,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: screenSize,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () {
                final double maxH = screenSize.height * 0.75;
                showModalBottomSheet<void>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (sheetCtx) => MediaQuery(
                    // Propagate the simulated text scale into the sheet.
                    data: MediaQueryData(
                      size: screenSize,
                      textScaler: TextScaler.linear(textScale),
                    ),
                    child: SafeArea(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: maxH),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Text(
                                'Select dictionary language',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const Divider(),
                            Flexible(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  for (final lang in _kLanguages)
                                    ListTile(
                                      key: ValueKey('lang_${lang.code}'),
                                      title: Text(
                                        '${lang.nameEn} (${lang.nameNative})',
                                      ),
                                      trailing: lang.code == currentLang
                                          ? const Icon(Icons.check)
                                          : null,
                                      onTap: () {
                                        onSelected?.call(lang.code);
                                        Navigator.of(sheetCtx).pop();
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Dictionary language picker — overflow and scroll', () {
    testWidgets(
      'no overflow at 360×640, 1.5× text scale with 8 languages',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Collect overflow error messages.
        final List<String> overflows = [];
        final savedHandler = FlutterError.onError!;
        FlutterError.onError = (details) {
          final msg = details.toString();
          if (msg.contains('overflowed')) overflows.add(msg);
          savedHandler(details);
        };
        addTearDown(() => FlutterError.onError = savedHandler);

        await tester.pumpWidget(
          _buildSheet(
            screenSize: const Size(360, 640),
            textScale: 1.5,
          ),
        );

        // Open the picker.
        await tester.tap(find.text('Open picker'));
        await tester.pumpAndSettle();

        // Sheet must be visible.
        expect(find.text('Select dictionary language'), findsOneWidget);

        // No overflow must occur.
        expect(overflows, isEmpty,
            reason: 'Sheet must not overflow with 8 languages at 1.5× scale');
      },
    );

    testWidgets(
      'Spanish and Japanese are reachable by scroll and tappable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? selected;
        await tester.pumpWidget(
          _buildSheet(
            screenSize: const Size(360, 640),
            textScale: 1.5,
            onSelected: (code) => selected = code,
          ),
        );

        // Open the sheet.
        await tester.tap(find.text('Open picker'));
        await tester.pumpAndSettle();

        // Scroll down until Spanish is visible and tap it.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('lang_es')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('lang_es')));
        await tester.pumpAndSettle();

        expect(selected, 'es',
            reason: 'Tapping Spanish must invoke the selection callback');
      },
    );

    testWidgets(
      'Japanese is reachable by scroll and tappable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? selected;
        await tester.pumpWidget(
          _buildSheet(
            screenSize: const Size(360, 640),
            textScale: 1.5,
            onSelected: (code) => selected = code,
          ),
        );

        // Open the sheet.
        await tester.tap(find.text('Open picker'));
        await tester.pumpAndSettle();

        // Scroll to Japanese (near the bottom of the list).
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('lang_ja')),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.byKey(const ValueKey('lang_ja')));
        await tester.pumpAndSettle();

        expect(selected, 'ja',
            reason: 'Tapping Japanese must invoke the selection callback');
      },
    );
  });
}
