/// Pack manager for Lexi Loom SQLite database packs.
///
/// [PackManager] is responsible for:
///   1. Copying bundled asset packs (assets/db/*.db) to the app documents
///      directory on first launch, or whenever the asset is newer than the
///      installed copy (compared via meta.build_date).
///   2. Opening each pack read-only via the sqlite3 package.
///   3. Validating that every open pack's schema_version falls within the
///      range [kSchemaVersionMin]..[kSchemaVersionMax] (core/constants.dart).
///   4. Exposing the open [Database] objects and the [availableLanguages]
///      list derived from base.db's language table.
///
/// dart:io is imported directly because Lexi Loom targets Android and Windows
/// only (web is explicitly out of scope; see CLAUDE.md §17).
///
/// Architecture position: data layer — created by [packManagerProvider] in
/// pack_manager_provider.dart, consumed by splash, settings and repositories.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart'
    show debugPrint, kDebugMode, kReleaseMode, visibleForTesting;

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../core/constants.dart';

// ── Debug-only constants ──────────────────────────────────────────────────────

/// Subfolder of the app documents directory scanned for developer-provided
/// pack files in **debug builds only**.
///
/// Place pipeline-generated `pack_*.db` files in this folder (e.g. via
/// `adb push`) to override the shipped asset packs at runtime.  The folder is
/// never read in release builds.  See docs/HANDOFF_app.md for push instructions.
const String kDebugPackDir = 'lexiloom_debug';

// ── Value types ───────────────────────────────────────────────────────────────

/// Immutable representation of one row from the base.db [language] table.
class LanguageRow {
  /// Creates a language row from database column values.
  const LanguageRow({
    required this.code,
    required this.nameEn,
    required this.nameNative,
    required this.script,
    required this.ttsLocale,
    required this.sortMode,
  });

  /// BCP-47 language code (e.g. 'en', 'de', 'ja').
  final String code;

  /// English name of the language (e.g. 'German').
  final String nameEn;

  /// Name in the language itself (e.g. 'Deutsch').
  final String nameNative;

  /// Writing system: 'Latin', 'Kana', etc.
  final String script;

  /// Default TTS locale string (e.g. 'de-DE').
  final String ttsLocale;

  /// Browse sort mode: 'alpha' for A-Z, 'gojuon' for Japanese ordering.
  final String sortMode;
}

/// Exception thrown when the debug folder has pack_*.db files but no
/// base_app.db, or when a debug pack references concept IDs absent from the
/// debug base.
///
/// Real pipeline packs use concept IDs from the pipeline's base.db; silently
/// mixing them with the fixture base.db produces wrong cross-language results.
/// Only thrown in debug builds — never in release.
class DebugMixedPacksException implements Exception {
  /// Creates the exception with a human-readable developer [message].
  const DebugMixedPacksException({required this.message});

  /// Technical explanation of the mismatch, shown on the splash error screen.
  final String message;

  @override
  String toString() => 'DebugMixedPacksException: $message';
}

/// Exception thrown when a pack's schema_version is outside the supported range.
class PackSchemaException implements Exception {
  /// Creates a schema version exception for the given [packName].
  const PackSchemaException({
    required this.packName,
    required this.foundVersion,
  });

  /// Filename of the offending pack (e.g. 'base.db').
  final String packName;

  /// The schema_version integer found in the pack's meta table.
  final int foundVersion;

  @override
  String toString() =>
      'PackSchemaException: $packName reports schema_version $foundVersion '
      '(supported range: $kSchemaVersionMin–$kSchemaVersionMax)';
}

// ── PackManager ───────────────────────────────────────────────────────────────

/// Manages lifecycle of the SQLite dictionary packs.
///
/// Obtain an instance via [PackManager.open], which is called by
/// [packManagerProvider] during splash initialisation. The factory copies
/// asset packs to the documents directory if needed, then opens them all
/// read-only.
class PackManager {
  /// Internal constructor — use [PackManager.open] to create an instance.
  PackManager._({
    required this._baseDb,
    required this._packDbs,
    required List<LanguageRow> availableLanguages,
    this._baseDbPath,
    Map<String, String>? packPaths,
  }) : availableLanguages = List.unmodifiable(availableLanguages),
       _packPaths = packPaths ?? {};

