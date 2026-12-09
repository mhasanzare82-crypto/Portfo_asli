import '../../../models/custom_field.dart';
import '../../../repositories/custom_field_repository.dart';

/// Application-facing custom-field and per-trade value operations.
class CustomFieldService {
  CustomFieldService({CustomFieldRepository? repository})
      : _repository = repository ?? CustomFieldRepository();

  static final CustomFieldService instance = CustomFieldService();

  final CustomFieldRepository _repository;

  Future<List<CustomField>> getAllFields() => _repository.getAllFields();
  Future<List<CustomField>> getEnabledFields() => _repository.getEnabledFields();
  Future<List<CustomField>> getFieldsByCategory(String category) =>
      _repository.getFieldsByCategory(category);
  Future<List<String>> getCategories() => _repository.getCategories();
  Future<int> createField(CustomField field) => _repository.createField(field);
  Future<void> updateField(CustomField field) => _repository.updateField(field);
  Future<void> setFieldEnabled(int fieldId, bool enabled) =>
      _repository.setFieldEnabled(fieldId, enabled);
  Future<void> archiveField(int fieldId) => _repository.archiveField(fieldId);
  Future<void> deleteField(int fieldId) => _repository.deleteField(fieldId);
  Future<void> saveTradeValues(String tradeId, Map<int, String> values) =>
      _repository.saveTradeValues(tradeId, values);
  Future<Map<int, String>> getTradeValues(String tradeId) =>
      _repository.getTradeValues(tradeId);
  Future<void> deleteTradeValues(String tradeId) =>
      _repository.deleteTradeValues(tradeId);
}
