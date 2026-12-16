enum MarketDataKind { price, candle }

enum MarketConnectionState { idle, connecting, connected, degraded, disconnected, error }

class MarketPrice {
  const MarketPrice({
    required this.symbol,
    required this.price,
    required this.source,
    required this.marketType,
    required this.timestamp,
    this.changePercent,
    this.changePercent1h,
    this.changePercent4h,
    this.changePercent12h,
    this.changePercent24h,
    this.quoteVolume1hUsdt,
    this.quoteVolume4hUsdt,
    this.quoteVolume24hUsdt,
  });

  final String symbol;
  final double price;
  final String source;
  final String marketType;
  final DateTime timestamp;
  /// Exchange-reported percentage changes. Null means the source does not
  /// publish this exact interval; the UI must render an em dash.
  final double? changePercent;
  final double? changePercent1h;
  final double? changePercent4h;
  final double? changePercent12h;
  final double? changePercent24h;
  /// Quote-currency turnover, populated only when the source reports USDT.
  final double? quoteVolume1hUsdt;
  final double? quoteVolume4hUsdt;
  final double? quoteVolume24hUsdt;
}

class MarketCandle {
  const MarketCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
    required this.source,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;
  final String source;
}

class MarketSourceStatus {
  const MarketSourceStatus({
    required this.id,
    required this.name,
    required this.supportsPrice,
    required this.supportsCandles,
    required this.priceState,
    required this.candleState,
    this.lastPriceUpdate,
    this.lastCandleUpdate,
    this.lastError,
  });

  final String id;
  final String name;
  final bool supportsPrice;
  final bool supportsCandles;
  final MarketConnectionState priceState;
  final MarketConnectionState candleState;
  final DateTime? lastPriceUpdate;
  final DateTime? lastCandleUpdate;
  final String? lastError;
}
