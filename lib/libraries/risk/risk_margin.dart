/// Core risk, exposure, and margin calculations shared by trade workflows.
///
/// These are simplified estimates. Exchange liquidation prices can differ
/// because of maintenance tiers, fees, funding, and exchange-specific rules.
class RiskMarginCalculator {
  const RiskMarginCalculator._();

  static double calculateNotionalVolume({
    required double margin,
    required double leverage,
  }) {
    if (margin <= 0 || leverage <= 0) return 0;
    return margin * leverage;
  }

  static double calculatePriceDistance(double first, double second) =>
      (first - second).abs();

  static double calculateExposureValue({
    required double volume,
    required double entryPrice,
    required double priceDistance,
  }) {
    if (volume <= 0 || entryPrice <= 0 || priceDistance < 0) return 0;
    return volume * (priceDistance / entryPrice);
  }

  static double calculateRiskPercent({
    required double riskValue,
    required double margin,
  }) {
    if (riskValue <= 0 || margin <= 0) return 0;
    return (riskValue / margin) * 100;
  }

  static double calculateLiquidationDistancePercent({
    required double leverage,
  }) {
    if (leverage <= 0) return 0;
    return 100 / leverage;
  }

  /// Simplified leverage-only estimate; not an exchange liquidation formula.
  static double estimateLiquidationPrice({
    required double entryPrice,
    required double leverage,
    required bool isLong,
  }) {
    if (entryPrice <= 0 || leverage <= 0) return 0;
    final distancePercent = calculateLiquidationDistancePercent(
      leverage: leverage,
    );
    final factor = distancePercent / 100;
    return isLong
        ? entryPrice * (1 - factor)
        : entryPrice * (1 + factor);
  }

  static double calculateRiskRewardTarget({
    required double entryPrice,
    required double stopPrice,
    required double riskReward,
    required bool isLong,
  }) {
    if (entryPrice <= 0 || stopPrice <= 0 || riskReward <= 0) return 0;
    final distance = calculatePriceDistance(entryPrice, stopPrice);
    return isLong
        ? entryPrice + distance * riskReward
        : entryPrice - distance * riskReward;
  }
}
