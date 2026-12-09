import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Owns the filesystem lifecycle for media attached to trade notes.
class NoteMediaStorageService {
  NoteMediaStorageService._();

  static final NoteMediaStorageService instance = NoteMediaStorageService._();

  Future<String> copyMediaToNoteStorage({
    required int noteId,
    required String sourcePath,
    String? mediaType,
    String? fileName,
    String? extension,
  }) async {
    if (noteId <= 0) throw Exception('شناسه یادداشت نامعتبر است.');
    if (sourcePath.trim().isEmpty) {
      throw Exception('مسیر فایل رسانه مشخص نیست.');
    }

    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw Exception('فایل رسانه پیدا نشد:\n$sourcePath');
    }

    var type = (mediaType ?? '').trim().toLowerCase();
    if (type != 'image' && type != 'audio') {
      const imageExtensions = [
        '.jpg',
        '.jpeg',
        '.png',
        '.webp',
        '.gif',
        '.bmp',
        '.heic',
      ];
      type = imageExtensions.contains(p.extension(sourceFile.path).toLowerCase())
          ? 'image'
          : 'audio';
    }

    var finalExtension = extension?.trim() ?? '';
    if (finalExtension.isEmpty) {
      finalExtension = p.extension(sourceFile.path);
    }
    if (finalExtension.isEmpty) {
      finalExtension = type == 'image' ? '.jpg' : '.m4a';
    }
    if (!finalExtension.startsWith('.')) {
      finalExtension = '.$finalExtension';
    }

    final targetPath = await createMediaFilePath(
      noteId: noteId,
      mediaType: type,
      extension: finalExtension,
    );

    final targetFile = File(targetPath);
    await targetFile.parent.create(recursive: true);
    await sourceFile.copy(targetPath);
    return targetPath;
  }

  /// Deletes a single managed or legacy media file if it still exists.
  /// Callers decide whether filesystem failures should be ignored.
  Future<void> deleteMediaFile(String filePath) async {
    final path = filePath.trim();
    if (path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Removes the note-scoped media directory and all files below it.
  Future<void> deleteNoteStorage(int noteId) async {
    if (noteId <= 0) return;
    final directory = await getNoteStorageDirectory(noteId);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<Directory> getNoteStorageDirectory(int noteId) async {
    final appDirectory = await getApplicationDocumentsDirectory();
    return Directory(p.join(
      appDirectory.path,
      'trade_notes',
      noteId.toString(),
    ));
  }

  Future<Directory> getNoteMediaDirectory(
    int noteId,
    String mediaType,
  ) async {
    final noteDirectory = await getNoteStorageDirectory(noteId);
    final type = mediaType.trim().toLowerCase();
    return Directory(p.join(
      noteDirectory.path,
      type == 'image' ? 'images' : 'audio',
    ));
  }

  Future<String> createMediaFilePath({
    required int noteId,
    required String mediaType,
    required String extension,
  }) async {
    final directory = await getNoteMediaDirectory(noteId, mediaType);
    await directory.create(recursive: true);

    final cleanExtension =
        extension.startsWith('.') ? extension : '.$extension';
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final type = mediaType.trim().toLowerCase();
    final fileName = type == 'image'
        ? 'image_$timestamp$cleanExtension'
        : 'audio_$timestamp$cleanExtension';

    return p.join(directory.path, fileName);
  }
}