  /// Test-only constructor that accepts pre-opened in-memory databases.
  ///
  /// Allows unit tests to build a [PackManager] from [DbBuilder] databases
  /// without going through the asset-copy and file-system path of [open].
  /// Paths are intentionally omitted — in-memory databases have no file path,
  /// so repositories fall back to their synchronous (non-isolate) query paths.
  @visibleForTesting
  PackManager.forTest({
    required this._baseDb,
    required this._packDbs,
    required List<LanguageRow> availableLanguages,
  }) : availableLanguages = List.unmodifiable(availableLanguages),
       _baseDbPath = null,
       _packPaths = {};

  final Database _baseDb;
  final Map<String, Database> _packDbs;

  /// Absolute path to the base database file, or null in test mode.
  ///
  /// Non-null in production so repositories can dispatch queries to a
  /// background isolate (which opens fresh file-backed connections).
  final String? _baseDbPath;

  /// Absolute paths to the open pack files keyed by language code.
  ///
  /// Parallel to [_packDbs].  Absent for in-memory test databases.
  final Map<String, String> _packPaths;

  /// All languages listed in the base.db [language] table, sorted by English name.
  ///
  /// Drives the dictionary-language and target-language selectors in the
  /// settings screen without hardcoding any language list in UI code.
  final List<LanguageRow> availableLanguages;

  /// The open base database (concept, language, category tables).
  Database get baseDb => _baseDb;

  /// Returns the open pack [Database] for [langCode], or null if not installed.
  Database? packFor(String langCode) => _packDbs[langCode];

  /// All currently open language-pack codes (excluding base).
  List<String> get openPackCodes => List.unmodifiable(_packDbs.keys);

  /// Absolute path to the base database file, or null in test mode.
  ///
  /// Repositories use this to dispatch queries to a background isolate.
  /// Null when the manager was created via [PackManager.forTest] (in-memory
  /// databases have no file path; repositories fall back to synchronous queries).
  String? get baseDbPath => _baseDbPath;

  /// Returns the absolute file path for [langCode]'s pack, or null.
  ///
  /// Null when the pack is not installed or the manager is in test mode.
  String? packPathFor(String langCode) => _packPaths[langCode];

  // ── Factory ─────────────────────────────────────────────────────────────────

