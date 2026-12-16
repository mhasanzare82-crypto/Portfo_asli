import 'dart:io';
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

/// Deriv's unauthenticated market-data WebSocket. Symbols must be native
/// Deriv underlying codes (for example R_100); generic exchange tickers are
/// not silently translated into unrelated instruments.
class _DerivPublicAdapter {
  static const _endpoint = 'wss://api.derivws.com/trading/v1/options/ws/public';

  Future<Map<String, dynamic>> request(Map<String, dynamic> payload) async {
    final socket = await WebSocket.connect(_endpoint)
        .timeout(const Duration(seconds: 12));
    try {
      socket.add(jsonEncode(payload));
      final raw = await socket.first.timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(raw.toString());
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Deriv response is not a JSON object');
      }
      if (decoded['error'] != null) {
        final error = decoded['error'];
        throw StateError('Deriv: ${error is Map ? error['message'] : error}');
      }
      return decoded;
    } finally {
      await socket.close();
    }
  }

  String normalize(String symbol) => symbol.trim();

  double number(dynamic value, String field) {
    final parsed = double.tryParse(value?.toString() ?? '');
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      throw FormatException('Invalid Deriv $field');
    }
    return parsed;
  }
}

class DerivPriceProvider extends _DerivPublicAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'deriv_public';
  @override
  String get displayName => 'Deriv Public (native symbols)';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    if (s.isEmpty) throw ArgumentError('Deriv native symbol is required');
    final data = await request({
      'ticks_history':s, 'end':'latest', 'count':1, 'style':'ticks',
    });
    final history = data['history'];
    if (history is! Map || history['prices'] is! List ||
        (history['prices'] as List).isEmpty) {
      throw const FormatException('Deriv tick data is unavailable');
    }
    final prices = history['prices'] as List;
    final times = history['times'] as List?;
    final timestamp = times != null && times.isNotEmpty
        ? DateTime.fromMillisecondsSinceEpoch(
            int.parse(times.last.toString()) * 1000, isUtc:true)
        : DateTime.now().toUtc();
    return MarketPrice(symbol:s, price:number(prices.last,'price'),
      source:id, marketType:'deriv_market', timestamp:timestamp);
  }
}

class DerivCandleProvider extends _DerivPublicAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'deriv_public';
  @override
  String get displayName => 'Deriv Public (native symbols)';

  static const _granularities = {
    '1m':60, '5m':300, '15m':900, '30m':1800,
    '1h':3600, '4h':14400, '1d':86400,
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final granularity = _granularities[interval];
    if (granularity == null) throw ArgumentError('Unsupported Deriv interval: $interval');
    final s = normalize(symbol);
    final data = await request({
      'ticks_history':s, 'end':'latest',
      'count':limit.clamp(1,1000), 'style':'candles',
      'granularity':granularity,
    });
    final rows = data['candles'];
    if (rows is! List) throw const FormatException('Deriv OHLC data is unavailable');
    return rows.whereType<Map>().map((row) {
      final epoch = int.tryParse(row['epoch']?.toString() ?? '');
      if (epoch == null || epoch <= 0) {
        throw const FormatException('Deriv candle timestamp is invalid');
      }
      return MarketCandle(
        time:DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc:true),
        open:number(row['open'],'open'),
        high:number(row['high'],'high'),
        low:number(row['low'],'low'),
        close:number(row['close'],'close'),
        volume:0,
        source:id,
      );
    }).toList(growable:false);
  }
}


/// KuCoin classic USDT-margined perpetual contracts. Generic BTCUSDT is
/// mapped to KuCoin's XBTUSDTM contract identifier.
class KucoinFuturesAdapter extends _HttpMarketAdapter {
  String contractSymbol(String symbol) {
    final s = normalize(symbol);
    if (!s.endsWith('USDT') || s.length <= 4) {
      throw ArgumentError('KuCoin Futures expects a USDT pair such as BTCUSDT');
    }
    var base = s.substring(0, s.length - 4);
    if (base == 'BTC') base = 'XBT';
    return '${base}USDTM';
  }
}

