import '../../../models/trade.dart';
import 'trade_close_plan.dart';
import 'trade_close_service.dart';
import 'trade_repository.dart';

/// Application-facing API for the trade lifecycle.
///
/// Screens should depend on this service instead of coordinating persistence,
/// close transactions, and tracking services themselves. Database details
/// remain encapsulated by [TradeRepository].
class TradeManagementService {
  static final TradeManagementService instance = TradeManagementService();

  TradeManagementService({
    TradeRepository? repository,
    TradeCloseService? closeService,
  })  : _repository = repository ?? TradeRepository(),
        _closeService = closeService ?? TradeCloseService();

  final TradeRepository _repository;
  final TradeCloseService _closeService;

  Future<void> createTrade(Trade trade) => _repository.createTrade(trade);

  Future<void> updateTrade(Trade trade) => _repository.updateTrade(trade);

  Future<void> deleteTrade(String tradeId) =>
      _repository.deleteTrade(tradeId);

  Future<Trade?> getTrade(String tradeId) =>
      _repository.getTrade(tradeId);

  Future<List<Trade>> getAllTrades() => _repository.getAllTrades();

  Future<List<Trade>> getOpenTrades() => _repository.getOpenTrades();

  Future<List<Trade>> getClosedTrades() => _repository.getClosedTrades();

  Future<List<Trade>> getOpenTradesInRange({
    required DateTime start,
    required DateTime end,
  }) =>
      _repository.getOpenTradesInRange(start: start, end: end);

  Future<List<Trade>> getClosedTradesInRange({
    required DateTime start,
    required DateTime end,
  }) =>
      _repository.getClosedTradesInRange(start: start, end: end);

  Future<List<Trade>> getTradesByAsset(String assetSymbol) =>
      _repository.getTradesByAsset(assetSymbol);

  /// Applies a precomputed close plan through the atomic close transaction.
  Future<void> closeTrade({
    required String sourceTradeId,
    required TradeClosePlan plan,
  }) {
    return _closeService.close(
      sourceTradeId: sourceTradeId,
      plan: plan,
    );
  }
}
