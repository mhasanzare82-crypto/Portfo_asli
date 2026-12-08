/// Public API for trade records and their persistence.
///
/// Compatibility exports: implementations remain in their current locations
/// until the trade-domain extraction phase migrates callers and tests.
export '../../models/trade.dart';
export '../../repositories/trade_repository.dart';
export '../../repositories/trade_pnl_history_repository.dart';
export '../../services/trade_pnl_tracking_service.dart';
