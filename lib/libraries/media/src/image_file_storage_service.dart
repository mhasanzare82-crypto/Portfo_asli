import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Shared file persistence for images generated or imported by media features.
class ImageFileStorageService {
  const ImageFileStorageService._();

  /// Saves image bytes below the application's documents directory.
  ///
  /// [directory] is a relative directory such as `custom_gallery/12`.
  /// Returns the absolute path of the saved image.
  static Future<String> saveImageBytes(
    Uint8List bytes, {
    required String directory,
    String prefix = 'image',
    String extension = 'png',
    bool flush = true,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError.value(bytes, 'bytes', 'Image data cannot be empty.');
    }

    final normalizedExtension = extension.startsWith('.')
        ? extension.substring(1)
        : extension;
    if (normalizedExtension.isEmpty) {
      throw ArgumentError.value(extension, 'extension');
    }

    final appDirectory = await getApplicationDocumentsDirectory();
    final outputDirectory = Directory(p.join(appDirectory.path, directory));
    await outputDirectory.create(recursive: true);

    final fileName =
        '${prefix}_${DateTime.now().microsecondsSinceEpoch}.$normalizedExtension';
    final outputPath = p.join(outputDirectory.path, fileName);
    await File(outputPath).writeAsBytes(bytes, flush: flush);
    return outputPath;
  }
}