  /// Copies asset packs to the documents directory if needed, then opens them.
  ///
  /// [onProgress] is called with a short human-readable step description before
  /// each asset copy and before opening databases.  The callback flows through
  /// to [SplashScreen] via [packLoadProgressProvider], keeping the splash alive
  /// during asset copies that can take several seconds for large packs
  /// (60–70 MB total).
  ///
  /// Throws [PackSchemaException] if any pack's schema_version is outside
  /// [kSchemaVersionMin]..[kSchemaVersionMax].
  ///
  /// Throws [DebugMixedPacksException] (debug builds only) when the debug folder
  /// contains pack_*.db files but no base_app.db, or when a debug pack
  /// references concept IDs not present in the debug base.
  static Future<PackManager> open({void Function(String)? onProgress}) async {
    final String docsDir = (await getApplicationDocumentsDirectory()).path;

    // onProgress callbacks flow through to SplashScreen via packLoadProgressProvider,
    // keeping the splash alive during asset copies that can take several seconds for
    // large packs (60–70 MB total).  Each await yields to the Flutter rendering loop.

    // Known asset pack filenames.  Future phases add new packs to assets/db/;
    // packs not in this list are not copied automatically (they are delivered
    // by the pack manager in Phase 3).
    const List<String> assetDbNames = [
      kBaseDbFile,
      'pack_en.db',
      'pack_de.db',
      'pack_es.db',
      'pack_fr.db',
      'pack_it.db',
      'pack_nl.db',
      'pack_ja.db',
      'pack_zh.db',
      'pack_ko.db',
      'pack_vi.db',
      'pack_ru.db',
    ];

    for (final String name in assetDbNames) {
      onProgress?.call('Copying $name…');
      await _copyAssetIfNewer(
        assetPath: '$kDbAssetDir/$name',
        destPath: p.join(docsDir, name),
      );
    }

    onProgress?.call('Opening databases…');

    // Open base.db and validate its schema version.
    String basePath = p.join(docsDir, kBaseDbFile);
    final Database baseDb = sqlite3.open(basePath, mode: OpenMode.readOnly);
    _validateSchema(baseDb, kBaseDbFile);
    if (kDebugMode) {
      _logPackInfo(baseDb, kBaseDbFile, source: 'asset', filePath: basePath);
    }

    final List<LanguageRow> langs = _readLanguages(baseDb);

    // Open each pack whose file exists in the documents directory.
    // Track file paths in parallel with the open Database handles so
    // repositories can pass them to background isolates later.
    final Map<String, Database> packs = {};
    final Map<String, String> packPaths = {};
    for (final LanguageRow lang in langs) {
      final String packFile = 'pack_${lang.code}.db';
      final String packPath = p.join(docsDir, packFile);
      if (!File(packPath).existsSync()) continue;

      try {
        final Database db = sqlite3.open(packPath, mode: OpenMode.readOnly);
        // PackSchemaException propagates to the caller (splash screen).
        _validateSchema(db, packFile);
        packs[lang.code] = db;
        packPaths[lang.code] = packPath;
        if (kDebugMode) {
          _logPackInfo(db, packFile, source: 'asset', filePath: packPath);
        }
      } on SqliteException {
        // Pack file corrupt or unreadable — skip; the app shows
        // "no direct translation found" for missing packs (CLAUDE.md §6 rule 10).
      }
    }

    // In debug and profile builds (not release), scan 'lexiloom_debug' for
    // developer-provided pack files that override the asset packs.  Useful for
    // measuring performance with real pipeline packs via `flutter run --profile`.
    // Never runs in release builds (kReleaseMode guard).
    if (!kReleaseMode) {
      final _DebugLoadResult debugResult = _loadDebugPacks(
        p.join(docsDir, kDebugPackDir),
        packs,
      );

      if (debugResult.packCount > 0 && debugResult.debugBase == null) {
        throw DebugMixedPacksException(
          message:
              'Debug folder has ${debugResult.packCount} pack file(s) but no '
              'base_app.db. Real pipeline packs use concept IDs from the '
              'pipeline base — mixing them with the fixture base.db silently '
              'breaks all cross-language lookups. Add base_app.db to the debug '
              'folder or remove the packs. See docs/HANDOFF_app.md.',
        );
      }

      // Check build_id consistency before the concept-coverage check so that
      // mismatched pipeline runs produce a clear per-file error rather than a
      // confusing "concept ID not found" message.
      final DebugMixedPacksException? buildIdError = _readAndCheckDebugBuildIds(
        debugResult.debugBase,
        packs,
        debugResult.overridePackPaths,
      );
      if (buildIdError != null) throw buildIdError;

      if (debugResult.debugBase != null) {
        _validateSchema(debugResult.debugBase!, 'base_app.db');
        _validateDebugConceptCoverage(debugResult.debugBase!, packs);
        baseDb.close(); // release fixture base

        // Merge debug-pack paths over asset-pack paths so repositories get
        // the correct file location for each open Database.
        packPaths.addAll(debugResult.overridePackPaths);
        basePath = debugResult.debugBasePath!;

        final List<LanguageRow> debugLangs = _readLanguages(
          debugResult.debugBase!,
        );
        return PackManager._(
          baseDb: debugResult.debugBase!,
          packDbs: packs,
          availableLanguages: debugLangs,
          baseDbPath: basePath,
          packPaths: packPaths,
        );
      }
    }

    return PackManager._(
      baseDb: baseDb,
      packDbs: packs,
      availableLanguages: langs,
      baseDbPath: basePath,
      packPaths: packPaths,
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  /// Copies the asset at [assetPath] to [destPath] when the destination is
  /// absent, when the SHA-256 of the asset differs from the stored hash of the
  /// installed pack (debug builds only), or when the asset's build_date is
  /// strictly newer (release builds).
  ///
  /// Debug mode uses a sidecar file (`{destPath}.sha256`) that records the
  /// SHA-256 hex digest of the last-installed asset.  SQLite files grow in
  /// 4 KB pages, so a small content change (e.g. a one-row text fix) often
  /// leaves the byte count identical; byte-count comparison was therefore
  /// unreliable and has been replaced with the content hash.
  ///
  /// The date comparison (release mode) uses a temp file so the installed copy
  /// is never partially overwritten during the check.
  static Future<void> _copyAssetIfNewer({
    required String assetPath,
    required String destPath,
  }) async {
    // Load asset bytes; if the asset doesn't exist in the bundle, skip.
    final ByteData? data = await _tryLoadAsset(assetPath);
    if (data == null) return;

    final Uint8List bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );

    final File destFile = File(destPath);
    if (!destFile.existsSync()) {
      // First launch: write the pack and record its hash (debug only).
      await destFile.writeAsBytes(bytes, flush: true);
      if (kDebugMode) await _writeHashSidecar(destPath, bytes);
      return;
    }

    if (kDebugMode) {
      // Debug: compare SHA-256 of asset bytes against the hash stored when
      // the pack was last installed.  This catches content changes that do not
      // change the byte count — a common case because SQLite allocates in
      // 4 KB pages (e.g. fixing 'straße' → 'strasse' in a fixture).
      // A missing sidecar (sidecar absent on first run after this change) is
      // treated as "no match" to force a fresh copy and record the sidecar.
      final String assetHash = _sha256Hex(bytes);
      final String? installedHash = _readHashSidecar(destPath);
      if (shouldReplaceByHash(
        assetHash: assetHash,
        installedHash: installedHash,
      )) {
        await destFile.writeAsBytes(bytes, flush: true);
        await _writeHashSidecar(destPath, bytes);
      }
      return;
    }

    // Release: compare build_date using a temp file so the installed copy is
    // never partially overwritten during the meta read.
    final String tmpPath = '$destPath.tmp';
    final File tmpFile = File(tmpPath);
    try {
      await tmpFile.writeAsBytes(bytes, flush: true);

      final String? assetDate = _readBuildDate(tmpPath);
      final String? installedDate = _readBuildDate(destPath);

      // [shouldReplaceDest] encapsulates the decision for independent testing.
      if (shouldReplaceDest(
        assetDate: assetDate,
        installedDate: installedDate,
      )) {
        await tmpFile.copy(destPath);
      }
    } finally {
      if (tmpFile.existsSync()) tmpFile.deleteSync();
    }
  }

  /// Returns true when the asset hash differs from the stored installed hash.
  ///
  /// Decision rules:
  ///   1. No stored hash (sidecar absent) → replace (first run after this
  ///      change, or sidecar was deleted).
  ///   2. Hashes differ → replace (content changed, regardless of byte count).
  ///   3. Hashes match → skip.
  ///
  /// Used in debug builds only. Exposed for unit testing.
  @visibleForTesting
  static bool shouldReplaceByHash({
    required String assetHash,
    required String? installedHash,
  }) {
    if (installedHash == null) return true;
    return assetHash != installedHash;
  }

  /// Returns true when the asset build_date is strictly newer than installed.
  ///
  /// Decision rules (applied in order):
  ///   1. No asset build_date → skip (asset has no metadata).
  ///   2. No installed build_date → replace (installed copy is malformed).
  ///   3. Asset build_date strictly newer (lexicographic ISO timestamp compare)
  ///      → replace.
  ///   4. Otherwise → skip.
  ///
  /// Used in release builds. Exposed for unit testing.
  @visibleForTesting
  static bool shouldReplaceDest({
    required String? assetDate,
    required String? installedDate,
  }) {
    if (assetDate == null) return false;
    if (installedDate == null) return true;
    return assetDate.compareTo(installedDate) > 0;
  }

  /// Attempts to load [assetPath] from the app bundle, returning null if
  /// the asset is not present (rather than throwing).
  static Future<ByteData?> _tryLoadAsset(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (_) {
      // rootBundle.load throws when the asset key is not found.
      return null;
    }
  }

  /// Opens the SQLite file at [path] read-only and returns the value of
  /// meta.build_date, or null if it cannot be read.
  static String? _readBuildDate(String path) {
    try {
      final Database db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        return _metaValue(db, 'build_date');
      } finally {
        db.close();
      }
    } catch (_) {
      return null;
    }
  }

