// Entry point of the app. Contains startup code only.
//
// This file's sole responsibility is to initialize the Flutter engine binding
// and hand control to [PolyglotPocketApp] via [runApp]. No widgets, theme,
// routes, or business logic belong here; they live in app.dart and below.
//
// Architecture position: main.dart → app.dart → features/

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  // Required before accessing any Flutter engine feature (e.g. path_provider,
  // shared_preferences) before runApp is called.
  WidgetsFlutterBinding.ensureInitialized();

  // ProviderScope is the Riverpod container that owns all provider state.
  // Wrapping the entire app ensures every widget can read providers.
  runApp(const ProviderScope(child: PolyglotPocketApp()));
}
