import '../../../models/trade.dart';
import '../../trade_tools/pnl.dart';

/// Centralized portfolio-level PnL and exposure calculations.
///
/// This class preserves the dashboard's existing calculation conventions.
/// It has no UI or persistence dependencies.
class TradePortfolioAnalytics {
  TradePortfolioAnalytics({
    required Iterable<Trade> openTrades,
    required Iterable<Trade> closedTrades,
    required Map<String, double> livePrices,
  })  : openTrades = List<Trade>.unmodifiable(openTrades),
        closedTrades = List<Trade>.unmodifiable(closedTrades),
        livePrices = Map<String, double>.unmodifiable(livePrices);

  final List<Trade> openTrades;
  final List<Trade> closedTrades;
  final Map<String, double> livePrices;

  double get openPnl => PnlCalculator.openTradesPnl(openTrades, livePrices);

  double get closedPnl => PnlCalculator.closedTradesPnl(closedTrades);

  double get combinedPnl => openPnl + closedPnl;

  /// Dashboard's realized-PnL convention: calculate from each exit price.
  double closedTradePnl(Trade trade) {
    final exitPrice = trade.exitPrice;
    if (exitPrice == null) return 0;
    return PnlCalculator.netPnl(trade, exitPrice);
  }

  double get totalPnl =>
      closedTrades.fold(0, (sum, trade) => sum + closedTradePnl(trade));

  double get totalProfit => closedTrades.fold(0, (sum, trade) {
        final value = closedTradePnl(trade);
        return sum + (value > 0 ? value : 0);
      });

  double get totalLoss => closedTrades.fold(0, (sum, trade) {
        final value = closedTradePnl(trade);
        return sum + (value < 0 ? value.abs() : 0);
      });

  double get averageTradePnl =>
      closedTrades.isEmpty ? 0 : totalPnl / closedTrades.length;

  double get totalVolume =>
      closedTrades.fold(0, (sum, trade) => sum + trade.volumeAmount);

  double get totalMargin =>
      closedTrades.fold(0, (sum, trade) => sum + trade.marginAmount);

  double get pnlVolumePercent =>
      totalVolume <= 0 ? 0 : totalPnl / totalVolume * 100;

  double get pnlMarginPercent =>
      totalMargin <= 0 ? 0 : totalPnl / totalMargin * 100;

  double pnlInitialBalancePercent(double initialBalance) =>
      initialBalance <= 0 ? 0 : totalPnl / initialBalance * 100;

  double pnlCurrentBalancePercent(double initialBalance) {
    final balance = initialBalance + totalPnl;
    return balance <= 0 ? 0 : totalPnl / balance * 100;
  }

  int get winningTradeCount =>
      closedTrades.where((trade) => closedTradePnl(trade) > 0).length;

  int get losingTradeCount =>
      closedTrades.where((trade) => closedTradePnl(trade) < 0).length;

  double get averageEntryPrice {
    final eligible = [...openTrades, ...closedTrades].where(
      (trade) =>
          trade.entryPrice != null &&
          trade.entryPrice! > 0 &&
          trade.volumeAmount > 0,
    );
    var totalPriceVolume = 0.0;
    var totalEligibleVolume = 0.0;
    for (final trade in eligible) {
      totalPriceVolume += trade.entryPrice! * trade.volumeAmount;
      totalEligibleVolume += trade.volumeAmount;
    }
    return totalEligibleVolume <= 0
        ? 0
        : totalPriceVolume / totalEligibleVolume;
  }

  double get totalRiskReward {
    var totalRisk = 0.0;
    var totalReward = 0.0;
    for (final trade in [...openTrades, ...closedTrades]) {
      final risk = PnlCalculator.riskDistance(trade);
      final reward = PnlCalculator.rewardDistance(trade);
      if (risk > 0) {
        totalRisk += risk;
        totalReward += reward;
      }
    }
    return totalRisk <= 0 ? 0 : totalReward / totalRisk;
  }
}
