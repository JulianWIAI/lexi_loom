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
    show debugPrint, kDebugMode, visibleForTesting;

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
  }) : availableLanguages = List.unmodifiable(availableLanguages);

  /// Test-only constructor that accepts pre-opened in-memory databases.
  ///
  /// Allows unit tests to build a [PackManager] from [DbBuilder] databases
  /// without going through the asset-copy and file-system path of [open].
  @visibleForTesting
  PackManager.forTest({
    required this._baseDb,
    required this._packDbs,
    required List<LanguageRow> availableLanguages,
  }) : availableLanguages = List.unmodifiable(availableLanguages);

  final Database _baseDb;
  final Map<String, Database> _packDbs;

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

  // ── Factory ─────────────────────────────────────────────────────────────────

  /// Copies asset packs to the documents directory if needed, then opens them.
  ///
  /// Throws [PackSchemaException] if any pack's schema_version is outside
  /// [kSchemaVersionMin]..[kSchemaVersionMax].
  static Future<PackManager> open() async {
    final String docsDir = (await getApplicationDocumentsDirectory()).path;

    // Known asset pack filenames.  Future phases add new packs to assets/db/;
    // packs not in this list are not copied automatically (they are delivered
    // by the pack manager in Phase 3).
    const List<String> assetDbNames = [
      kBaseDbFile,
      'pack_en.db',
      'pack_de.db',
      'pack_es.db',
    ];

    for (final String name in assetDbNames) {
      await _copyAssetIfNewer(
        assetPath: '$kDbAssetDir/$name',
        destPath: p.join(docsDir, name),
      );
    }

    // Open base.db and validate its schema version.
    final String basePath = p.join(docsDir, kBaseDbFile);
    final Database baseDb = sqlite3.open(basePath, mode: OpenMode.readOnly);
    _validateSchema(baseDb, kBaseDbFile);

    final List<LanguageRow> langs = _readLanguages(baseDb);

    // Open each pack whose file exists in the documents directory.
    final Map<String, Database> packs = {};
    for (final LanguageRow lang in langs) {
      final String packFile = 'pack_${lang.code}.db';
      final String packPath = p.join(docsDir, packFile);
      if (!File(packPath).existsSync()) continue;

      try {
        final Database db = sqlite3.open(packPath, mode: OpenMode.readOnly);
        // PackSchemaException propagates to the caller (splash screen).
        _validateSchema(db, packFile);
        packs[lang.code] = db;
      } on SqliteException {
        // Pack file corrupt or unreadable — skip; the app shows
        // "no direct translation found" for missing packs (CLAUDE.md §6 rule 10).
      }
    }

    // In debug builds, scan the 'lexiloom_debug' subfolder for developer-provided
    // pack files that override the asset packs.  Useful for testing real pipeline
    // packs on device without rebuilding the app (see docs/HANDOFF_app.md).
    if (kDebugMode) {
      _loadDebugPacks(p.join(docsDir, kDebugPackDir), packs);
    }

    return PackManager._(
      baseDb: baseDb,
      packDbs: packs,
      availableLanguages: langs,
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

  /// Scans [debugDir] for `pack_<lang>.db` files and opens them into [packs].
  ///
  /// A file found here overrides the asset pack for the same language code (the
  /// existing entry is closed first).  New language codes not in the asset list
  /// are added.  Schema validation is applied; corrupt or mismatched files are
  /// skipped with a console message.
  ///
  /// Only called when [kDebugMode] is true — never runs in release builds.
  static void _loadDebugPacks(String debugDir, Map<String, Database> packs) {
    // Print the path so developers know where to push packs via adb.
    debugPrint('[LexiLoom] debug pack dir: $debugDir');

    final Directory dir = Directory(debugDir);
    if (!dir.existsSync()) {
      debugPrint(
        '[LexiLoom] debug pack dir not found — '
        'create it and push pack_*.db files to load them',
      );
      return;
    }

    // Match filenames like 'pack_de.db', 'pack_en.db', etc.
    final RegExp namePattern = RegExp(r'^pack_([a-z]+)\.db$');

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
        debugPrint('[LexiLoom] loaded debug pack: $name (lang=$langCode)');
      } on PackSchemaException catch (e) {
        debugPrint('[LexiLoom] schema error in debug pack $name: $e');
      } on SqliteException catch (e) {
        debugPrint('[LexiLoom] could not open debug pack $name: $e');
      }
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
