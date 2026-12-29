/// Platform implementation of vocabulary JSON picking and sharing.
///
/// Architecture position: services layer — adapts [file_picker], [path_provider]
/// and [share_plus] to [VocabularyFileService].
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'vocabulary_file_service.dart';
import 'vocabulary_transfer_service.dart';

/// Native vocabulary file picker/share implementation.
class PlatformVocabularyFileService implements VocabularyFileService {
  /// Creates a platform vocabulary file service.
  const PlatformVocabularyFileService();

  @override
  Future<String?> pickJson() async {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return null;
    final int? knownLength = file.lengthSync() ?? await file.length();
    if (knownLength != null && knownLength > kMaxVocabularyImportBytes) {
      throw const FormatException('Vocabulary file exceeds 5 MB.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > kMaxVocabularyImportBytes) {
      throw const FormatException('Vocabulary file exceeds 5 MB.');
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw const FormatException('Vocabulary file is not valid UTF-8.');
    }
  }

  @override
  Future<void> shareJson(String json, {required String fileName}) async {
    final Directory temp = await getTemporaryDirectory();
    final File file = File(path.join(temp.path, fileName));
    await file.writeAsString(json, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: fileName,
      ),
    );
  }
}
