/// Registers bundled font OFL licenses with Flutter's [LicenseRegistry].
///
/// Call [registerFontLicenses] once at startup (in main.dart, after
/// [WidgetsFlutterBinding.ensureInitialized]) so that [showLicensePage] and
/// the About screen list all three fonts with their full OFL-1.1 text.
///
/// Font licenses are stored as assets in assets/fonts/licenses/ and loaded via
/// [rootBundle].  They are never fetched from the network.
///
/// Architecture position: ui/theme layer — called from main.dart.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the OFL-1.1 license text for the three bundled fonts to Flutter's
/// global [LicenseRegistry].
///
/// Each entry appears under its own package name in the About dialog and on
/// the About page.  The license text is loaded from the asset bundle, so this
/// function must be called after [WidgetsFlutterBinding.ensureInitialized].
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['Plus Jakarta Sans'],
      await rootBundle.loadString(
        'assets/fonts/licenses/OFL-PlusJakartaSans.txt',
      ),
    );
    yield LicenseEntryWithLineBreaks(
      ['Fraunces'],
      await rootBundle.loadString(
        'assets/fonts/licenses/OFL-Fraunces.txt',
      ),
    );
    yield LicenseEntryWithLineBreaks(
      ['Zen Maru Gothic (kana subset)'],
      await rootBundle.loadString(
        'assets/fonts/licenses/OFL-ZenMaruGothic.txt',
      ),
    );
  });
}
