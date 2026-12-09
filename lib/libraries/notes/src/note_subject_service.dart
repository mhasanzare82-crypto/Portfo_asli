import '../../../repositories/note_subject_repository.dart';

/// Owns the application-facing lifecycle and hierarchy of note subjects.
class NoteSubjectService {
  NoteSubjectService._();

  static final NoteSubjectService instance = NoteSubjectService._();

  final NoteSubjectRepository _repository = NoteSubjectRepository.instance;

  Future<int> createSubject({required String name, int? parentId}) =>
      _repository.createSubject(name: name, parentId: parentId);
  Future<void> updateSubject({required int subjectId, required String name}) =>
      _repository.updateSubject(subjectId: subjectId, name: name);
  Future<void> moveSubject({required int subjectId, int? parentId}) =>
      _repository.moveSubject(subjectId: subjectId, parentId: parentId);
  Future<void> makeRootSubject(int subjectId) => _repository.makeRootSubject(subjectId);
  Future<void> makeChildSubject({required int subjectId, required int parentId}) =>
      _repository.makeChildSubject(subjectId: subjectId, parentId: parentId);
  Future<void> deleteSubject(int subjectId) => _repository.deleteSubject(subjectId);
  Future<List<Map<String, Object?>>> getAllSubjects() => _repository.getAllSubjects();
  Future<List<Map<String, Object?>>> getRootSubjects() => _repository.getRootSubjects();
  Future<List<Map<String, Object?>>> getChildren(int parentId) => _repository.getChildren(parentId);
  Future<Map<String, Object?>?> getSubject(int subjectId) => _repository.getSubject(subjectId);
  Future<List<Map<String, Object?>>> searchSubjects(String query) => _repository.searchSubjects(query);
  Future<int> getChildrenCount(int subjectId) => _repository.getChildrenCount(subjectId);
  Future<int> getNotesCount(int subjectId) => _repository.getNotesCount(subjectId);
  Future<String> getSubjectPath(int subjectId) => _repository.getSubjectPath(subjectId);
}