  /// Reads the value for [key] from the meta table in [db].
  static String? _metaValue(Database db, String key) {
    final ResultSet rows = db.select('SELECT value FROM meta WHERE key = ?', [
      key,
    ]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  // ── Hash-sidecar helpers (debug builds only) ──────────────────────────────

  /// Returns the SHA-256 hex digest of [bytes].
  static String _sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();

  /// Reads the hex SHA-256 stored in the sidecar for [dbPath], or null.
  ///
  /// Sidecar path: `{dbPath}.sha256`. Written when a pack is installed in
  /// debug builds. Absent means the hash has never been recorded (treat as
  /// "no match" to force a fresh copy and create the sidecar).
  static String? _readHashSidecar(String dbPath) {
    try {
      final String content = File('$dbPath.sha256').readAsStringSync().trim();
      return content.isEmpty ? null : content;
    } catch (_) {
      return null;
    }
  }

  /// Writes the SHA-256 hex digest of [bytes] to the sidecar for [dbPath].
  static Future<void> _writeHashSidecar(String dbPath, Uint8List bytes) =>
      File('$dbPath.sha256').writeAsString(_sha256Hex(bytes), flush: true);

  /// Validates that [db]'s schema_version is within the supported range.
  ///
  /// Throws [PackSchemaException] on mismatch so the splash screen can
  /// display a clear error to the user.
  static void _validateSchema(Database db, String packName) {
    final String? raw = _metaValue(db, 'schema_version');
    final int version = int.tryParse(raw ?? '') ?? -1;
    if (version < kSchemaVersionMin || version > kSchemaVersionMax) {
      throw PackSchemaException(packName: packName, foundVersion: version);
    }
  }

  /// Scans [debugDir] for `base_app.db` and `pack_<lang>.db` files.
  ///
  /// A `pack_*.db` file found here overrides the asset pack for the same
  /// language code (the existing entry is closed first).  New language codes
  /// not in the asset list are added.  Schema validation is applied; corrupt or
  /// mismatched files are skipped with a console message.
  ///
  /// Returns a [_DebugLoadResult] carrying the open debug base database (if
  /// `base_app.db` was found) and the number of `pack_*.db` files opened.
  ///
  /// Only called when [kDebugMode] is true — never runs in release builds.
  static _DebugLoadResult _loadDebugPacks(
    String debugDir,
    Map<String, Database> packs,
  ) {
    // Print the path so developers know where to push packs via adb.
    debugPrint('[LexiLoom] debug pack dir: $debugDir');

    final Directory dir = Directory(debugDir);
    if (!dir.existsSync()) {
      debugPrint(
        '[LexiLoom] debug pack dir not found — '
        'create it and push pack_*.db files to load them',
      );
      return const _DebugLoadResult(packCount: 0);
    }

    // Check for base_app.db first so we can validate concept coverage later.
    Database? debugBase;
    final String basePath = p.join(debugDir, 'base_app.db');
    if (File(basePath).existsSync()) {
      try {
        debugBase = sqlite3.open(basePath, mode: OpenMode.readOnly);
        _logPackInfo(
          debugBase,
          'base_app.db',
          source: 'debug',
          filePath: basePath,
        );
        debugPrint('[LexiLoom] loaded debug base: base_app.db');
      } on SqliteException catch (e) {
        debugPrint('[LexiLoom] could not open debug base_app.db: $e');
        debugBase = null;
      }
    }

    // Match filenames like 'pack_de.db', 'pack_en.db', etc.
    final RegExp namePattern = RegExp(r'^pack_([a-z]+)\.db$');
    int packCount = 0;
    // Track paths for packs loaded from the debug folder so open() can build
    // the correct path map for isolate dispatch.
    final Map<String, String> overridePackPaths = {};

    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is! File) continue;
      final String name = p.basename(entity.path);
      final RegExpMatch? match = namePattern.firstMatch(name);
      if (match == null) continue;

      final String langCode = match.group(1)!;
      try {
        final Database db = sqlite3.open(entity.path, mode: OpenMode.readOnly);
        _validateSchema(db, name);
        // Close the asset pack for this language if already open.
        packs[langCode]?.close();
        packs[langCode] = db;
        overridePackPaths[langCode] = entity.path;
        _logPackInfo(db, name, source: 'debug', filePath: entity.path);
        debugPrint('[LexiLoom] loaded debug pack: $name (lang=$langCode)');
        packCount++;
      } on PackSchemaException catch (e) {
        debugPrint('[LexiLoom] schema error in debug pack $name: $e');
      } on SqliteException catch (e) {
        debugPrint('[LexiLoom] could not open debug pack $name: $e');
      }
    }

    return _DebugLoadResult(
      debugBase: debugBase,
      debugBasePath: debugBase != null ? basePath : null,
      packCount: packCount,
      overridePackPaths: overridePackPaths,
    );
  }