class KucoinFuturesPriceProvider extends KucoinFuturesAdapter
    implements MarketPriceProvider {
  @override
  String get id => 'kucoin_usdt_futures';
  @override
  String get displayName => 'KuCoin USDT Futures';

  @override
  Future<MarketPrice> fetchPrice(String symbol) async {
    final s = normalize(symbol);
    final contract = contractSymbol(s);
    final data = await getJson(Uri.https('api-futures.kucoin.com',
        '/api/v1/ticker', {'symbol':contract}));
    final item = data is Map ? data['data'] : null;
    if (data is! Map || data['code']?.toString() != '200000' ||
        item is! Map || item['price'] == null) {
      throw const FormatException('KuCoin Futures ticker unavailable');
    }
    // Contract metadata exposes priceChgPct as a decimal ratio for 24h.
    final contractData = await getJson(Uri.https(
        'api-futures.kucoin.com', '/api/v1/contracts/$contract'));
    final contractInfo = contractData is Map ? contractData['data'] : null;
    final rawChange = contractInfo is Map
        ? double.tryParse(contractInfo['priceChgPct']?.toString() ?? '')
        : null;
    final change24h = rawChange == null ? null : rawChange * 100;
    return MarketPrice(symbol:s, price:number(item['price'],'price'),
      source:id, marketType:'usdt_perpetual', timestamp:DateTime.now().toUtc(),
      changePercent:change24h, changePercent24h:change24h);
  }
}

class KucoinFuturesCandleProvider extends KucoinFuturesAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'kucoin_usdt_futures';
  @override
  String get displayName => 'KuCoin USDT Futures';

  static const _granularity = {
    '1m':1, '5m':5, '15m':15, '30m':30,
    '1h':60, '4h':240, '1d':1440,
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final minutes = _granularity[interval];
    if (minutes == null) throw ArgumentError('Unsupported KuCoin interval: $interval');
    final now = DateTime.now().toUtc();
    final end = now.millisecondsSinceEpoch;
    final start = now.subtract(Duration(minutes:minutes * limit.clamp(1,500).toInt()))
        .millisecondsSinceEpoch;
    final data = await getJson(Uri.https('api-futures.kucoin.com',
        '/api/v1/kline/query', {
          'symbol':contractSymbol(symbol),
          'granularity':minutes.toString(),
          'from':start.toString(),
          'to':end.toString(),
        }));
    final rows = data is Map ? data['data'] : null;
    if (data is! Map || data['code']?.toString() != '200000' || rows is! List) {
      throw const FormatException('KuCoin Futures kline unavailable');
    }
    return rows.whereType<List>().where((row)=>row.length>=6).map((row)=>
      candle(row,timeIndex:0,openIndex:1,highIndex:2,lowIndex:3,
        closeIndex:4,volumeIndex:5,source:id)).toList(growable:false);
  }
}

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
    final dayChange = double.tryParse(data['dayDiffPercent']?.toString() ?? '');
    return MarketPrice(symbol:s, price:number(data['mid'],'price'),
      source:id, marketType:'provider_feed', timestamp:time.toUtc(),
      changePercent: dayChange, changePercent24h: dayChange);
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
    // Bybit publishes a 24h percentage. prevPrice1h is a reference price,
    // not a percentage, so it is intentionally not displayed as 1h change.
    final change24h = double.tryParse(item['price24hPcnt']?.toString() ?? '');
    return MarketPrice(symbol: s, price: number(item['lastPrice'], 'price'),
      source: id, marketType: 'usdt_perpetual', timestamp: DateTime.now().toUtc(),
      changePercent: change24h == null ? null : change24h * 100,
      changePercent24h: change24h == null ? null : change24h * 100);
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


