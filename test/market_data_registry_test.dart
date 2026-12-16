import 'package:flutter_test/flutter_test.dart';
import 'package:lbank_gold/core/market_data/market_data_registry.dart';

void main() {
  group('MarketDataRegistry capabilities', () {
    test('BiQuote exposes real price and OHLC capabilities', () {
      expect(MarketDataRegistry.priceById('biquote'), isNotNull);
      expect(MarketDataRegistry.candleById('biquote'), isNotNull);
    });

    test('KuCoin Futures exposes independent price and OHLC capabilities', () {
      expect(MarketDataRegistry.priceById('kucoin_usdt_futures'), isNotNull);
      expect(MarketDataRegistry.candleById('kucoin_usdt_futures'), isNotNull);
    });

    test('Deriv exposes independent price and OHLC capabilities', () {
      expect(MarketDataRegistry.priceById('deriv_public'), isNotNull);
      expect(MarketDataRegistry.candleById('deriv_public'), isNotNull);
    });

    test('Coinbase and Kraken remain price-only', () {
      expect(MarketDataRegistry.priceById('coinbase_spot'), isNotNull);
      expect(MarketDataRegistry.candleById('coinbase_spot'), isNull);
      expect(MarketDataRegistry.priceById('kraken_spot'), isNotNull);
      expect(MarketDataRegistry.candleById('kraken_spot'), isNull);
    });

    test('every registered candle provider has a matching price provider', () {
      for (final provider in MarketDataRegistry.candleProviders) {
        expect(MarketDataRegistry.priceById(provider.id), isNotNull,
            reason: 'Missing price capability for ${provider.id}');
      }
    });
  });
}
