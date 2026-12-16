import 'market_data_models.dart';

abstract interface class MarketPriceProvider {
  String get id;
  String get displayName;
  Future<MarketPrice> fetchPrice(String symbol);
}

abstract interface class MarketCandleProvider {
  String get id;
  String get displayName;
  Future<List<MarketCandle>> fetchCandles({
    required String symbol,
    required String interval,
    int limit = 300,
  });
}