/// Coinbase Exchange public spot candles. The endpoint returns [time, low,
/// high, open, close, volume], which is normalized to the shared OHLC model.
class CoinbaseSpotCandleProvider extends _HttpMarketAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'coinbase_spot';
  @override
  String get displayName => 'Coinbase Spot';

  String _product(String symbol) {
    final s = normalize(symbol);
    final quote = s.endsWith('USDT') ? 'USDT' : (s.endsWith('USD') ? 'USD' : '');
    if (quote.isEmpty || s.length <= quote.length) {
      throw ArgumentError('Coinbase expects a USD/USDT pair such as BTCUSD');
    }
    return '${s.substring(0,s.length-quote.length)}-$quote';
  }

  static const _granularities = {
    '1m':60, '5m':300, '15m':900, '1h':3600, '1d':86400,
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final granularity = _granularities[interval];
    if (granularity == null) {
      throw ArgumentError('Coinbase does not provide $interval directly');
    }
    final end = DateTime.now().toUtc();
    final start = end.subtract(Duration(seconds:granularity * limit.clamp(1,300)));
    final data = await getJson(Uri.https('api.exchange.coinbase.com',
        '/products/${_product(symbol)}/candles', {
          'granularity':granularity.toString(),
          'start':start.toIso8601String(),
          'end':end.toIso8601String(),
        }));
    if (data is! List) throw const FormatException('Coinbase candle payload is invalid');
    return data.whereType<List>().where((row)=>row.length>=6).map((row)=>
      MarketCandle(
        time:DateTime.fromMillisecondsSinceEpoch(
          int.parse(row[0].toString()) * 1000, isUtc:true),
        open:number(row[3],'open'),
        high:number(row[2],'high'),
        low:number(row[1],'low'),
        close:number(row[4],'close'),
        volume:number(row[5],'volume'),
        source:id,
      )).toList(growable:false).reversed.toList(growable:false);
  }
}

/// Kraken public spot OHLC endpoint. Kraken timestamps are Unix seconds and
/// rows contain [time, open, high, low, close, vwap, volume, count].
class KrakenSpotCandleProvider extends _HttpMarketAdapter
    implements MarketCandleProvider {
  @override
  String get id => 'kraken_spot';
  @override
  String get displayName => 'Kraken Spot';

  String _pair(String symbol) {
    final s = normalize(symbol);
    if (!s.endsWith('USD') && !s.endsWith('USDT')) {
      throw ArgumentError('Kraken expects a USD/USDT pair such as BTCUSD');
    }
    final quote = s.endsWith('USDT') ? 'USDT' : 'USD';
    var base = s.substring(0,s.length-quote.length);
    if (base == 'BTC') base = 'XBT';
    if (base == 'DOGE') base = 'XDG';
    return '$base$quote';
  }

  static const _intervals = {
    '1m':1, '5m':5, '15m':15, '30m':30,
    '1h':60, '4h':240, '1d':1440,
  };

  @override
  Future<List<MarketCandle>> fetchCandles({
    required String symbol, required String interval, int limit = 300,
  }) async {
    final minutes = _intervals[interval];
    if (minutes == null) throw ArgumentError('Unsupported Kraken interval: $interval');
    final data = await getJson(Uri.https('api.kraken.com','/0/public/OHLC',{
      'pair':_pair(symbol), 'interval':minutes.toString(),
    }));
    if (data is! Map || data['error'] is! List ||
        (data['error'] as List).isNotEmpty || data['result'] is! Map) {
      throw const FormatException('Kraken OHLC request failed');
    }
    final result = data['result'] as Map;
    dynamic rows;
    for (final entry in result.entries) {
      if (entry.key.toString() != 'last') {
        rows = entry.value;
        break;
      }
    }
    if (rows is! List) throw const FormatException('Kraken OHLC data unavailable');
    final candles = rows.whereType<List>().where((row)=>row.length>=7).map((row)=>
      candle(row,timeIndex:0,openIndex:1,highIndex:2,lowIndex:3,
        closeIndex:4,volumeIndex:6,source:id,seconds:true))
      .toList(growable:false);
    final count = limit.clamp(1,720).toInt();
    return candles.length > count
        ? candles.sublist(candles.length - count)
        : candles;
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
    // Bitget's change24h is returned as a ratio (e.g. 0.01 = 1%).
    final rawChange = double.tryParse(item['change24h']?.toString() ?? '');
    final change24h = rawChange == null ? null : rawChange * 100;
    return MarketPrice(symbol:s,price:number(item['lastPr'],'price'),
      source:id,marketType:'usdt_perpetual',timestamp:DateTime.now().toUtc(),
      changePercent:change24h, changePercent24h:change24h);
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
