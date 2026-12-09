import '../../../repositories/note_tag_repository.dart';

/// Owns the application-facing lifecycle of note tags.
class NoteTagService {
  NoteTagService._();

  static final NoteTagService instance = NoteTagService._();

  final NoteTagRepository _repository = NoteTagRepository.instance;

  Future<int> createTag(String name) => _repository.createTag(name);
  Future<void> updateTag({required int tagId, required String name}) =>
      _repository.updateTag(tagId: tagId, name: name);
  Future<void> deleteTag(int tagId) => _repository.deleteTag(tagId);
  Future<List<Map<String, Object?>>> getAllTags() => _repository.getAllTags();
  Future<List<Map<String, Object?>>> searchTags(String query) => _repository.searchTags(query);
  Future<Map<String, Object?>?> getTag(int tagId) => _repository.getTag(tagId);
  Future<void> addTagToNote({required int noteId, required int tagId}) =>
      _repository.addTagToNote(noteId: noteId, tagId: tagId);
  Future<void> removeTagFromNote({required int noteId, required int tagId}) =>
      _repository.removeTagFromNote(noteId: noteId, tagId: tagId);
  Future<List<Map<String, Object?>>> getTagsForNote(int noteId) =>
      _repository.getTagsForNote(noteId);
  Future<List<Map<String, Object?>>> getNotesByTag(int tagId) =>
      _repository.getNotesByTag(tagId);
  Future<int> getNotesCount(int tagId) => _repository.getNotesCount(tagId);
}
