import 'package:path/path.dart' as p;

import '../../../repositories/trade_note_repository.dart';
import 'note_media_storage_service.dart';

/// Application-facing operations for trade notes.
///
/// The repository remains the persistence adapter and retains its legacy API.
/// Screens depend on this service so note workflows can be moved here without
/// changing their existing data contract or user-visible behavior.
class TradeNoteService {
  TradeNoteService._();

  static final TradeNoteService instance = TradeNoteService._();

  final TradeNoteRepository _repository = TradeNoteRepository.instance;

  Future<int> createNote({
    required String title,
    required String content,
    String? subject,
    String? noteType,
    String? assetSymbol,
    int? tradeId,
    String? source,
    String? sourceFileName,
    List<int>? subjectIds,
    List<int>? tagIds,
    List<int>? tags,
  }) async {
    final trimmedSubject = subject?.trim();
    final trimmedAsset = assetSymbol?.trim();
    final normalizedType = noteType?.trim().isEmpty == true
        ? 'عمومی'
        : (noteType ?? 'عمومی');

    final now = DateTime.now().toIso8601String();
    final noteId = await _repository.insertNoteRecord({
      'title': title.trim(),
      'content': content,
      'subject': trimmedSubject == null || trimmedSubject.isEmpty
          ? null
          : trimmedSubject,
      'note_type': normalizedType,
      'asset_symbol':
          trimmedAsset == null || trimmedAsset.isEmpty ? null : trimmedAsset,
      'trade_id': tradeId,
      'source': source,
      'source_file_name': sourceFileName,
      'created_at': now,
      'updated_at': now,
    });

    if (subjectIds != null && subjectIds.isNotEmpty) {
      await _repository.setNoteSubjects(noteId, subjectIds);
    }

    final finalTagIds = <int>{...?tagIds, ...?tags}.toList();
    if (finalTagIds.isNotEmpty) {
      await _repository.setNoteTags(noteId, finalTagIds);
    }

    return noteId;
  }

