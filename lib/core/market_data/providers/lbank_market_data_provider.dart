import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../services/lbank_kline_service.dart';
import '../../../services/lbank_service.dart';
import '../market_data_models.dart';
import '../market_data_provider.dart';

/// Adapts the existing LBank Futures services to the shared market-data model.
/// The legacy trading price service remains untouched.
class LBankPriceProvider implements MarketPriceProvider {
  static const String _apiHost = 'openapi.lbank.com';

  Future<Map<String, double?>> _fetchUsdtTurnover(String symbol) async {
    final result = <String, double?>{
      '1h': null, '4h': null, '24h': null,
    };
    Future<dynamic> post(String path, Map<String, dynamic> body) async {
      final timestampNs =
          (DateTime.now().microsecondsSinceEpoch * 1000).toString();
      final response = await http.post(
        Uri.https(_apiHost, path),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'ex-timestamp': timestampNs,
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('LBank turnover HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['code']?.toString() != '200') {
        throw FormatException('LBank turnover response is invalid');
      }
      return decoded['data'];
    }

    Future<double?> fetchKlineTurnover(String interval) async {
      try {
        final data = await post('/api/v3/market/kline', {
          'category': 'linear',
          'symbol': symbol,
          'interval': interval,
          'limit': 1,
        });
        final rows = data is Map ? data['list'] : data;
        if (rows is List && rows.isNotEmpty && rows.first is Map) {
          final raw = rows.first['amount'];
          final value = double.tryParse(raw?.toString() ?? '');
          if (value != null && value.isFinite && value >= 0) return value;
        }
      } catch (_) {
        // Missing turnover remains null; never substitute base-asset qty.
      }
      return null;
    }

    Future<double?> fetch24hTurnover() async {
      try {
        final data = await post('/api/v3/market/tickers', {
          'category': 'linear',
          'symbols': [symbol],
        });
        final rows = data is Map ? data['list'] : data;
        if (rows is List && rows.isNotEmpty && rows.first is Map) {
          final raw = rows.first['turnover24'];
          final value = double.tryParse(raw?.toString() ?? '');
          if (value != null && value.isFinite && value >= 0) return value;
        }
      } catch (_) {
        // 24h turnover is optional when the ticker endpoint is unavailable.
      }
      return null;
    }

    final values = await Future.wait<double?>([
      fetchKlineTurnover('1h'),
      fetchKlineTurnover('4h'),
      fetch24hTurnover(),
    ]);
    result['1h'] = values[0];
    result['4h'] = values[1];
    result['24h'] = values[2];
    return result;
  }

  @override
  String get id => 'lbank_futures';

  @override
  String get displayName => 'LBank Futures';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final normalized = symbol.trim().toUpperCase();
    final prices = await LBankService.fetchPricesForSymbols({normalized});
    final value = prices[normalized];
    if (value == null || value <= 0) {
      throw StateError('قیمت $normalized از LBank دریافت نشد.');
    }
    final turnover = await _fetchUsdtTurnover(normalized);
    return MarketPrice(
      symbol: normalized,
      price: value,
      source: id,
      marketType: 'linear_futures',
      timestamp: DateTime.now().toUtc(),
      quoteVolume1hUsdt: turnover['1h'],
      quoteVolume4hUsdt: turnover['4h'],
      quoteVolume24hUsdt: turnover['24h'],
    );
  }
}

/// One-shot historical candle adapter. It reuses the established LBank
/// Futures REST/WebSocket service rather than introducing a second endpoint.
class LBankCandleProvider implements MarketCandleProvider {
  @override
  String get id => 'lbank_futures';

  @override
  String get displayName => 'LBank Futures';

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol,
    required String interval,
    int limit = 300,
  }) async {
    final service = LBankKlineService();
    final completer = Completer<List<MarketCandle>>();
    late final StreamSubscription<List<LBankKline>> subscription;

    subscription = service.candlesStream.listen((items) {
      if (items.isEmpty || completer.isCompleted) return;
      completer.complete(items.take(limit).map((candle) => MarketCandle(
        time: candle.time,
        open: candle.open,
        high: candle.high,
        low: candle.low,
        close: candle.close,
        volume: candle.volume,
        source: id,
      )).toList(growable: false));
    }, onError: (Object error, StackTrace stack) {
      if (!completer.isCompleted) completer.completeError(error, stack);
    });

    try {
      await service.connect(symbol: symbol, interval: interval);
      return await completer.future.timeout(const Duration(seconds: 25));
    } finally {
      await subscription.cancel();
      await service.dispose();
    }
  }
}
