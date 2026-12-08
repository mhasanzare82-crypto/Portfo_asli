import 'package:flutter_test/flutter_test.dart';
import 'package:lbank_gold/libraries/analytics/analytics.dart';
import 'package:lbank_gold/models/trade.dart';

Trade makeTrade({
  required String id,
  required double exitPrice,
  required DateTime exitTime,
  TradeDirection direction = TradeDirection.long,
  TradeType type = TradeType.scalp,
  String symbol = 'BTCUSDT',
  String timeframe = '5m',
}) {
  return Trade(
    tradeId: id,
    assetSymbol: symbol,
    tradeDirection: direction,
    tradeType: type,
    tradeStatus: TradeStatus.closed,
    tradeTimeframe: timeframe,
    entryPrice: 100,
    exitPrice: exitPrice,
    volumeAmount: 100,
    entryTime: DateTime.utc(2026, 1, 1),
    exitTime: exitTime,
  );
}

void main() {
  group('TradePerformanceAnalytics', () {
    final first = makeTrade(
      id: '1',
      exitPrice: 110,
      exitTime: DateTime.utc(2026, 1, 2),
    );
    final second = makeTrade(
      id: '2',
      exitPrice: 105,
      exitTime: DateTime.utc(2026, 1, 3),
      direction: TradeDirection.short,
      type: TradeType.day,
      symbol: 'ETHUSDT',
      timeframe: '15m',
    );

    test('calculates total, profit, loss and win rate', () {
      final analytics = TradePerformanceAnalytics([first, second]);

      expect(analytics.pnl(first), 10);
      expect(analytics.pnl(second), -5);
      expect(analytics.totalPnl, 5);
      expect(analytics.totalProfit, 10);
      expect(analytics.totalLoss, 5);
      expect(analytics.winningTrades, 1);
      expect(analytics.losingTrades, 1);
      expect(analytics.winRate, 50);
      expect(analytics.averagePnl, 2.5);
    });

    test('groups performance by symbol, direction, type and timeframe', () {
      final analytics = TradePerformanceAnalytics([first, second]);

      expect(analytics.assetPnl, {'BTCUSDT': 10, 'ETHUSDT': -5});
      expect(analytics.directionPnl, {'Long': 10, 'Short': -5});
      expect(analytics.typePnl, {'Scalp': 10, 'Day Trade': -5});
      expect(analytics.timeframePnl, {'5m': 10, '15m': -5});
    });

    test('finds best, worst and maximum realized drawdown', () {
      final analytics = TradePerformanceAnalytics([first, second]);

      expect(analytics.bestTrade?.tradeId, '1');
      expect(analytics.worstTrade?.tradeId, '2');
      expect(analytics.maximumDrawdown, 5);
    });

    test('handles empty reports safely', () {
      final analytics = TradePerformanceAnalytics([]);

      expect(analytics.totalPnl, 0);
      expect(analytics.winRate, 0);
      expect(analytics.bestTrade, isNull);
      expect(analytics.worstTrade, isNull);
      expect(analytics.maximumDrawdown, 0);
      expect(analytics.currentBalance(250), 250);
    });
  });
}
