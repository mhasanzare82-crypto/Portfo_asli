import '../../../repositories/trade_note_repository.dart';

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
  }) => _repository.createNote(
    title: title,
    content: content,
    subject: subject,
    noteType: noteType,
    assetSymbol: assetSymbol,
    tradeId: tradeId,
    source: source,
    sourceFileName: sourceFileName,
    subjectIds: subjectIds,
    tagIds: tagIds,
    tags: tags,
  );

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
  }) => _repository.updateNote(
    noteId: noteId,
    title: title,
    content: content,
    subject: subject,
    noteType: noteType,
    assetSymbol: assetSymbol,
    tradeId: tradeId,
    source: source,
    sourceFileName: sourceFileName,
    subjectIds: subjectIds,
    tagIds: tagIds,
  );

  Future<int> deleteNote(int noteId) => _repository.deleteNote(noteId);
  Future<Map<String, dynamic>?> getNote(int noteId) => _repository.getNote(noteId);
  Future<List<Map<String, dynamic>>> getAllNotes() => _repository.getAllNotes();
  Future<List<Map<String, dynamic>>> searchNotes(String query) => _repository.searchNotes(query);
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
  }) => _repository.copyMediaToNoteStorage(
    noteId: noteId,
    sourcePath: sourcePath,
    mediaType: mediaType,
    fileName: fileName,
    extension: extension,
  );
}
