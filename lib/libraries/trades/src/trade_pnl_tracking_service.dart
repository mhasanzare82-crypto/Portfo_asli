import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../trade_tools/pnl.dart';
import '../../../database/app_database.dart';
import '../../../models/trade.dart';
import '../../../services/lbank_service.dart';

class TradePnlTrackingService {
  TradePnlTrackingService._();

  static bool _initialized = false;

  static void initialize() {
    if (!Platform.isAndroid || _initialized) return;
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'trade_pnl_history',
        channelName: 'پایش تاریخچه سود و زیان',
        channelDescription: 'ثبت قیمت و سود و زیان معاملات باز',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(60000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
    _initialized = true;
  }

  static Future<void> syncService() async {
    if (!Platform.isAndroid) return;
    initialize();
    final db = await AppDatabase.instance.database;
    final openTrades = await db.query(
      'trades',
      columns: const ['trade_id'],
      where: 'trade_status = ?',
      whereArgs: const ['open'],
      limit: 1,
    );
    if (openTrades.isEmpty) {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
      return;
    }
    if (await FlutterForegroundTask.isRunningService) return;

    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    final preferences = await SharedPreferences.getInstance();
    final batteryPromptShown =
        preferences.getBool('trade_pnl_battery_exemption_prompted') ?? false;
    if (!batteryPromptShown &&
        !await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await preferences.setBool('trade_pnl_battery_exemption_prompted', true);
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    await FlutterForegroundTask.startService(
      serviceId: 721,
      serviceTypes: const [ForegroundServiceTypes.specialUse],
      notificationTitle: 'پایش معاملات فعال است',
      notificationText: 'ثبت قیمت و سود و زیان هر یک دقیقه',
      notificationInitialRoute: '/',
      callback: tradePnlTrackingStartCallback,
    );
  }
}

@pragma('vm:entry-point')
void tradePnlTrackingStartCallback() {
  FlutterForegroundTask.setTaskHandler(TradePnlTaskHandler());
}

class TradePnlTaskHandler extends TaskHandler {
  bool _isRecording = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    await _recordOpenTrades();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    unawaited(_recordOpenTrades());
  }

  Future<void> _recordOpenTrades() async {
    if (_isRecording) return;
    _isRecording = true;
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        'trades',
        where: 'trade_status = ?',
        whereArgs: const ['open'],
        orderBy: 'entry_time ASC',
      );
      if (rows.isEmpty) {
        await FlutterForegroundTask.stopService();
        return;
      }

      final trades = rows.map((row) => Trade.fromMap(row)).toList();
      final symbols = trades
          .map((trade) => trade.assetSymbol.trim().toUpperCase())
          .where((symbol) => symbol.isNotEmpty)
          .toSet();
      final prices = await LBankService.fetchPricesForSymbols(symbols);
      final recordedAt = DateTime.now().toUtc().toIso8601String();
      var savedCount = 0;

      for (final trade in trades) {
        final price = prices[trade.assetSymbol.trim().toUpperCase()];
        if (price == null || price <= 0) continue;
        await db.insert('trade_pnl_history', {
          'trade_id': trade.tradeId,
          'recorded_at': recordedAt,
          'market_price': price,
          'pnl_usdt': PnlCalculator.netPnl(trade, price),
          'roi_percent': PnlCalculator.pnlPercentOfMargin(trade, price),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        savedCount++;
      }

      await FlutterForegroundTask.updateService(
        notificationTitle: 'پایش معاملات فعال است',
        notificationText:
            'ثبت یک‌دقیقه‌ای فعال • ${trades.length} معامله • ${savedCount} نمونه اخیر',
      );
    } catch (error, stackTrace) {
      debugPrint('Trade PnL background tracking failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isRecording = false;
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onReceiveData(Object data) {}
}
