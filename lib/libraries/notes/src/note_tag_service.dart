import '../../../repositories/note_tag_repository.dart';

/// Owns the application-facing lifecycle of note tags.
class NoteTagService {
  NoteTagService._();

  static final NoteTagService instance = NoteTagService._();

  final NoteTagRepository _repository = NoteTagRepository.instance;

  /// Applies tag naming and uniqueness rules before persistence.
  Future<int> createTag(String name) async {
    final value = name.trim();
    if (value.isEmpty) {
      throw Exception('نام برچسب نمی‌تواند خالی باشد.');
    }

    final existing = await _repository.findTagByName(value);
    if (existing != null) {
      final rawId = existing['tag_id'];
      if (rawId is num) return rawId.toInt();
    }

    return _repository.insertTagRecord(value);
  }

  Future<void> updateTag({
    required int tagId,
    required String name,
  }) async {
    final value = name.trim();
    if (value.isEmpty) {
      throw Exception('نام برچسب نمی‌تواند خالی باشد.');
    }

    final duplicate = await _repository.findTagNameConflict(
      value,
      excludingTagId: tagId,
    );
    if (duplicate != null) {
      throw Exception('این برچسب قبلاً وجود دارد.');
    }

    await _repository.updateTagRecord(tagId: tagId, name: value);
  }

  Future<void> deleteTag(int tagId) => _repository.deleteTagRecord(tagId);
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
