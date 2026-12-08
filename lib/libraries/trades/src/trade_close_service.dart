import 'package:sqflite/sqflite.dart';

import '../../../database/app_database.dart';
import '../../../models/trade.dart';
import 'trade_close_plan.dart';
import 'trade_pnl_tracking_service.dart';

/// Coordinates the database changes for a full or partial trade close.
///
/// All trade-row and PnL-history mutations are committed in one SQLite
/// transaction. File-system work (such as chart image generation) stays
/// outside this service and must happen only after this operation succeeds.
class TradeCloseService {
  TradeCloseService({
    AppDatabase? database,
  }) : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<void> close({
    required String sourceTradeId,
    required TradeClosePlan plan,
  }) async {
    final db = await _database.database;

    await db.transaction((txn) async {
      final sourceRows = await txn.query(
        'trades',
        columns: ['trade_id', 'trade_status'],
        where: 'trade_id = ?',
        whereArgs: [sourceTradeId],
        limit: 1,
      );

      if (sourceRows.isEmpty ||
          sourceRows.first['trade_status'] != TradeStatus.open.name) {
        throw StateError('Open trade not found: $sourceTradeId');
      }

      if (plan.isPartialClose) {
        final remainingTrade = plan.remainingTrade;
        if (remainingTrade == null ||
            remainingTrade.tradeId != sourceTradeId) {
          throw StateError('Invalid partial-close plan.');
        }

        // Insert the closed portion first so its history rows satisfy the FK.
        await txn.insert(
          'trades',
          plan.closedTrade.toMap(),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );

        final updatedRows = await txn.update(
          'trades',
          remainingTrade.toMap(),
          where: 'trade_id = ? AND trade_status = ?',
          whereArgs: [sourceTradeId, TradeStatus.open.name],
        );
        if (updatedRows != 1) {
          throw StateError('Open trade changed while it was being closed.');
        }

        await _splitHistory(
          txn,
          sourceTradeId: sourceTradeId,
          closedTrade: plan.closedTrade,
          closeRatio: plan.closeRatio,
        );
      } else {
        final updatedRows = await txn.update(
          'trades',
          plan.closedTrade.toMap(),
          where: 'trade_id = ? AND trade_status = ?',
          whereArgs: [sourceTradeId, TradeStatus.open.name],
        );
        if (updatedRows != 1) {
          throw StateError('Open trade changed while it was being closed.');
        }

        await _insertFinalHistorySample(txn, plan.closedTrade);
      }
    });

    // Background tracking is a post-commit side effect, never part of the
    // SQLite transaction.
    await TradePnlTrackingService.syncService();
  }

  Future<void> _splitHistory(
    Transaction txn, {
    required String sourceTradeId,
    required Trade closedTrade,
    required double closeRatio,
  }) async {
    final sourceRows = await txn.query(
      'trade_pnl_history',
      where: 'trade_id = ?',
      whereArgs: [sourceTradeId],
      orderBy: 'recorded_at ASC',
    );

    for (final sourceRow in sourceRows) {
      final copy = Map<String, Object?>.from(sourceRow)
        ..remove('id')
        ..['trade_id'] = closedTrade.tradeId
        ..['pnl_usdt'] =
            (sourceRow['pnl_usdt'] as num).toDouble() * closeRatio;

      await txn.insert(
        'trade_pnl_history',
        copy,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await txn.rawUpdate(
      'UPDATE trade_pnl_history SET pnl_usdt = pnl_usdt * ? WHERE trade_id = ?',
      [1 - closeRatio, sourceTradeId],
    );

    await _insertFinalHistorySample(txn, closedTrade);
  }

  Future<void> _insertFinalHistorySample(
    Transaction txn,
    Trade trade,
  ) async {
    final exitPrice = trade.exitPrice;
    final exitTime = trade.exitTime;
    if (exitPrice == null || exitPrice <= 0 || exitTime == null) return;

    await txn.insert(
      'trade_pnl_history',
      {
        'trade_id': trade.tradeId,
        'recorded_at': exitTime.toUtc().toIso8601String(),
        'market_price': exitPrice,
        'pnl_usdt': trade.finalPnl,
        'roi_percent': trade.finalRoiPercent,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
