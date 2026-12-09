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
  String _normalizeCategory(String value) {
    final category = value.trim();
    return category.isEmpty ? 'عمومی' : category;
  }

  Future<int> createField(CustomField field) => _repository.createField(
        field.copyWith(category: _normalizeCategory(field.category)),
      );

  Future<void> updateField(CustomField field) => _repository.updateField(
        field.copyWith(category: _normalizeCategory(field.category)),
      );

  Future<void> setFieldEnabled(int fieldId, bool enabled) =>
      _repository.setFieldEnabled(fieldId, enabled);

  /// Archive is intentionally non-destructive to preserve historical values.
  Future<void> archiveField(int fieldId) =>
      _repository.setFieldEnabled(fieldId, false);

  /// Legacy delete requests also archive; historical trade values are retained.
  Future<void> deleteField(int fieldId) => archiveField(fieldId);
  Future<void> saveTradeValues(String tradeId, Map<int, String> values) =>
      _repository.saveTradeValues(tradeId, values);
  Future<Map<int, String>> getTradeValues(String tradeId) =>
      _repository.getTradeValues(tradeId);
  Future<void> deleteTradeValues(String tradeId) =>
      _repository.deleteTradeValues(tradeId);
}
