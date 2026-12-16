import 'dart:convert';

import 'package:http/http.dart' as http;

import '../market_data_models.dart';
import '../market_data_provider.dart';

/// Public, unauthenticated adapters. Price and candle capabilities are
/// intentionally separate so a price-only source can never fabricate OHLC.
abstract class _HttpMarketAdapter {
  Future<dynamic> getJson(Uri uri) async {
    final response = await http.get(uri, headers: const {
      'Accept': 'application/json',
      'User-Agent': 'PortfoAsli-Terminal/1.0',
    }).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode} from ${uri.host}');
    }
    return jsonDecode(response.body);
  }

  double number(dynamic value, String field) {
    final parsed = double.tryParse(value?.toString() ?? '');
    if (parsed == null || !parsed.isFinite || parsed <= 0 && field != 'volume') {
      throw FormatException('Invalid market field: $field');
    }
    if (parsed < 0) throw FormatException('Negative market field: $field');
    return parsed;
  }

  DateTime timestamp(dynamic value) {
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed == null || parsed <= 0) {
      throw const FormatException('Invalid candle timestamp');
    }
    return DateTime.fromMillisecondsSinceEpoch(parsed, isUtc: true);
  }

  String normalize(String symbol) => symbol.trim().toUpperCase();

  MarketCandle candle(List<dynamic> row, {
    required int timeIndex,
    required int openIndex,
    required int highIndex,
    required int lowIndex,
    required int closeIndex,
    required int volumeIndex,
    required String source,
    bool seconds = false,
  }) {
    final rawTime = int.tryParse(row[timeIndex].toString());
    if (rawTime == null || rawTime <= 0) {
      throw const FormatException('Invalid candle timestamp');
    }
    return MarketCandle(
      time: DateTime.fromMillisecondsSinceEpoch(
        seconds ? rawTime * 1000 : rawTime, isUtc: true,
      ),
      open: number(row[openIndex], 'open'),
      high: number(row[highIndex], 'high'),
      low: number(row[lowIndex], 'low'),
      close: number(row[closeIndex], 'close'),
      volume: number(row[volumeIndex], 'volume'),
      source: source,
    );
  }
}


/// BiQuote public market feed. Its documented REST endpoints provide both
/// latest midpoint quotes and tick-derived OHLC bars without credentials.
class BiQuotePriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'biquote';
  @override
  String get displayName => 'BiQuote';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    final data = await getJson(Uri.https('biquote.io', '/api/$s'));
    if (data is! Map || data['mid'] == null || data['timestamp'] == null) {
      throw const FormatException('BiQuote quote payload is invalid');
    }
    final time = DateTime.tryParse(data['timestamp'].toString());
    if (time == null) throw const FormatException('BiQuote timestamp is invalid');
    return MarketPrice(symbol:s, price:number(data['mid'],'price'),
      source:id, marketType:'provider_feed', timestamp:time.toUtc(),
      changePercent: double.tryParse(data['dayDiffPercent']?.toString() ?? ''));
  }
}

class BiQuoteCandleProvider extends _HttpMarketAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'biquote';
  @override
  String get displayName => 'BiQuote';

  static const _intervals = {'1m','5m','15m','30m','1h','4h','1d'};

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    if (!_intervals.contains(interval)) {
      throw ArgumentError('Unsupported BiQuote interval: $interval');
    }
    final s = normalize(symbol);
    final data = await getJson(Uri.https('biquote.io', '/api/$s/ohlc', {
      'interval':interval, 'limit':limit.clamp(1,1000).toString(),
    }));
    final bars = data is Map ? data['bars'] : null;
    if (data is! Map || bars is! List) {
      throw const FormatException('BiQuote OHLC payload is invalid');
    }
    return bars.whereType<Map>().map((bar) {
      final time = DateTime.tryParse(bar['openTime']?.toString() ?? '');
      if (time == null) throw const FormatException('BiQuote candle time is invalid');
      return MarketCandle(
        time:time.toUtc(),
        open:number(bar['open'],'open'),
        high:number(bar['high'],'high'),
        low:number(bar['low'],'low'),
        close:number(bar['close'],'close'),
        volume:number(bar['volume'] ?? 0,'volume'),
        source:id,
      );
    }).toList(growable:false);
  }
}

class BybitLinearPriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'bybit_linear';
  @override
  String get displayName => 'Bybit USDT Perpetual';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    final data = await getJson(Uri.https('api.bybit.com', '/v5/market/tickers',
        {'category': 'linear', 'symbol': s}));
    if (data is! Map || data['retCode']?.toString() != '0') {
      throw FormatException('Bybit ticker error: ${data is Map ? data['retMsg'] : 'invalid response'}');
    }
    final list = data['result']?['list'];
    if (list is! List || list.isEmpty || list.first is! Map) {
      throw const FormatException('Bybit ticker is unavailable for this symbol');
    }
    final item = list.first as Map;
    return MarketPrice(symbol: s, price: number(item['lastPrice'], 'price'),
      source: id, marketType: 'usdt_perpetual', timestamp: DateTime.now().toUtc());
  }
}

class BybitLinearCandleProvider extends _HttpMarketAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'bybit_linear';
  @override
  String get displayName => 'Bybit USDT Perpetual';

  static const _intervals = {
    '1m':'1', '3m':'3', '5m':'5', '15m':'15', '30m':'30',
    '1h':'60', '2h':'120', '4h':'240', '6h':'360', '12h':'720',
    '1d':'D', '1w':'W', '1M':'M',
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final mapped = _intervals[interval];
    if (mapped == null) throw ArgumentError('Unsupported Bybit interval: $interval');
    final s = normalize(symbol);
    final data = await getJson(Uri.https('api.bybit.com', '/v5/market/kline', {
      'category':'linear', 'symbol':s, 'interval':mapped,
      'limit':limit.clamp(1, 1000).toString(),
    }));
    if (data is! Map || data['retCode']?.toString() != '0') {
      throw FormatException('Bybit kline error: ${data is Map ? data['retMsg'] : 'invalid response'}');
    }
    final rows = data['result']?['list'];
    if (rows is! List) throw const FormatException('Bybit kline list is invalid');
    return rows.whereType<List>().where((r) => r.length >= 6).map((r) =>
      candle(r, timeIndex:0, openIndex:1, highIndex:2, lowIndex:3,
        closeIndex:4, volumeIndex:5, source:id)).toList().reversed.toList();
  }
}

class OkxSwapPriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'okx_swap';
  @override
  String get displayName => 'OKX USDT Swap';

  String instrument(String symbol) {
    final s = normalize(symbol);
    if (!s.endsWith('USDT') || s.length <= 4) {
      throw ArgumentError('OKX Swap expects a USDT symbol such as BTCUSDT');
    }
    return '${s.substring(0, s.length - 4)}-USDT-SWAP';
  }

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    final inst = instrument(s);
    final data = await getJson(Uri.https('www.okx.com', '/api/v5/market/ticker', {'instId':inst}));
    final rows = data is Map ? data['data'] : null;
    if (data is! Map || data['code']?.toString() != '0' || rows is! List || rows.isEmpty) {
      throw const FormatException('OKX ticker unavailable');
    }
    return MarketPrice(symbol:s, price:number(rows.first['last'],'price'),
      source:id, marketType:'usdt_swap', timestamp:DateTime.now().toUtc());
  }
}

class OkxSwapCandleProvider extends OkxSwapPriceProvider
    implements MarketCandleProvider {
  @override
  String get id => 'okx_swap';
  @override
  String get displayName => 'OKX USDT Swap';

  static const _intervals = {
    '1m':'1m','5m':'5m','15m':'15m','30m':'30m',
    '1h':'1H','2h':'2H','4h':'4H','1d':'1D',
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final bar = _intervals[interval];
    if (bar == null) throw ArgumentError('Unsupported OKX interval: $interval');
    final data = await getJson(Uri.https('www.okx.com', '/api/v5/market/candles', {
      'instId':instrument(symbol), 'bar':bar, 'limit':limit.clamp(1,300).toString(),
    }));
    final rows = data is Map ? data['data'] : null;
    if (data is! Map || data['code']?.toString() != '0' || rows is! List) {
      throw const FormatException('OKX candles unavailable');
    }
    return rows.whereType<List>().where((r)=>r.length>=6).map((r)=>
      candle(r,timeIndex:0,openIndex:1,highIndex:2,lowIndex:3,
        closeIndex:4,volumeIndex:5,source:id)).toList().reversed.toList();
  }
}