  Future<int> updateNote({
    required int noteId,
    String? title,
    String? content,
    String? subject,
    String? noteType,
    String? assetSymbol,
    int? tradeId,
    String? source,
    String? sourceFileName,
    List<int>? subjectIds,
    List<int>? tagIds,
  }) async {
    final values = <String, Object?>{
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (title != null) values['title'] = title.trim();
    if (content != null) values['content'] = content;
    if (subject != null) {
      final value = subject.trim();
      values['subject'] = value.isEmpty ? null : value;
    }
    if (noteType != null) {
      final value = noteType.trim();
      values['note_type'] = value.isEmpty ? 'عمومی' : value;
    }
    if (assetSymbol != null) {
      final value = assetSymbol.trim();
      values['asset_symbol'] = value.isEmpty ? null : value;
    }
    if (tradeId != null) values['trade_id'] = tradeId;
    if (source != null) values['source'] = source;
    if (sourceFileName != null) values['source_file_name'] = sourceFileName;

    final result = await _repository.updateNoteRecord(
      noteId: noteId,
      values: values,
    );

    if (subjectIds != null) {
      await _repository.setNoteSubjects(noteId, subjectIds);
    }
    if (tagIds != null) {
      await _repository.setNoteTags(noteId, tagIds);
    }

    return result;
  }

  /// Removes note media from disk before deleting the note record.
  /// Filesystem failures are intentionally non-fatal, matching legacy behavior.
  Future<int> deleteNote(int noteId) async {
    final media = await _repository.getMediaForNote(noteId);
    for (final item in media) {
      final path = item['file_path']?.toString();
      if (path == null || path.isEmpty) continue;
      try {
        await NoteMediaStorageService.instance.deleteMediaFile(path);
      } catch (_) {
        // Preserve the previous best-effort cleanup behavior.
      }
    }

    try {
      await NoteMediaStorageService.instance.deleteNoteStorage(noteId);
    } catch (_) {
      // The note record must still be removable if stale files cannot be deleted.
    }

    return _repository.deleteNoteRecord(noteId);
  }
  Future<Map<String, dynamic>?> getNote(int noteId) => _repository.getNote(noteId);
  Future<List<Map<String, dynamic>>> getNotesByAsset(String assetSymbol) =>
      _repository.getNotesByAsset(assetSymbol);
  Future<List<Map<String, dynamic>>> getNotesBySubject(String subject) =>
      _repository.getNotesBySubject(subject);

  Future<List<Map<String, dynamic>>> getNotesByTag(String tagName) =>
      _repository.getNotesByTag(tagName);
  Future<List<Map<String, dynamic>>> getAllNotes() => _repository.getAllNotes();
  /// Normalizes user search text before handing query execution to storage.
  Future<List<Map<String, dynamic>>> searchNotes(String query) {
    final words = query
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    return _repository.searchNoteRecords(words);
  }
  Future<List<Map<String, dynamic>>> searchNoteMatches(String query) => _repository.searchNoteMatches(query);
  Future<List<Map<String, dynamic>>> getSubjectsForNote(int noteId) => _repository.getSubjectsForNote(noteId);
  Future<List<int>> getSubjectIdsForNote(int noteId) => _repository.getSubjectIdsForNote(noteId);
  Future<List<String>> getSubjectNamesForNote(int noteId) => _repository.getSubjectNamesForNote(noteId);
  Future<List<Map<String, dynamic>>> getTagsForNote(int noteId) => _repository.getTagsForNote(noteId);
  Future<List<int>> getTagIdsForNote(int noteId) => _repository.getTagIdsForNote(noteId);
  Future<List<String>> getTagNamesForNote(int noteId) => _repository.getTagNamesForNote(noteId);
  Future<void> setNoteSubjects(int noteId, List<int> subjectIds) => _repository.setNoteSubjects(noteId, subjectIds);
  Future<void> setNoteTags(int noteId, List<int> tagIds) => _repository.setNoteTags(noteId, tagIds);
  Future<List<Map<String, dynamic>>> getMediaForNote(int noteId) =>
      _repository.getMediaForNote(noteId);

  Future<List<Map<String, dynamic>>> getImagesForNote(int noteId) =>
      _repository.getImagesForNote(noteId);

  Future<List<Map<String, dynamic>>> getAudioForNote(int noteId) =>
      _repository.getAudioForNote(noteId);

  /// Validates media type and allocates its order before persistence.
  Future<int> addMedia({
    required int noteId,
    required String mediaType,
    required String filePath,
    String? fileName,
    int? mediaOrder,
  }) async {
    final type = mediaType.trim().toLowerCase();
    if (type != 'image' && type != 'audio') {
      throw Exception('نوع رسانه باید image یا audio باشد.');
    }

    final lastOrder = mediaOrder == null
        ? await _repository.getNextMediaOrderRecord(noteId)
        : null;
    final order = mediaOrder ?? (lastOrder == null ? 0 : lastOrder + 1);

    return _repository.insertMediaRecord(
      noteId: noteId,
      mediaType: type,
      filePath: filePath,
      fileName: fileName ?? p.basename(filePath),
      mediaOrder: order,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> updateMediaPath({
    required int mediaId,
    required String filePath,
    String? fileName,
  }) async {
    await _repository.updateMediaRecordPath(
      mediaId: mediaId,
      filePath: filePath,
      fileName: fileName,
    );
  }

  /// Deletes the file, removes its database row, then compacts remaining order.
  Future<int> deleteMedia(int mediaId) async {
    final media = await _repository.getMediaRecord(mediaId);
    if (media == null) return 0;

    final path = media['file_path']?.toString();
    if (path != null && path.isNotEmpty) {
      try {
        await NoteMediaStorageService.instance.deleteMediaFile(path);
      } catch (_) {
        // Keep the legacy best-effort file cleanup semantics.
      }
    }

    final result = await _repository.deleteMediaRecord(mediaId);
    final rawNoteId = media['note_id'];
    if (rawNoteId is num) {
      final noteId = rawNoteId.toInt();
      final remaining = await _repository.getMediaForNote(noteId);
      final ids = remaining
          .map((row) => row['media_id'])
          .whereType<num>()
          .map((id) => id.toInt())
          .toList();
      await _repository.reorderMedia(noteId, ids);
    }
    return result;
  }

  Future<void> reorderMedia(int noteId, List<int> mediaIds) =>
      _repository.reorderMedia(noteId, mediaIds);

  Future<int> getMediaCount(int noteId) => _repository.getMediaCount(noteId);
  Future<int> getImageCount(int noteId) => _repository.getImageCount(noteId);
  Future<int> getAudioCount(int noteId) => _repository.getAudioCount(noteId);
  Future<String> copyMediaToNoteStorage({
    required int noteId,
    required String sourcePath,
    String? mediaType,
    String? fileName,
    String? extension,
  }) => NoteMediaStorageService.instance.copyMediaToNoteStorage(
    noteId: noteId,
    sourcePath: sourcePath,
    mediaType: mediaType,
    fileName: fileName,
    extension: extension,
  );
}
