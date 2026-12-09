import '../../../repositories/note_subject_repository.dart';

/// Owns the application-facing lifecycle and hierarchy of note subjects.
class NoteSubjectService {
  NoteSubjectService._();

  static final NoteSubjectService instance = NoteSubjectService._();

  final NoteSubjectRepository _repository = NoteSubjectRepository.instance;

  Future<int> createSubject({required String name, int? parentId}) async {
    final value = name.trim();
    if (value.isEmpty) {
      throw Exception('نام موضوع نمی‌تواند خالی باشد.');
    }

    final duplicate = await _repository.findSubjectAtParent(
      name: value,
      parentId: parentId,
    );
    if (duplicate != null) {
      throw Exception('این موضوع در این سطح قبلاً وجود دارد.');
    }

    return _repository.insertSubjectRecord(name: value, parentId: parentId);
  }

  Future<void> updateSubject({
    required int subjectId,
    required String name,
  }) async {
    final value = name.trim();
    if (value.isEmpty) {
      throw Exception('نام موضوع نمی‌تواند خالی باشد.');
    }

    final current = await _repository.getSubject(subjectId);
    if (current == null) {
      throw Exception('موضوع پیدا نشد.');
    }

    final rawParentId = current['parent_id'];
    final parentId = rawParentId is num ? rawParentId.toInt() : null;
    final duplicate = await _repository.findSubjectAtParent(
      name: value,
      parentId: parentId,
      excludingSubjectId: subjectId,
    );
    if (duplicate != null) {
      throw Exception('موضوع مشابهی در این سطح وجود دارد.');
    }

    await _repository.updateSubjectNameRecord(
      subjectId: subjectId,
      name: value,
    );
  }

  Future<void> moveSubject({required int subjectId, int? parentId}) async {
    if (parentId == subjectId) {
      throw Exception('یک موضوع نمی‌تواند والد خودش باشد.');
    }

    if (parentId != null &&
        await _repository.isDescendantOf(parentId, subjectId)) {
      throw Exception('انتقال به زیرموضوع خودش امکان‌پذیر نیست.');
    }

    final current = await _repository.getSubject(subjectId);
    if (current == null) {
      throw Exception('موضوع پیدا نشد.');
    }

    final currentName = current['subject_name']?.toString() ?? '';
    final duplicate = await _repository.findSubjectAtParent(
      name: currentName,
      parentId: parentId,
      excludingSubjectId: subjectId,
    );
    if (duplicate != null) {
      throw Exception('موضوع مشابهی در مقصد وجود دارد.');
    }

    await _repository.updateSubjectParentRecord(
      subjectId: subjectId,
      parentId: parentId,
    );
  }

  Future<void> makeRootSubject(int subjectId) =>
      moveSubject(subjectId: subjectId, parentId: null);

  Future<void> makeChildSubject({
    required int subjectId,
    required int parentId,
  }) => moveSubject(subjectId: subjectId, parentId: parentId);

  Future<void> deleteSubject(int subjectId) =>
      _repository.deleteSubject(subjectId);
  Future<List<Map<String, Object?>>> getAllSubjects() => _repository.getAllSubjects();
  Future<List<Map<String, Object?>>> getRootSubjects() => _repository.getRootSubjects();
  Future<List<Map<String, Object?>>> getChildren(int parentId) => _repository.getChildren(parentId);
  Future<Map<String, Object?>?> getSubject(int subjectId) => _repository.getSubject(subjectId);
  Future<List<Map<String, Object?>>> searchSubjects(String query) => _repository.searchSubjects(query);
  Future<int> getChildrenCount(int subjectId) => _repository.getChildrenCount(subjectId);
  Future<int> getNotesCount(int subjectId) => _repository.getNotesCount(subjectId);
  Future<String> getSubjectPath(int subjectId) => _repository.getSubjectPath(subjectId);
}