/// Coinbase Exchange exposes a public spot ticker. This adapter intentionally
/// advertises price only; it is not registered as an OHLC provider.
class CoinbaseSpotPriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'coinbase_spot';
  @override
  String get displayName => 'Coinbase Spot';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    final quote = s.endsWith('USDT') ? 'USDT' : (s.endsWith('USD') ? 'USD' : '');
    if (quote.isEmpty || s.length <= quote.length) {
      throw ArgumentError('Coinbase expects a USD or USDT pair, e.g. BTC-USD');
    }
    final base = s.substring(0, s.length - quote.length);
    final product = '$base-$quote';
    final data = await getJson(Uri.https('api.exchange.coinbase.com',
        '/products/$product/ticker'));
    if (data is! Map || data['price'] == null) {
      throw const FormatException('Coinbase ticker unavailable for this product');
    }
    return MarketPrice(symbol:s, price:number(data['price'],'price'),
      source:id, marketType:'spot', timestamp:DateTime.now().toUtc());
  }
}

/// Kraken public spot ticker adapter. It has no candle capability registered
/// here, so selecting it never causes synthetic candles to be generated.
class KrakenSpotPriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'kraken_spot';
  @override
  String get displayName => 'Kraken Spot';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    if (!s.endsWith('USD') && !s.endsWith('USDT')) {
      throw ArgumentError('Kraken expects a USD/USDT pair such as BTCUSD');
    }
    final quote = s.endsWith('USDT') ? 'USDT' : 'USD';
    var base = s.substring(0, s.length - quote.length);
    if (base == 'BTC') base = 'XBT';
    if (base == 'DOGE') base = 'XDG';
    final pair = '$base$quote';
    final data = await getJson(Uri.https('api.kraken.com', '/0/public/Ticker', {'pair':pair}));
    if (data is! Map || (data['error'] is List && (data['error'] as List).isNotEmpty)) {
      throw const FormatException('Kraken ticker request failed');
    }
    final result = data['result'];
    if (result is! Map || result.isEmpty) {
      throw const FormatException('Kraken ticker unavailable for this pair');
    }
    final ticker = result.values.first;
    if (ticker is! Map || ticker['c'] is! List || (ticker['c'] as List).isEmpty) {
      throw const FormatException('Kraken ticker payload is invalid');
    }
    return MarketPrice(symbol:s, price:number(ticker['c'][0],'price'),
      source:id, marketType:'spot', timestamp:DateTime.now().toUtc());
  }
}

class BitgetUsdtPriceProvider extends _HttpMarketAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'bitget_usdt_futures';
  @override
  String get displayName => 'Bitget USDT Futures';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s=normalize(symbol);
    final data=await getJson(Uri.https('api.bitget.com','/api/v2/mix/market/ticker',
      {'productType':'USDT-FUTURES','symbol':s}));
    final rows=data is Map ? data['data'] : null;
    if(data is! Map || data['code']?.toString()!='00000' || rows is! List || rows.isEmpty) {
      throw const FormatException('Bitget ticker unavailable');
    }
    final item=rows.first;
    return MarketPrice(symbol:s,price:number(item['lastPr'],'price'),
      source:id,marketType:'usdt_perpetual',timestamp:DateTime.now().toUtc());
  }
}

class BitgetUsdtCandleProvider extends _HttpMarketAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'bitget_usdt_futures';
  @override
  String get displayName => 'Bitget USDT Futures';

  static const _intervals = {
    '1m':'1m','5m':'5m','15m':'15m','30m':'30m',
    '1h':'1H','4h':'4H','1d':'1D',
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol,required String interval,int limit=300,
  }) async {
    final granularity=_intervals[interval];
    if(granularity==null) throw ArgumentError('Unsupported Bitget interval: $interval');
    final s=normalize(symbol);
    final data=await getJson(Uri.https('api.bitget.com','/api/v2/mix/market/candles',{
      'productType':'USDT-FUTURES','symbol':s,'granularity':granularity,
      'limit':limit.clamp(1,1000).toString(),
    }));
    final rows=data is Map ? data['data'] : null;
    if(data is! Map || data['code']?.toString()!='00000' || rows is! List) {
      throw const FormatException('Bitget candles unavailable');
    }
    return rows.whereType<List>().where((r)=>r.length>=6).map((r)=>
      candle(r,timeIndex:0,openIndex:1,highIndex:2,lowIndex:3,
        closeIndex:4,volumeIndex:5,source:id)).toList();
  }
}
