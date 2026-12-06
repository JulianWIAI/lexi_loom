// Entry point of the app. Contains startup code only.
//
// This file's sole responsibility is to initialize the Flutter engine binding
// and hand control to [LexiLoomApp] via [runApp]. No widgets, theme,
// routes, or business logic belong here; they live in app.dart and below.
//
// Architecture position: main.dart → app.dart → features/

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'ui/theme/font_licenses.dart';

void main() {
  // Required before accessing any Flutter engine feature (e.g. path_provider,
  // shared_preferences) before runApp is called.
  WidgetsFlutterBinding.ensureInitialized();

  // Register OFL-1.1 license texts for the three bundled fonts so they appear
  // in the About screen and showLicensePage dialog.
  registerFontLicenses();

  // In release builds, replace the default blank-screen ErrorWidget with a
  // recoverable card so a single bad render never leaves the user stranded.
  // Debug builds keep the red error screen for diagnostics.
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 16),
                  const Text('Something went wrong'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.maybeOf(context)?.pop(),
                    child: const Text('Go back'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ProviderScope is the Riverpod container that owns all provider state.
  // Wrapping the entire app ensures every widget can read providers.
  runApp(const ProviderScope(child: LexiLoomApp()));
}
