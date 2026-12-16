import 'dart:convert';

import 'package:http/http.dart' as http;

import '../market_data_models.dart';
import '../market_data_provider.dart';

class BinanceFuturesPriceProvider implements MarketPriceProvider {
  @override
  String get id => 'binance_usdt_futures';

  @override
  String get displayName => 'Binance USDⓈ-M Futures';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final normalized = symbol.trim().toUpperCase();
    final uri = Uri.https('fapi.binance.com', '/fapi/v1/ticker/24hr', {
      'symbol': normalized,
    });
    final response = await http.get(uri, headers: {
      'Accept': 'application/json',
    }).timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      throw Exception('Binance Futures HTTP ' + response.statusCode.toString());
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['symbol']?.toString() != normalized) {
      throw const FormatException('پاسخ قیمت Binance معتبر نیست.');
    }
    final price = double.tryParse(decoded['lastPrice']?.toString() ?? '');
    if (price == null || price <= 0) {
      throw const FormatException('قیمت معتبر از Binance دریافت نشد.');
    }
    return MarketPrice(
      symbol: normalized,
      price: price,
      source: id,
      marketType: 'usdt_perpetual',
      timestamp: DateTime.now().toUtc(),
      changePercent: double.tryParse(decoded['priceChangePercent']?.toString() ?? ''),
      changePercent24h: double.tryParse(decoded['priceChangePercent']?.toString() ?? ''),
    );
  }
}

class BinanceFuturesCandleProvider implements MarketCandleProvider {
  @override
  String get id => 'binance_usdt_futures';

  @override
  String get displayName => 'Binance USDⓈ-M Futures';

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol,
    required String interval,
    int limit = 300,
  }) async {
    final normalized = symbol.trim().toUpperCase();
    final uri = Uri.https('fapi.binance.com', '/fapi/v1/klines', {
      'symbol': normalized,
      'interval': interval,
      'limit': limit.clamp(1, 1500).toString(),
    });
    final response = await http.get(uri, headers: {
      'Accept': 'application/json',
    }).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Binance K-Line HTTP ' + response.statusCode.toString());
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('ساختار پاسخ کندل Binance نامعتبر است.');
    }

    return decoded.whereType<List>().where((row) => row.length >= 6).map((row) {
      final timestamp = int.parse(row[0].toString());
      return MarketCandle(
        time: DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true),
        open: double.parse(row[1].toString()),
        high: double.parse(row[2].toString()),
        low: double.parse(row[3].toString()),
        close: double.parse(row[4].toString()),
        volume: double.parse(row[5].toString()),
        source: id,
      );
    }).toList(growable: false);
  }
}
