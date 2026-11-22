/// Widget tests for the HistoryScreen.
///
/// Verifies:
///   1. Swipe-to-delete calls deleteEntry and shows an undo snackbar.
///   2. Tapping "Undo" on the snackbar restores the entry via repo.record.
///   3. "Clear history" overflow menu item shows a confirmation dialog;
///      confirming calls repo.clearAll.
///   4. Cancelling the confirmation dialog does not call clearAll.
///
/// Architecture position: test layer.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/data/repositories/history_repository.dart';
import 'package:lexi_loom/data/user_database.dart';
import 'package:lexi_loom/data/user_database_provider.dart';
import 'package:lexi_loom/features/favorites/history_screen.dart';
import 'package:lexi_loom/l10n/app_localizations.dart';

// ---------------------------------------------------------------------------
// Stub HistoryRepository
// ---------------------------------------------------------------------------

/// Stub that emits a reactive stream so tests can observe the empty state
/// after [clearAll] is called.
class _ReactiveHistoryRepo implements HistoryRepository {
  List<HistoryData> _entries;
  final _controller = StreamController<List<HistoryData>>.broadcast();

  _ReactiveHistoryRepo(List<HistoryData> entries) : _entries = entries {
    _controller.add(_entries);
  }

  @override
  Stream<List<HistoryData>> watchAll() => _controller.stream;

  @override
  Future<void> clearAll() async {
    _entries = [];
    _controller.add(_entries);
  }

  @override
  Future<void> deleteEntry(int id) async {
    _entries = _entries.where((e) => e.id != id).toList();
    _controller.add(_entries);
  }

  @override
  Future<void> record(String lemmaText, String lang, {int? lemmaId}) async {}
}

class _StubHistoryRepo implements HistoryRepository {
  /// Entries that the stream will emit.
  List<HistoryData> entries;

  bool deleteCalled = false;
  int? deletedId;
  bool clearAllCalled = false;
  bool recordCalled = false;

  _StubHistoryRepo(this.entries);

  @override
  Stream<List<HistoryData>> watchAll() => Stream.value(entries);

  @override
  Future<void> deleteEntry(int id) async {
    deleteCalled = true;
    deletedId = id;
    entries = entries.where((e) => e.id != id).toList();
  }

  @override
  Future<void> clearAll() async {
    clearAllCalled = true;
    entries = [];
  }

  @override
  Future<void> record(String lemmaText, String lang, {int? lemmaId}) async {
    recordCalled = true;
  }
}

// ---------------------------------------------------------------------------
// Helper: build a HistoryData row (all fields that the UI uses)
// ---------------------------------------------------------------------------

HistoryData _entry(int id, String text, String lang) => HistoryData(
  id: id,
  lemmaText: text,
  lang: lang,
  lemmaId: null,
  viewedAt: DateTime(2026, 1, id),
);

// ---------------------------------------------------------------------------
// App builder
// ---------------------------------------------------------------------------

Widget _buildApp(HistoryRepository repo) => ProviderScope(
  overrides: [historyRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const HistoryScreen(),
  ),
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('HistoryScreen — swipe-to-delete + undo', () {
    testWidgets('swiping an entry calls deleteEntry and shows undo snackbar', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      expect(find.text('Hund'), findsOneWidget);

      // Swipe the tile to the left to dismiss it.
      await tester.drag(find.text('Hund'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(stub.deleteCalled, isTrue);
      expect(stub.deletedId, 1);

      // Undo snackbar should be visible.
      expect(find.text('Removed from history'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('tapping Undo on the snackbar calls repo.record', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.drag(find.text('Hund'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(stub.recordCalled, isTrue);
    });
  });

  group('HistoryScreen — clear history', () {
    testWidgets('confirming clear all calls repo.clearAll', (tester) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      // Open the overflow menu.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();

      // Confirmation dialog should be visible.
      expect(find.text('Clear all history?'), findsOneWidget);

      // Tap the "Clear" button.
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(stub.clearAllCalled, isTrue);
    });

    // Regression: dialog buttons previously used the outer screen context
    // instead of the dialog's own context.  In a ShellRoute-based app this
    // caused the Navigator to pop the History *route* instead of the dialog,
    // turning the screen black.  After the fix the HistoryScreen AppBar must
    // still be visible and the dialog must be gone.
    testWidgets('after confirm clear — HistoryScreen still visible (no black screen)', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      // The dialog must be gone — the screen, not the dialog, owns the AppBar.
      expect(find.text('Clear all history?'), findsNothing);
      // The HistoryScreen AppBar title must still be present.
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('after confirm clear — clearAll called and dialog dismissed', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();

      expect(find.text('Clear all history?'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      // clearAll was called.
      expect(stub.clearAllCalled, isTrue);
      // Dialog is gone, HistoryScreen is still present.
      expect(find.text('Clear all history?'), findsNothing);
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('cancelling clear dialog does NOT call clearAll', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(stub.clearAllCalled, isFalse);
      // Screen must still show the entry — no navigation side-effect.
      expect(find.text('Hund'), findsOneWidget);
    });

    testWidgets('cancelling clear dialog — HistoryScreen still visible', (
      tester,
    ) async {
      final stub = _StubHistoryRepo([_entry(1, 'Hund', 'de')]);
      await tester.pumpWidget(_buildApp(stub));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear history'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Clear all history?'), findsNothing);
      expect(find.text('History'), findsOneWidget);
    });
  });
}
