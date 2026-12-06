/// Repository for loading kana character data from the bundled JSON asset.
///
/// Provides [loadAll] (async, used at runtime) and [parseEntries] (synchronous
/// static helper, used in unit tests that supply inline JSON).
///
/// A Riverpod [kanaRepositoryProvider] exposes the singleton repository, and
/// [kanaEntriesProvider] is a convenience [FutureProvider] that loads and
/// caches all entries for the lifetime of the widget tree.
///
/// Architecture position: data/repositories layer — consumed by kana-chart
/// and kana-trainer features.
library;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/kana_entry.dart';

/// Path to the kana JSON asset, relative to the Flutter asset bundle root
/// (which is the `app/` package directory).
const String _kKanaAssetPath = 'assets/kana.json';

/// Repository that loads [KanaEntry] objects from the bundled JSON asset.
class KanaRepository {
  /// Creates the repository.
  const KanaRepository();

  /// Loads all kana entries from the asset bundle.
  ///
  /// Pass a custom [bundle] in tests to avoid the real asset system.
  /// Defaults to [rootBundle] when [bundle] is null.
  Future<List<KanaEntry>> loadAll({AssetBundle? bundle}) async {
    final AssetBundle effectiveBundle = bundle ?? rootBundle;
    final String json = await effectiveBundle.loadString(_kKanaAssetPath);
    return parseEntries(json);
  }

  /// Parses a raw JSON string (the full contents of `kana.json`) into a list
  /// of [KanaEntry] objects.
  ///
  /// Static so unit tests can call it without an [AssetBundle] or a live
  /// Flutter engine.
  static List<KanaEntry> parseEntries(String json) {
    final Map<String, dynamic> root =
        jsonDecode(json) as Map<String, dynamic>;
    final List<dynamic> characters = root['characters'] as List<dynamic>;
    return characters
        .cast<Map<String, dynamic>>()
        .map(KanaEntry.fromJson)
        .toList(growable: false);
  }
}

/// Singleton [KanaRepository] provider.
///
/// The repository is stateless so a plain [Provider] is sufficient.
final Provider<KanaRepository> kanaRepositoryProvider =
    Provider<KanaRepository>((_) => const KanaRepository());

/// All kana entries, loaded once and cached.
///
/// Wraps [KanaRepository.loadAll] in a [FutureProvider.autoDispose] so the
/// data is released when no widget is listening.
final FutureProvider<List<KanaEntry>> kanaEntriesProvider =
    FutureProvider.autoDispose<List<KanaEntry>>(
  (ref) => ref.read(kanaRepositoryProvider).loadAll(),
);
