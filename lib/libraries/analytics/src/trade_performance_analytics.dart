import '../../../models/trade.dart';
import '../../trade_tools/pnl.dart';

/// Reusable performance calculations for closed trades.
///
/// PnL intentionally follows the existing ReportsPage convention:
/// calculate net PnL from exit price and the shared PnlCalculator.
class TradePerformanceAnalytics {
  TradePerformanceAnalytics(Iterable<Trade> trades)
      : trades = List<Trade>.unmodifiable(trades);

  final List<Trade> trades;

  double pnl(Trade trade) {
    final exitPrice = trade.exitPrice;
    if (exitPrice == null) return 0;
    return PnlCalculator.netPnl(trade, exitPrice);
  }

  double get totalPnl => trades.fold(0, (sum, trade) => sum + pnl(trade));

  double get totalProfit => trades.fold(
        0,
        (sum, trade) {
          final value = pnl(trade);
          return sum + (value > 0 ? value : 0);
        },
      );

  double get totalLoss => trades.fold(
        0,
        (sum, trade) {
          final value = pnl(trade);
          return sum + (value < 0 ? value.abs() : 0);
        },
      );

  double get totalFees => trades.fold(0, (sum, trade) => sum + trade.tradeFee);

  int get winningTrades => trades.where((trade) => pnl(trade) > 0).length;

  int get losingTrades => trades.where((trade) => pnl(trade) < 0).length;

  int get breakevenTrades => trades.length - winningTrades - losingTrades;

  double get winRate =>
      trades.isEmpty ? 0 : winningTrades / trades.length * 100;

  double get averagePnl => trades.isEmpty ? 0 : totalPnl / trades.length;

  Trade? get bestTrade => trades.isEmpty
      ? null
      : trades.reduce((a, b) => pnl(a) >= pnl(b) ? a : b);

  Trade? get worstTrade => trades.isEmpty
      ? null
      : trades.reduce((a, b) => pnl(a) <= pnl(b) ? a : b);

  Map<String, double> get assetPnl => _groupBy(
        (trade) => trade.assetSymbol,
      );

  Map<String, double> get directionPnl => _groupBy(
        (trade) => trade.tradeDirection == TradeDirection.long ? 'Long' : 'Short',
        initialKeys: const ['Long', 'Short'],
      );

  Map<String, double> get typePnl => _groupBy(
        (trade) => trade.tradeType == TradeType.scalp ? 'Scalp' : 'Day Trade',
        initialKeys: const ['Scalp', 'Day Trade'],
      );

  Map<String, double> get timeframePnl => _groupBy(
        (trade) => trade.tradeTimeframe.trim().isEmpty
            ? 'Unknown'
            : trade.tradeTimeframe,
      );

  Map<String, double> _groupBy(
    String Function(Trade trade) keyOf, {
    List<String> initialKeys = const [],
  }) {
    final result = <String, double>{
      for (final key in initialKeys) key: 0,
    };
    for (final trade in trades) {
      final key = keyOf(trade);
      result[key] = (result[key] ?? 0) + pnl(trade);
    }
    return Map.unmodifiable(result);
  }

  double currentBalance(double initialBalance) => initialBalance + totalPnl;

  /// Largest peak-to-trough decline in the cumulative realized-PnL curve.
  /// Trades without an exit timestamp are ordered after timestamped trades.
  double get maximumDrawdown {
    final ordered = [...trades]
      ..sort((a, b) {
        final aTime = a.exitTime;
        final bTime = b.exitTime;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return aTime.compareTo(bTime);
      });

    var equity = 0.0;
    var peak = 0.0;
    var drawdown = 0.0;
    for (final trade in ordered) {
      equity += pnl(trade);
      if (equity > peak) peak = equity;
      final decline = peak - equity;
      if (decline > drawdown) drawdown = decline;
    }
    return drawdown;
  }
}
