import '../trades/trade_records.dart';

/// Coordinates app-wide background work owned by feature libraries.
///
/// Keeps application entry points and screens independent from the concrete
/// foreground-task implementation.
class BackgroundServices {
  const BackgroundServices._();

  static Future<void> synchronize() async {
    await TradePnlTrackingService.syncService();
  }
}
