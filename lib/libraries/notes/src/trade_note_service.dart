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

  Future<int> deleteNote(int noteId) => _repository.deleteNote(noteId);
  Future<Map<String, dynamic>?> getNote(int noteId) => _repository.getNote(noteId);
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
  Future<List<Map<String, dynamic>>> getMediaForNote(int noteId) => _repository.getMediaForNote(noteId);
  Future<int> addMedia({
    required int noteId,
    required String mediaType,
    required String filePath,
    String? fileName,
    int? mediaOrder,
  }) => _repository.addMedia(
    noteId: noteId,
    mediaType: mediaType,
    filePath: filePath,
    fileName: fileName,
    mediaOrder: mediaOrder,
  );
  Future<void> updateMediaPath({
    required int mediaId,
    required String filePath,
    String? fileName,
  }) => _repository.updateMediaPath(
    mediaId: mediaId,
    filePath: filePath,
    fileName: fileName,
  );
  Future<int> deleteMedia(int mediaId) => _repository.deleteMedia(mediaId);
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
