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
  /// Blank input clears a saved value; nonblank input is retained verbatim.
  /// The repository persists both sets atomically.
  Future<void> saveTradeValues(
    String tradeId,
    Map<int, String> values,
  ) async {
    final valuesToSave = <int, String>{};
    final fieldIdsToDelete = <int>[];

    for (final entry in values.entries) {
      if (entry.value.trim().isEmpty) {
        fieldIdsToDelete.add(entry.key);
      } else {
        valuesToSave[entry.key] = entry.value;
      }
    }

    await _repository.persistTradeValueRecords(
      tradeId: tradeId,
      valuesToSave: valuesToSave,
      fieldIdsToDelete: fieldIdsToDelete,
    );
  }
  /// Maps persisted custom-field rows into the domain value map.
  Future<Map<int, String>> getTradeValues(String tradeId) async {
    final rows = await _repository.getTradeValueRecords(tradeId);
    final values = <int, String>{};

    for (final row in rows) {
      final rawFieldId = row['field_id'];
      if (rawFieldId is num) {
        values[rawFieldId.toInt()] = row['value_text']?.toString() ?? '';
      }
    }

    return values;
  }

  /// Deletes only values attached to the requested trade.
  Future<void> deleteTradeValues(String tradeId) =>
      _repository.deleteTradeValueRecords(tradeId);
}