  // ── Debug build_id consistency ────────────────────────────────────────────

  /// Reads [build_id] from [debugBase] and from every pack in [overridePackPaths],
  /// then delegates to [checkDebugBuildIds] for the mismatch decision.
  ///
  /// Files that have no [build_id] in their meta table are treated as fixtures
  /// and are excluded from the check.  Returns the exception if a mismatch is
  /// detected, or null when everything is consistent.
  static DebugMixedPacksException? _readAndCheckDebugBuildIds(
    Database? debugBase,
    Map<String, Database> packs,
    Map<String, String> overridePackPaths,
  ) {
    final Map<String, String?> ids = {};

    if (debugBase != null) {
      ids['base_app.db'] = _metaValue(debugBase, 'build_id');
    }
    for (final MapEntry<String, String> entry in overridePackPaths.entries) {
      final Database? db = packs[entry.key];
      if (db != null) {
        ids['pack_${entry.key}.db'] = _metaValue(db, 'build_id');
      }
    }

    return checkDebugBuildIds(ids);
  }

  /// Pure-logic build_id consistency check; exposed for unit testing.
  ///
  /// [buildIds] maps file name → build_id string from that file's meta table,
  /// or null when the key is absent (fixture packs that pre-date build_id).
  ///
  /// Rules:
  /// - Files with a null build_id are exempt (they are fixtures).
  /// - If all non-null build_ids are equal (or none exist), returns null.
  /// - If two or more distinct non-null build_ids are found, returns a
  ///   [DebugMixedPacksException] whose message lists every file and its id,
  ///   so the developer can see at a glance which file is from the wrong run.
  @visibleForTesting
  static DebugMixedPacksException? checkDebugBuildIds(
    Map<String, String?> buildIds,
  ) {
    // Collect entries that actually have a build_id.
    final List<MapEntry<String, String>> nonNull = [
      for (final e in buildIds.entries)
        if (e.value != null) MapEntry(e.key, e.value!),
    ];

    if (nonNull.isEmpty) return null; // all fixtures, nothing to compare

    final Set<String> distinct = {for (final e in nonNull) e.value};
    if (distinct.length <= 1) return null; // all match

    // Build a human-readable table for the splash error screen.
    final StringBuffer buf = StringBuffer(
      'Build IDs do not match — these files are from different pipeline runs:\n',
    );
    // Sort by file name for deterministic ordering.
    final List<String> names = buildIds.keys.toList()..sort();
    for (final String name in names) {
      final String id = buildIds[name] ?? '(no build_id — fixture)';
      buf.writeln('  $name  $id');
    }
    buf.write('Run the pipeline again to get a consistent set.');

    return DebugMixedPacksException(message: buf.toString());
  }

