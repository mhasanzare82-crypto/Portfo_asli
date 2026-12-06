import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../calculators/pnl_calculator.dart';
import '../models/trade.dart';
import '../screens/color_settings_page.dart';
import '../screens/trade_card_settings_page.dart';
import '../utils/number_formatter.dart';

/// کارت خلاصه کامل معامله.
///
/// برای معامله باز، مقادیر لحظه‌ای با livePrice محاسبه می‌شوند.
/// برای معامله بسته، مقادیر نهایی ذخیره‌شده استفاده می‌شوند.
class TradeCard extends StatefulWidget {
  const TradeCard({
    super.key,
    required this.trade,
    required this.livePrice,
    required this.onTap,
  });

  final Trade trade;
  final double livePrice;
  final VoidCallback onTap;

  @override
  State<TradeCard> createState() => _TradeCardState();
}

class _TradeCardState extends State<TradeCard> {
  Set<String> _visibleFields = TradeCardFieldKeys.defaultVisible.toSet();

  bool _settingsLoaded = false;
  int _decimalDigits = 4;
  static const String _decimalPreferenceKey = 'open_positions_decimal_digits';

  @override
  void initState() {
    super.initState();

    _loadFieldSettings();
    _loadDecimalPreference();
  }

  Future<void> _loadDecimalPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _decimalDigits =
          (prefs.getInt(_decimalPreferenceKey) ?? 4).clamp(0, 8).toInt();
    });
  }

  @override
  void didUpdateWidget(
    TradeCard oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.trade.id != widget.trade.id) {
      _loadFieldSettings();
    }
  }

  Future<void> _loadFieldSettings() async {
    final fields = await TradeCardFieldSettings.load();

    if (!mounted) {
      return;
    }

    setState(() {
      _visibleFields = fields;
      _settingsLoaded = true;
    });
  }

  bool _show(String key) {
    return _visibleFields.contains(key);
  }

  // =========================================================
  // رنگ سود و زیان
  // =========================================================

  Color? _pnlColor(
    double value,
  ) {
    if (value > 0) {
      return AppColors.profit;
    }

    if (value < 0) {
      return AppColors.loss;
    }

    return null;
  }

  // =========================================================
  // قالب‌بندی اعداد
  // =========================================================

  String _number(
    double value, {
    int? decimals,
  }) {
    return formatNumber(
      value,
      decimals: decimals ?? _decimalDigits,
    );
  }

  String _money(
    double value,
  ) {
    return formatMoney(
      value,
      decimals: _decimalDigits,
    );
  }

  String _percent(
    double value,
  ) {
    return formatPercent(
      value,
      decimals: 2,
    );
  }

  String _duration(
    int seconds,
  ) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    return formatDigits('${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}');
  }

  // =========================================================
  // فیلد کارت
  // =========================================================

  Widget _field(
    String fieldKey,
    String title,
    String value, {
    Color? valueColor,
  }) {
    if (!_show(fieldKey)) {
      return const SizedBox.shrink();
    }

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(
          bottom: 7,
          left: 2,
          right: 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 9.5,
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(
              height: 2,
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                value,
                textAlign: TextAlign.left,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: valueColor ?? AppColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(
    List<Widget> children,
  ) {
    final visibleChildren = children
        .where(
          (child) => child is! SizedBox,
        )
        .toList();

    if (visibleChildren.isEmpty) {
      return const SizedBox.shrink();
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  // =========================================================
  // ساخت کارت
  // =========================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    if (!_settingsLoaded) {
      return Card(
        margin: const EdgeInsets.only(
          bottom: 10,
        ),
        child: const SizedBox(
          height: 100,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    final trade = widget.trade;

    final bool isClosed = trade.tradeStatus == TradeStatus.closed;

    final double currentPrice =
        isClosed ? (trade.exitPrice ?? 0).toDouble() : widget.livePrice;

    final double entry = (trade.entryPrice ?? 0).toDouble();

    final double stop = (trade.stopPrice ?? 0).toDouble();

    final double target = (trade.targetPrice ?? 0).toDouble();

    // =========================================================
    // سود و زیان
    // =========================================================

    double pnl = 0.0;

    if (currentPrice > 0 && entry > 0) {
      pnl = PnlCalculator.netPnl(
        trade,
        currentPrice,
      ).toDouble();
    }

    if (isClosed) {
      pnl = trade.finalPnl != 0 ? trade.finalPnl : pnl;
    }

    final double pnlMarginPercent =
        trade.marginAmount > 0 ? (pnl / trade.marginAmount) * 100 : 0.0;

    final pnlColor = _pnlColor(pnl);

    // =========================================================
    // تغییر قیمت
    // =========================================================

    double priceChangePercent = 0.0;

    if (entry > 0 && currentPrice > 0) {
      if (trade.tradeDirection == TradeDirection.long) {
        priceChangePercent = ((currentPrice - entry) / entry) * 100;
      } else {
        priceChangePercent = ((entry - currentPrice) / entry) * 100;
      }
    }

    // =========================================================
    // بازدهی
    // =========================================================

    final double roiPercent =
        trade.marginAmount > 0 ? (pnl / trade.marginAmount) * 100 : 0.0;

    // =========================================================
    // ریسک
    // =========================================================

    final double riskDollar = trade.riskValue;

    final double riskMarginPercent =
        trade.marginAmount > 0 ? (riskDollar / trade.marginAmount) * 100 : 0.0;

    // =========================================================
    // نسبت ریسک به بازده لحظه‌ای
    // =========================================================

    double liveRiskReward = 0.0;

    if (entry > 0 && stop > 0 && target > 0 && currentPrice > 0) {
      double distanceToStop;
      double distanceToTarget;

      if (trade.tradeDirection == TradeDirection.long) {
        distanceToStop = (currentPrice - stop).abs();

        distanceToTarget = (target - currentPrice).abs();
      } else {
        distanceToStop = (stop - currentPrice).abs();

        distanceToTarget = (currentPrice - target).abs();
      }

      if (distanceToTarget > 0) {
        liveRiskReward = distanceToStop / distanceToTarget;
      }
    }

    final double displayedRiskReward =
        isClosed ? trade.finalRiskReward : liveRiskReward;

    // =========================================================
    // افت سرمایه
    // =========================================================

    double currentDrawdownPercent = 0.0;

    if (entry > 0 && currentPrice > 0) {
      if (trade.tradeDirection == TradeDirection.long) {
        currentDrawdownPercent = ((entry - currentPrice) / entry) * 100;
      } else {
        currentDrawdownPercent = ((currentPrice - entry) / entry) * 100;
      }

      if (currentDrawdownPercent < 0) {
        currentDrawdownPercent = 0.0;
      }
    }

    final double maxDrawdownPercent = isClosed
        ? trade.maxDrawdownPricePercent
        : currentDrawdownPercent > trade.maxDrawdownPricePercent
            ? currentDrawdownPercent
            : trade.maxDrawdownPricePercent;

    final double maxDrawdownDollar =
        trade.volumeAmount * maxDrawdownPercent / 100;

    final double maxDrawdownMarginPercent = trade.marginAmount > 0
        ? (maxDrawdownDollar / trade.marginAmount) * 100
        : 0.0;

    // =========================================================
    // اثر روی سرمایه
    // =========================================================

    final double marginEffectPercent =
        trade.marginAmount > 0 ? (pnl / trade.marginAmount) * 100 : 0.0;

    // =========================================================
    // مدت معامله
    // =========================================================

    int durationSeconds = trade.durationSeconds;

    if (!isClosed) {
      durationSeconds = DateTime.now()
          .difference(
            trade.entryTime,
          )
          .inSeconds;

      if (durationSeconds < 0) {
        durationSeconds = 0;
      }
    }

    // =========================================================
    // موقعیت قیمت روی نوار
    // =========================================================

    double progress = 0.0;

    if (entry > 0 && stop > 0 && target > 0 && currentPrice > 0) {
      if (trade.tradeDirection == TradeDirection.long) {
        final double total = target - stop;

        if (total > 0) {
          progress = (currentPrice - stop) / total;
        }
      } else {
        final double total = stop - target;

        if (total > 0) {
          progress = (stop - currentPrice) / total;
        }
      }
    }

    progress = progress
        .clamp(
          0.0,
          1.0,
        )
        .toDouble();

    // =========================================================
    // رنگ جهت معامله
    // =========================================================

    final bool isLong = trade.tradeDirection == TradeDirection.long;

    final Color directionColor = isLong ? AppColors.long : AppColors.short;

    final Color directionBackground = directionColor.withValues(
      alpha: 0.15,
    );

    // =========================================================
    // کارت
    // =========================================================

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Card(
        margin: const EdgeInsets.only(
          bottom: 10,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // =================================================
                // سربرگ
                // =================================================

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        trade.assetSymbol,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: directionBackground,
                      ),
                      child: Text(
                        isLong ? 'لانگ' : 'شورت',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: directionColor,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 5,
                ),

                Row(
                  children: [
                    Text(
                      trade.tradeType == TradeType.scalp ? 'اسکالپ' : 'روزانه',
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Text(
                      trade.tradeTimeframe,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: AppColors.boxBackground,
                      ),
                      child: Text(
                        trade.marginMode == 'cross' ? 'کراس' : 'ایزوله',
                        style: TextStyle(
                            color: AppColors.secondaryText, fontSize: 11),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      isClosed ? 'بسته' : 'باز',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isClosed
                            ? AppColors.secondaryText
                            : AppColors.success,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 14,
                ),

                // =================================================
                // قیمت فعلی
                // =================================================

                if (_show(
                  TradeCardFieldKeys.currentPrice,
                ))
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(
                      10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        10,
                      ),
                      color: AppColors.boxBackground,
                      border: Border.all(
                        color: AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.show_chart,
                          size: 19,
                          color: AppColors.livePrice,
                        ),
                        const SizedBox(
                          width: 7,
                        ),
                        Text(
                          'قیمت فعلی',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.text,
                          ),
                        ),
                        const Spacer(),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            currentPrice > 0
                                ? _number(
                                    currentPrice,
                                    decimals: _decimalDigits,
                                  )
                                : '-',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.livePrice,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_show(
                  TradeCardFieldKeys.currentPrice,
                ))
                  const SizedBox(
                    height: 10,
                  ),

                // =================================================
                // سرمایه
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.margin,
                    'مارجین',
                    _money(
                      trade.marginAmount,
                    ),
                    valueColor: AppColors.neutral,
                  ),
                  _field(
                    TradeCardFieldKeys.leverage,
                    'اهرم',
                    '${_number(trade.leverageValue)}x',
                  ),
                  _field(
                    TradeCardFieldKeys.volume,
                    'حجم معامله',
                    _money(
                      trade.volumeAmount,
                    ),
                    valueColor: AppColors.neutral,
                  ),
                ]),

                // =================================================
                // قیمت‌ها
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.entry,
                    'قیمت ورود',
                    entry > 0
                        ? _number(
                            entry,
                            decimals: _decimalDigits,
                          )
                        : '-',
                    valueColor: AppColors.entry,
                  ),
                  _field(
                    TradeCardFieldKeys.stop,
                    'حد ضرر',
                    stop > 0
                        ? _number(
                            stop,
                            decimals: _decimalDigits,
                          )
                        : '-',
                    valueColor: AppColors.stop,
                  ),
                  _field(
                    TradeCardFieldKeys.target,
                    'هدف',
                    target > 0
                        ? _number(
                            target,
                            decimals: _decimalDigits,
                          )
                        : '-',
                    valueColor: AppColors.target,
                  ),
                ]),

                // =================================================
                // سود و زیان
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.pnl,
                    'سود و زیان',
                    _money(pnl),
                    valueColor: pnlColor,
                  ),
                  _field(
                    TradeCardFieldKeys.roi,
                    'بازدهی',
                    _percent(
                      roiPercent,
                    ),
                    valueColor: pnlColor,
                  ),
                  _field(
                    TradeCardFieldKeys.marginEffect,
                    'اثر روی مارجین',
                    _percent(
                      marginEffectPercent,
                    ),
                    valueColor: pnlColor,
                  ),
                ]),

                // =================================================
                // تغییر قیمت
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.priceChange,
                    'تغییر قیمت',
                    _percent(
                      priceChangePercent,
                    ),
                    valueColor: _pnlColor(
                      priceChangePercent,
                    ),
                  ),
                  _field(
                    TradeCardFieldKeys.pnlMargin,
                    'سود و زیان نسبت به مارجین',
                    _percent(
                      pnlMarginPercent,
                    ),
                    valueColor: pnlColor,
                  ),
                  _field(
                    TradeCardFieldKeys.fee,
                    'کارمزد',
                    _money(
                      trade.tradeFee,
                    ),
                  ),
                ]),

                // =================================================
                // ریسک و سود
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.riskToStop,
                    'ریسک تا حد ضرر',
                    _money(
                      riskDollar,
                    ),
                  ),
                  _field(
                    TradeCardFieldKeys.riskMargin,
                    'ریسک نسبت به مارجین',
                    _percent(
                      riskMarginPercent,
                    ),
                  ),
                  _field(
                    TradeCardFieldKeys.targetProfit,
                    'سود هدف',
                    _money(
                      trade.rewardValue,
                    ),
                  ),
                ]),

                // =================================================
                // نسبت ریسک به بازده
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.targetRR,
                    'نسبت ریسک به بازده هدف',
                    trade.tradeRiskReward > 0
                        ? '1 : ${_number(trade.tradeRiskReward)}'
                        : '-',
                  ),
                  _field(
                    TradeCardFieldKeys.finalRR,
                    isClosed
                        ? 'نسبت ریسک به بازده نهایی'
                        : 'نسبت ریسک به بازده لحظه‌ای',
                    displayedRiskReward > 0
                        ? '1 : ${_number(displayedRiskReward)}'
                        : '-',
                  ),
                ]),

                // =================================================
                // افت سرمایه
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.maxDrawdownPercent,
                    'بیشترین افت سرمایه',
                    _percent(
                      maxDrawdownPercent,
                    ),
                    valueColor:
                        maxDrawdownPercent > 0 ? AppColors.drawdown : null,
                  ),
                  _field(
                    TradeCardFieldKeys.drawdownDollar,
                    'افت سرمایه به دلار',
                    _money(
                      maxDrawdownDollar,
                    ),
                    valueColor:
                        maxDrawdownDollar > 0 ? AppColors.drawdown : null,
                  ),
                  _field(
                    TradeCardFieldKeys.drawdownMargin,
                    'افت سرمایه نسبت به مارجین',
                    _percent(
                      maxDrawdownMarginPercent,
                    ),
                    valueColor: maxDrawdownMarginPercent > 0
                        ? AppColors.drawdown
                        : null,
                  ),
                ]),

                // =================================================
                // مدت معامله
                // =================================================

                _row([
                  _field(
                    TradeCardFieldKeys.duration,
                    'مدت معامله',
                    _duration(
                      durationSeconds,
                    ),
                  ),
                ]),

                // =================================================
                // نوار موقعیت قیمت
                // =================================================

                if (_show(
                  TradeCardFieldKeys.pricePosition,
                )) ...[
                  const SizedBox(
                    height: 3,
                  ),
                  Row(
                    children: [
                      Text(
                        'حد ضرر',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.stop,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'ورود',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.entry,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'هدف',
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.target,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 4,
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      8,
                    ),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: progress,
                      backgroundColor: AppColors.boxBackground,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        directionColor,
                      ),
                    ),
                  ),
                ],

                // =================================================
                // درصد موقعیت
                // =================================================

                if (_show(
                  TradeCardFieldKeys.positionPercent,
                )) ...[
                  const SizedBox(
                    height: 4,
                  ),
                  Center(
                    child: Text(
                      'موقعیت قیمت: '
                      '${formatNumber(
                        progress * 100,
                        decimals: 1,
                      )}٪',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
