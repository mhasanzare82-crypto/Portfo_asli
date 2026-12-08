import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';

class TradeChartHistoryRepository {
  TradeChartHistoryRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<Map<String, dynamic>?> getHistory(String tradeId) async {
    final db = await _database.database;
    final rows = await db.query(
      'trade_chart_history',
      where: 'trade_id = ?',
      whereArgs: [tradeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    try {
      final candles = jsonDecode(row['candles_json']?.toString() ?? '[]');
      final points = jsonDecode(row['pnl_points_json']?.toString() ?? '[]');
      return {
        'asset_symbol': row['asset_symbol']?.toString() ?? '',
        'trade_signature': row['trade_signature']?.toString() ?? '',
        'candle_interval': row['candle_interval']?.toString() ?? '1m',
        'candles': candles is List ? candles : <dynamic>[],
        'pnl_points': points is List ? points : <dynamic>[],
      };
    } on FormatException {
      return null;
    }
  }

  Future<void> saveHistory({
    required String tradeId,
    required String assetSymbol,
    required String tradeSignature,
    required String candleInterval,
    required List<Map<String, Object?>> candles,
    required List<Map<String, Object?>> pnlPoints,
  }) async {
    final db = await _database.database;
    await db.insert(
      'trade_chart_history',
      {
        'trade_id': tradeId,
        'asset_symbol': assetSymbol,
        'trade_signature': tradeSignature,
        'candle_interval': candleInterval,
        'candles_json': jsonEncode(candles),
        'pnl_points_json': jsonEncode(pnlPoints),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