  /// Checks that all concept_ids in every debug pack exist in [debugBase].
  ///
  /// Loads all concept IDs from [debugBase] into a Dart Set then scans each
  /// pack. O(n) in concept count — fast enough for a one-time debug startup.
  /// Throws [DebugMixedPacksException] if any orphaned ID is found.
  static void _validateDebugConceptCoverage(
    Database debugBase,
    Map<String, Database> packs,
  ) {
    // Build the full set of valid concept IDs from the debug base database.
    final Set<int> baseConcepts = {
      for (final Row r in debugBase.select('SELECT id FROM concept'))
        r['id'] as int,
    };

    for (final MapEntry<String, Database> entry in packs.entries) {
      final List<int> orphaned = [
        for (final Row r in entry.value.select(
          'SELECT DISTINCT concept_id FROM lemma_concept',
        ))
          if (!baseConcepts.contains(r['concept_id'] as int))
            r['concept_id'] as int,
      ];
      if (orphaned.isNotEmpty) {
        throw DebugMixedPacksException(
          message:
              'pack_${entry.key}.db references ${orphaned.length} concept IDs '
              'not in base_app.db '
              '(first few: ${orphaned.take(5).join(', ')}). '
              'Use base and packs from the same pipeline run.',
        );
      }
    }
  }

