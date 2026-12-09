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
  }) async {
    final nextOrder = await _repository.getNextItemOrder(category);
    return _repository.insertItemRecord(
      title: title.trim(),
      category: category,
      itemType: itemType,
      isRequired: isRequired,
      isEnabled: isEnabled,
      folderName: folderName.trim(),
      itemOrder: nextOrder,
    );
  }

  Future<void> updateItem({
    required int itemId,
    required String title,
    required String category,
    required String itemType,
    required bool isRequired,
    String folderName = '',
  }) => _repository.updateItemRecord(
        itemId: itemId,
        title: title.trim(),
        category: category,
        itemType: itemType,
        isRequired: isRequired,
        folderName: folderName.trim(),
      );
  Future<void> setEnabled(int itemId, bool enabled) =>
      _repository.setEnabled(itemId, enabled);
  Future<void> deleteItem(int itemId) => _repository.deleteItem(itemId);
  /// Applies answer semantics in the application layer:
  /// blank values remove the saved answer; nonblank values are preserved
  /// exactly as entered. Persistence remains one atomic database transaction.
  Future<void> saveTradeValues(String tradeId, Map<int, String> values) async {
    final valuesToSave = <int, String>{};
    final itemIdsToDelete = <int>[];

    for (final entry in values.entries) {
      if (entry.value.trim().isEmpty) {
        itemIdsToDelete.add(entry.key);
      } else {
        valuesToSave[entry.key] = entry.value;
      }
    }

    await _repository.persistTradeValueRecords(
      tradeId: tradeId,
      valuesToSave: valuesToSave,
      itemIdsToDelete: itemIdsToDelete,
    );
  }
  /// Converts persisted answer rows into the domain map consumed by screens.
  Future<Map<int, String>> getTradeValues(String tradeId) async {
    final rows = await _repository.getTradeValueRecords(tradeId);
    final values = <int, String>{};

    for (final row in rows) {
      final rawItemId = row['item_id'];
      if (rawItemId is num) {
        values[rawItemId.toInt()] = row['value_text']?.toString() ?? '';
      }
    }

    return values;
  }

  /// Removes the saved answers for a trade through the persistence adapter.
  Future<void> deleteTradeValues(String tradeId) =>
      _repository.deleteTradeValueRecords(tradeId);
  Future<void> moveItemUp(int itemId) async {
    final current = await _repository.getItem(itemId);
    if (current == null) return;

    final category = current['category']?.toString() ?? '';
    final currentOrder = current['item_order'] as int? ?? 0;
    final previous = await _repository.getAdjacentItem(
      category: category,
      itemOrder: currentOrder,
      previous: true,
    );
    if (previous == null) return;

    final previousId = previous['item_id'] as int;
    final previousOrder = previous['item_order'] as int;
    await _repository.swapItemOrderRecords(
      firstItemId: itemId,
      firstOrder: currentOrder,
      secondItemId: previousId,
      secondOrder: previousOrder,
    );
  }

  Future<void> moveItemDown(int itemId) async {
    final current = await _repository.getItem(itemId);
    if (current == null) return;

    final category = current['category']?.toString() ?? '';
    final currentOrder = current['item_order'] as int? ?? 0;
    final next = await _repository.getAdjacentItem(
      category: category,
      itemOrder: currentOrder,
      previous: false,
    );
    if (next == null) return;

    final nextId = next['item_id'] as int;
    final nextOrder = next['item_order'] as int;
    await _repository.swapItemOrderRecords(
      firstItemId: itemId,
      firstOrder: currentOrder,
      secondItemId: nextId,
      secondOrder: nextOrder,
    );
  }
}
