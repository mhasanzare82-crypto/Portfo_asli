import '../../../repositories/pre_trade_repository.dart';

/// Application-facing pre-trade checklist and trade-answer operations.
class PreTradeService {
  PreTradeService({PreTradeRepository? repository})
      : _repository = repository ?? PreTradeRepository();

  static final PreTradeService instance = PreTradeService();

  final PreTradeRepository _repository;

  Future<List<Map<String, dynamic>>> getAllItems({
    String? category,
    bool enabledOnly = false,
  }) => _repository.getAllItems(category: category, enabledOnly: enabledOnly);

  Future<List<Map<String, dynamic>>> getEnabledItems(String category) =>
      _repository.getEnabledItems(category);
  Future<Map<String, dynamic>?> getItem(int itemId) => _repository.getItem(itemId);
  Future<int> createItem({
    required String title,
    required String category,
    required String itemType,
    bool isRequired = false,
    bool isEnabled = true,
    String folderName = '',
  }) => _repository.createItem(
    title: title,
    category: category,
    itemType: itemType,
    isRequired: isRequired,
    isEnabled: isEnabled,
    folderName: folderName,
  );
  Future<void> updateItem({
    required int itemId,
    required String title,
    required String category,
    required String itemType,
    required bool isRequired,
    String folderName = '',
  }) => _repository.updateItem(
    itemId: itemId,
    title: title,
    category: category,
    itemType: itemType,
    isRequired: isRequired,
    folderName: folderName,
  );
  Future<void> setEnabled(int itemId, bool enabled) =>
      _repository.setEnabled(itemId, enabled);
  Future<void> deleteItem(int itemId) => _repository.deleteItem(itemId);
  Future<void> saveTradeValues(String tradeId, Map<int, String> values) =>
      _repository.saveTradeValues(tradeId, values);
  Future<Map<int, String>> getTradeValues(String tradeId) =>
      _repository.getTradeValues(tradeId);
  Future<void> deleteTradeValues(String tradeId) =>
      _repository.deleteTradeValues(tradeId);
  Future<void> moveItemUp(int itemId) => _repository.moveItemUp(itemId);
  Future<void> moveItemDown(int itemId) => _repository.moveItemDown(itemId);
}
