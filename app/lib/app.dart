// Root widget of the Polyglot Pocket application.
//
// This file contains [PolyglotPocketApp], the widget returned by runApp in
// main.dart. In Phase 1 this will become a full MaterialApp.router with
// Material 3 theme, go_router configuration, and gen-l10n localization
// delegates. For now it renders a minimal placeholder screen.
//
// Architecture position: main.dart → app.dart → features/

import 'package:flutter/material.dart';

/// Root widget of the application.
///
/// Builds a minimal [MaterialApp] placeholder. The full implementation
/// (Material 3 theme, go_router, localization) is added in Phase 1.
class PolyglotPocketApp extends StatelessWidget {
  /// Creates the root application widget.
  const PolyglotPocketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Polyglot Pocket',
      // debugShowCheckedModeBanner removed in production; kept false here
      // so the placeholder screen looks clean during development.
      debugShowCheckedModeBanner: false,
      home: const _PlaceholderScreen(),
    );
  }
}

/// Temporary placeholder shown while Phase 1 features are not yet built.
///
/// Will be replaced by the go_router shell with Splash → Browse navigation.
class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Text(
          'Polyglot Pocket',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
    );
  }
}