  /// Prints a one-line summary of [db] to the debug console.
  ///
  /// For base databases: logs concept count, language count and file size.
  /// For pack databases: logs lemma count and file size.
  /// No-op in release builds.
  static void _logPackInfo(
    Database db,
    String name, {
    required String source,
    String? filePath,
  }) {
    if (!kDebugMode) return;
    try {
      final int sizeKb = (filePath != null && File(filePath).existsSync())
          ? File(filePath).lengthSync() ~/ 1024
          : -1;
      final String sizeStr = sizeKb >= 0 ? '$sizeKb KB' : '?';
      // Base databases hold concepts and languages; pack databases hold lemmas.
      final bool isBase = !name.startsWith('pack_');
      if (isBase) {
        final int concepts =
            (db.select('SELECT COUNT(*) AS n FROM concept').first['n']
                as int?) ??
            0;
        final int langs =
            (db.select('SELECT COUNT(*) AS n FROM language').first['n']
                as int?) ??
            0;
        debugPrint(
          '[LexiLoom] $name ($source): concepts=$concepts, languages=$langs, $sizeStr',
        );
      } else {
        final int lemmas =
            (db.select('SELECT COUNT(*) AS n FROM lemma').first['n'] as int?) ??
            0;
        debugPrint('[LexiLoom] $name ($source): lemmas=$lemmas, $sizeStr');
      }
    } catch (_) {
      debugPrint('[LexiLoom] $name ($source): could not read stats');
    }
  }

  /// Reads all rows from the [language] table and returns them as [LanguageRow]s.
  static List<LanguageRow> _readLanguages(Database db) {
    final ResultSet rows = db.select(
      'SELECT code, name_en, name_native, script, tts_locale, sort_mode '
      'FROM language ORDER BY name_en',
    );
    return [
      for (final Row row in rows)
        LanguageRow(
          code: row['code'] as String,
          nameEn: row['name_en'] as String,
          nameNative: row['name_native'] as String,
          script: row['script'] as String,
          ttsLocale: row['tts_locale'] as String,
          sortMode: row['sort_mode'] as String,
        ),
    ];
  }
}

// ── File-private helpers ──────────────────────────────────────────────────────

/// Return value of [PackManager._loadDebugPacks].
///
/// Carries the open debug base database, its file path, the count of pack
/// files opened, and a map from language code to the debug-folder file path
/// for each pack that was loaded (overriding an asset pack).
class _DebugLoadResult {
  /// Creates the result.
  ///
  /// [debugBase] is null when no `base_app.db` was present.
  /// [debugBasePath] is the absolute path of the debug base file, or null.
  /// [packCount] is the number of `pack_*.db` files successfully opened.
  /// [overridePackPaths] maps language codes to debug-folder file paths.
  const _DebugLoadResult({
    this.debugBase,
    this.debugBasePath,
    required this.packCount,
    this.overridePackPaths = const {},
  });

  /// Open debug base database if `base_app.db` was found, otherwise null.
  final Database? debugBase;

  /// Absolute path to the debug base file; non-null when [debugBase] is set.
  final String? debugBasePath;

  /// Number of `pack_*.db` files successfully opened from the debug folder.
  final int packCount;

  /// Language code → debug-folder file path for each pack that was loaded.
  ///
  /// Callers merge this into the asset-pack path map so repositories always
  /// receive the correct file path for each open [Database].
  final Map<String, String> overridePackPaths;
}
