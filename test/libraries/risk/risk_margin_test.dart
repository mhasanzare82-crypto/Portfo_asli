import 'package:flutter_test/flutter_test.dart';
import 'package:lbank_gold/libraries/risk/risk_margin.dart';

void main() {
  group('RiskMarginCalculator', () {
    test('calculates notional volume from margin and leverage', () {
      expect(
        RiskMarginCalculator.calculateNotionalVolume(
          margin: 100,
          leverage: 5,
        ),
        500,
      );
    });

    test('returns zero for invalid margin or leverage', () {
      expect(
        RiskMarginCalculator.calculateNotionalVolume(
          margin: 0,
          leverage: 5,
        ),
        0,
      );
      expect(
        RiskMarginCalculator.calculateNotionalVolume(
          margin: 100,
          leverage: 0,
        ),
        0,
      );
    });

    test('calculates exposure-based risk value', () {
      expect(
        RiskMarginCalculator.calculateExposureValue(
          volume: 1000,
          entryPrice: 200,
          priceDistance: 10,
        ),
        50,
      );
    });

    test('calculates risk as a percentage of margin', () {
      expect(
        RiskMarginCalculator.calculateRiskPercent(
          riskValue: 25,
          margin: 250,
        ),
        10,
      );
    });

    test('estimates liquidation price on both sides', () {
      expect(
        RiskMarginCalculator.estimateLiquidationPrice(
          entryPrice: 100,
          leverage: 10,
          isLong: true,
        ),
        90,
      );
      expect(
        RiskMarginCalculator.estimateLiquidationPrice(
          entryPrice: 100,
          leverage: 10,
          isLong: false,
        ),
        closeTo(110, 1e-10),
      );
    });

    test('calculates risk reward target for long and short trades', () {
      expect(
        RiskMarginCalculator.calculateRiskRewardTarget(
          entryPrice: 100,
          stopPrice: 95,
          riskReward: 2,
          isLong: true,
        ),
        110,
      );
      expect(
        RiskMarginCalculator.calculateRiskRewardTarget(
          entryPrice: 100,
          stopPrice: 105,
          riskReward: 2,
          isLong: false,
        ),
        90,
      );
    });
  });
}
