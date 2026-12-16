import 'market_data_provider.dart';
import 'providers/additional_market_data_providers.dart';
import 'providers/binance_futures_market_data_provider.dart';
import 'providers/lbank_market_data_provider.dart';

/// Central capability registry. Price and candle providers are registered
/// independently; adding a price-only source does not make it a candle source.
class MarketDataRegistry {
  MarketDataRegistry._();

  static final List<MarketPriceProvider> priceProviders = [
    LBankPriceProvider(),
    BinanceFuturesPriceProvider(),
    BybitLinearPriceProvider(),
    OkxSwapPriceProvider(),
    BitgetUsdtPriceProvider(),
    CoinbaseSpotPriceProvider(),
    KrakenSpotPriceProvider(),
    BiQuotePriceProvider(),
    DerivPriceProvider(),
    KucoinFuturesPriceProvider(),
  ];

  static final List<MarketCandleProvider> candleProviders = [
    LBankCandleProvider(),
    BinanceFuturesCandleProvider(),
    BybitLinearCandleProvider(),
    OkxSwapCandleProvider(),
    BitgetUsdtCandleProvider(),
    CoinbaseSpotCandleProvider(),
    KrakenSpotCandleProvider(),
    BiQuoteCandleProvider(),
    DerivCandleProvider(),
    KucoinFuturesCandleProvider(),
  ];

  static MarketPriceProvider? priceById(String id) {
    for (final provider in priceProviders) {
      if (provider.id == id) return provider;
    }
    return null;
  }

  static MarketCandleProvider? candleById(String id) {
    for (final provider in candleProviders) {
      if (provider.id == id) return provider;
    }
    return null;
  }
}
