import '../../../models/trade.dart';
import '../../trade_tools/pnl.dart';

/// Pure trade-closing calculation. It does not access the database or UI.
class TradeClosePlan {
  const TradeClosePlan({
    required this.closedTrade,
    required this.remainingTrade,
    required this.finalPnl,
    required this.finalRoiPercent,
    required this.finalRoiDollar,
    required this.finalRiskReward,
    required this.maxDrawdownPercent,
    required this.maxDrawdownDollar,
    required this.maxDrawdownMarginPercent,
    required this.durationSeconds,
    required this.closeRatio,
    required this.isPartialClose,
  });

  final Trade closedTrade;
  final Trade? remainingTrade;
  final double finalPnl;
  final double finalRoiPercent;
  final double finalRoiDollar;
  final double finalRiskReward;
  final double maxDrawdownPercent;
  final double maxDrawdownDollar;
  final double maxDrawdownMarginPercent;
  final int durationSeconds;
  final double closeRatio;
  final bool isPartialClose;

  factory TradeClosePlan.create({
    required Trade trade,
    required double exitPrice,
    required DateTime exitTime,
    required double closePercent,
    required double finalRiskReward,
    required double currentDrawdownPercent,
  }) {
    if (exitPrice <= 0) {
      throw ArgumentError.value(exitPrice, 'exitPrice', 'Must be positive');
    }
    if (closePercent <= 0 || closePercent > 100) {
      throw ArgumentError.value(closePercent, 'closePercent', 'Must be in (0, 100]');
    }

    final closeRatio = closePercent / 100;
    final isPartialClose = closePercent < 99.999;
    final closedVolume = trade.volumeAmount * closeRatio;
    final closedMargin = trade.marginAmount * closeRatio;
    final closedTrade = trade.copyWith(
      tradeId: isPartialClose
          ? '${trade.tradeId}_partial_${exitTime.microsecondsSinceEpoch}'
          : trade.tradeId,
      volumeAmount: closedVolume,
      marginAmount: closedMargin,
      tradeFee: trade.tradeFee * closeRatio,
      imagePaths: isPartialClose ? const <String>[] : trade.imagePaths,
    );

    final finalPnl = PnlCalculator.netPnl(closedTrade, exitPrice);
    final finalRoiPercent = closedTrade.marginAmount > 0
        ? (finalPnl / closedTrade.marginAmount) * 100
        : 0.0;
    final maxDrawdownPercent = currentDrawdownPercent > trade.maxDrawdownPricePercent
        ? currentDrawdownPercent
        : trade.maxDrawdownPricePercent;
    final maxDrawdownDollar = closedTrade.volumeAmount * maxDrawdownPercent / 100;
    final maxDrawdownMarginPercent = closedTrade.marginAmount > 0
        ? (maxDrawdownDollar / closedTrade.marginAmount) * 100
        : 0.0;
    final duration = exitTime.difference(trade.entryTime).inSeconds;

    final updatedClosedTrade = closedTrade.copyWith(
      tradeStatus: TradeStatus.closed,
      exitPrice: exitPrice,
      exitTime: exitTime,
      finalPnl: finalPnl,
      finalRoiPercent: finalRoiPercent,
      finalRoiDollar: finalPnl,
      finalRiskReward: finalRiskReward,
      maxDrawdownPricePercent: maxDrawdownPercent,
      maxDrawdownDollar: maxDrawdownDollar,
      maxDrawdownMarginPercent: maxDrawdownMarginPercent,
      durationSeconds: duration < 0 ? 0 : duration,
    );

    final remainingTrade = isPartialClose
        ? trade.copyWith(
            volumeAmount: (trade.volumeAmount - closedVolume)
                .clamp(0.0, double.infinity)
                .toDouble(),
            marginAmount: (trade.marginAmount - closedMargin)
                .clamp(0.0, double.infinity)
                .toDouble(),
            tradeFee: trade.tradeFee * (1 - closeRatio),
          )
        : null;

    return TradeClosePlan(
      closedTrade: updatedClosedTrade,
      remainingTrade: remainingTrade,
      finalPnl: finalPnl,
      finalRoiPercent: finalRoiPercent,
      finalRoiDollar: finalPnl,
      finalRiskReward: finalRiskReward,
      maxDrawdownPercent: maxDrawdownPercent,
      maxDrawdownDollar: maxDrawdownDollar,
      maxDrawdownMarginPercent: maxDrawdownMarginPercent,
      durationSeconds: duration < 0 ? 0 : duration,
      closeRatio: closeRatio,
      isPartialClose: isPartialClose,
    );
  }
}
