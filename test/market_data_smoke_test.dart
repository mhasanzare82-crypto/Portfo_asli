import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lbank_gold/core/market_data/market_data_registry.dart';

const _symbols = <String, String>{
  'lbank_futures':'BTCUSDT',
  'binance_usdt_futures':'BTCUSDT',
  'bybit_linear':'BTCUSDT',
  'okx_swap':'BTCUSDT',
  'bitget_usdt_futures':'BTCUSDT',
  'coinbase_spot':'BTCUSD',
  'kraken_spot':'BTCUSD',
  'biquote':'BTCUSD',
  'deriv_public':'R_100',
  'kucoin_usdt_futures':'BTCUSDT',
};

void main() {
  final enabled = Platform.environment['RUN_MARKET_DATA_SMOKE'] == 'true';

  group('Live market-data smoke tests', () {
    for (final provider in MarketDataRegistry.priceProviders) {
      final symbol = _symbols[provider.id]!;
      test('price: ${provider.displayName} ($symbol)', () async {
        final result = await provider.fetchPrice(symbol)
            .timeout(const Duration(seconds: 30));
        expect(result.price, greaterThan(0));
        expect(result.price.isFinite, isTrue);
        expect(result.source, provider.id);
        expect(result.symbol, symbol);
      }, skip: !enabled, timeout: const Timeout(Duration(seconds: 40)));
    }

    for (final provider in MarketDataRegistry.candleProviders) {
      final symbol = _symbols[provider.id]!;
      test('OHLC: ${provider.displayName} ($symbol)', () async {
        final candles = await provider.fetchCandles(
          symbol:symbol, interval:'1h', limit:10,
        ).timeout(const Duration(seconds: 35));
        expect(candles, isNotEmpty);
        for (final candle in candles) {
          expect(candle.source, provider.id);
          expect(candle.open, greaterThan(0));
          expect(candle.high, greaterThanOrEqualTo(candle.open));
          expect(candle.high, greaterThanOrEqualTo(candle.close));
          expect(candle.low, lessThanOrEqualTo(candle.open));
          expect(candle.low, lessThanOrEqualTo(candle.close));
          expect(candle.close, greaterThan(0));
          expect(candle.volume, greaterThanOrEqualTo(0));
        }
      }, skip: !enabled, timeout: const Timeout(Duration(seconds: 45)));
    }
  });
}
