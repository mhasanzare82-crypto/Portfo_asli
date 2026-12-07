import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../calculators/pnl_calculator.dart';
import '../models/trade.dart';
import '../repositories/trade_chart_history_repository.dart';
import '../services/lbank_kline_service.dart';

class TradePnlCandlestickChart extends StatefulWidget {
  const TradePnlCandlestickChart({
    super.key,
    required this.trade,
    this.onLivePriceChanged,
  });

  final Trade trade;
  final ValueChanged<double>? onLivePriceChanged;

  @override
  State<TradePnlCandlestickChart> createState() =>
      _TradePnlCandlestickChartState();
}

class _TradePnlCandlestickChartState
    extends State<TradePnlCandlestickChart> {
  final TradeChartHistoryRepository _historyRepository =
      TradeChartHistoryRepository();

  List<LBankKline> _candles = const [];
  List<_PnlPoint> _points = const [];
  LBankKlineService? _liveService;
  StreamSubscription<List<LBankKline>>? _liveSubscription;
  Timer? _sampleTimer;
  double? _livePrice;
  String _interval = '1m';
  String? _error;
  bool _loading = true;
  int? _lastSampleMinute;

  Trade get _trade => widget.trade;

  String get _tradeSignature => [
        _trade.assetSymbol.trim().toUpperCase(),
        _trade.tradeDirection.name,
        _trade.entryPrice?.toString() ?? '',
        _trade.volumeAmount.toString(),
        _trade.feePerHundred.toString(),
        _trade.tradeFee.toString(),
      ].join('|');

  DateTime get _chartEnd => _trade.exitTime ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TradePnlCandlestickChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trade.tradeId != widget.trade.tradeId ||
        oldWidget.trade.tradeStatus != widget.trade.tradeStatus ||
        oldWidget.trade.exitTime != widget.trade.exitTime ||
        oldWidget.trade.entryTime != widget.trade.entryTime ||
        oldWidget.trade.assetSymbol != widget.trade.assetSymbol ||
        oldWidget.trade.volumeAmount != widget.trade.volumeAmount ||
        oldWidget.trade.tradeFee != widget.trade.tradeFee ||
        oldWidget.trade.entryPrice != widget.trade.entryPrice ||
        oldWidget.trade.tradeDirection != widget.trade.tradeDirection) {
      _load();
    }
  }

  String _intervalFor(Duration duration) {
    final minutes = math.max(1, duration.inMinutes);
    if (minutes <= 1000) return '1m';
    if (minutes <= 5000) return '5m';
    if (minutes <= 15000) return '15m';
    if (minutes <= 60000) return '1h';
    if (minutes <= 240000) return '4h';
    return '1d';
  }

  Future<void> _load() async {
    await _stopLive();
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _livePrice = null;
    });

    final start = _trade.entryTime;
    final end = _chartEnd.isBefore(start) ? start : _chartEnd;
    final interval = _intervalFor(end.difference(start));
    var resolvedInterval = interval;

    try {
      final cached = await _historyRepository.getHistory(_trade.tradeId);
      var candles = <LBankKline>[];
      var points = <_PnlPoint>[];

      if (cached != null) {
        final rawCandles = cached['candles'];
        if (rawCandles is List) {
          candles = rawCandles
              .whereType<Map>()
              .map((row) => LBankKline(
                    time: DateTime.fromMillisecondsSinceEpoch(
                      (row['time'] as num).toInt(),
                      isUtc: true,
                    ),
                    open: (row['open'] as num).toDouble(),
                    high: (row['high'] as num).toDouble(),
                    low: (row['low'] as num).toDouble(),
                    close: (row['close'] as num).toDouble(),
                    volume: (row['volume'] as num?)?.toDouble() ?? 0,
                  ))
              .toList();
        }
        final rawPoints = cached['pnl_points'];
        if (cached['trade_signature'] == _tradeSignature && rawPoints is List) {
          points = rawPoints
              .whereType<Map>()
              .map((row) => _PnlPoint(
                    timeMs: (row['time'] as num).toInt(),
                    price: (row['price'] as num).toDouble(),
                    pnl: (row['pnl'] as num).toDouble(),
                  ))
              .toList();
        }
      }

      try {
        final historyService = LBankKlineService();
        try {
          final fetched = await historyService.fetchHistory(
            symbol: _trade.assetSymbol,
            interval: interval,
            startTime: start,
            endTime: end,
            limit: 1000,
          );
          if (fetched.isNotEmpty) {
            candles = fetched;
          } else if (candles.isNotEmpty) {
            resolvedInterval =
                cached?['candle_interval']?.toString() ?? interval;
          }
        } finally {
          await historyService.dispose();
        }
      } catch (error) {
        if (candles.isEmpty) {
          _error = error.toString();
        } else {
          resolvedInterval =
              cached?['candle_interval']?.toString() ?? interval;
        }
      }

      final pointByTime = <int, _PnlPoint>{};
      for (final candle in candles) {
        final time = candle.time.millisecondsSinceEpoch;
        if (time < start.millisecondsSinceEpoch ||
            time > end.millisecondsSinceEpoch) {
          continue;
        }
        pointByTime[time] = _PnlPoint(
          timeMs: time,
          price: candle.close,
          pnl: PnlCalculator.netPnl(_trade, candle.close),
        );
      }
      for (final point in points) {
        if (point.timeMs >= start.millisecondsSinceEpoch &&
            point.timeMs <= end.millisecondsSinceEpoch) {
          pointByTime[point.timeMs] = point;
        }
      }
      if (_trade.entryPrice != null && _trade.entryPrice! > 0) {
        final time = start.millisecondsSinceEpoch;
        pointByTime[time] = _PnlPoint(
          timeMs: time,
          price: _trade.entryPrice!,
          pnl: PnlCalculator.netPnl(_trade, _trade.entryPrice!),
        );
      }
      if (_trade.tradeStatus == TradeStatus.closed &&
          _trade.exitPrice != null &&
          _trade.exitPrice! > 0) {
        final time = (_trade.exitTime ?? end).millisecondsSinceEpoch;
        pointByTime[time] = _PnlPoint(
          timeMs: time,
          price: _trade.exitPrice!,
          pnl: PnlCalculator.netPnl(_trade, _trade.exitPrice!),
        );
      }

      final mergedPoints = pointByTime.values.toList()
        ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
      candles.sort((a, b) => a.time.compareTo(b.time));

      if (!mounted) return;
      setState(() {
        _candles = candles;
        _points = mergedPoints;
        _interval = resolvedInterval;
        _loading = false;
      });

      await _saveHistory();
      if (_trade.tradeStatus == TradeStatus.open) {
        await _startLiveSampling();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _startLiveSampling() async {
    final service = LBankKlineService();
    _liveService = service;
    _liveSubscription = service.candlesStream.listen((candles) {
      if (!mounted || candles.isEmpty) return;
      final latest = candles.last;
      setState(() => _livePrice = latest.close);
      widget.onLivePriceChanged?.call(latest.close);
      _recordLivePoint();
    });
    try {
      await service.connect(
        symbol: _trade.assetSymbol,
        interval: '1m',
      );
      _sampleTimer?.cancel();
      _sampleTimer = Timer.periodic(
        const Duration(minutes: 1),
        (_) => _recordLivePoint(),
      );
    } catch (error) {
      if (mounted) setState(() => _error = 'دریافت قیمت زنده: $error');
    }
  }

  void _recordLivePoint() {
    final price = _livePrice;
    if (!mounted ||
        _trade.tradeStatus != TradeStatus.open ||
        price == null ||
        price <= 0) {
      return;
    }

    final now = DateTime.now();
    final minute = now.millisecondsSinceEpoch ~/ 60000;
    if (_lastSampleMinute == minute) return;
    _lastSampleMinute = minute;

    final timestamp = minute * 60000;
    final point = _PnlPoint(
      timeMs: timestamp,
      price: price,
      pnl: PnlCalculator.netPnl(_trade, price),
    );
    final updated = [..._points.where((item) => item.timeMs != timestamp), point]
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));

    setState(() => _points = updated);
    _saveHistory();
  }

  Future<void> _saveHistory() async {
    try {
      await _historyRepository.saveHistory(
        tradeId: _trade.tradeId,
        assetSymbol: _trade.assetSymbol,
        tradeSignature: _tradeSignature,
        candleInterval: _interval,
        candles: _candles
            .map((candle) => <String, Object?>{
                  'time': candle.time.millisecondsSinceEpoch,
                  'open': candle.open,
                  'high': candle.high,
                  'low': candle.low,
                  'close': candle.close,
                  'volume': candle.volume,
                })
            .toList(growable: false),
        pnlPoints: _points
            .map((point) => <String, Object?>{
                  'time': point.timeMs,
                  'price': point.price,
                  'pnl': point.pnl,
                })
            .toList(growable: false),
      );
    } catch (error) {
      debugPrint('Trade chart history save failed: $error');
    }
  }

  Future<void> _stopLive() async {
    _sampleTimer?.cancel();
    _sampleTimer = null;
    await _liveSubscription?.cancel();
    _liveSubscription = null;
    final service = _liveService;
    _liveService = null;
    if (service != null) await service.dispose();
  }

  @override
  void dispose() {
    _sampleTimer?.cancel();
    _liveSubscription?.cancel();
    final service = _liveService;
    if (service != null) service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = _chartEnd.isBefore(_trade.entryTime)
        ? _trade.entryTime
        : _chartEnd;
    final displayPoints = [..._points];
    if (_trade.tradeStatus == TradeStatus.open &&
        _livePrice != null &&
        _livePrice! > 0) {
      displayPoints.add(_PnlPoint(
        timeMs: DateTime.now().millisecondsSinceEpoch,
        price: _livePrice!,
        pnl: PnlCalculator.netPnl(_trade, _livePrice!),
      ));
      displayPoints.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'تغییرات سود و زیان',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'LBank • $_interval',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'کندل قیمت و خط سود/زیان خالص • ثبت نمونه زنده هر یک دقیقه',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null && _candles.isEmpty && _points.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'داده نمودار در دسترس نیست.\n$_error',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 11),
              ),
            )
          else if (_candles.isEmpty && displayPoints.isEmpty && !_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'هنوز داده‌ای برای رسم نمودار ثبت نشده است.',
                textAlign: TextAlign.center,
              ),
            )
          else
            SizedBox(
              height: 238,
              width: double.infinity,
              child: CustomPaint(
                painter: _TradeCombinedChartPainter(
                  candles: _candles,
                  points: displayPoints,
                  startMs: _trade.entryTime.millisecondsSinceEpoch,
                  endMs: end.millisecondsSinceEpoch,
                  textColor: theme.colorScheme.onSurface,
                  gridColor: theme.dividerColor.withValues(alpha: 0.55),
                  profitColor: const Color(0xFF20A66A),
                  lossColor: const Color(0xFFE05260),
                  pnlColor: theme.colorScheme.secondary,
                ),
              ),
            ),
          if (_error != null && (_candles.isNotEmpty || _points.isNotEmpty))
            Text(
              'به‌روزرسانی آنلاین انجام نشد؛ داده ذخیره‌شده نمایش داده می‌شود.',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 9,
                color: theme.colorScheme.error.withValues(alpha: 0.8),
              ),
            ),
        ],
      ),
    );
  }
}

class _PnlPoint {
  const _PnlPoint({
    required this.timeMs,
    required this.price,
    required this.pnl,
  });

  final int timeMs;
  final double price;
  final double pnl;
}

class _TradeCombinedChartPainter extends CustomPainter {
  _TradeCombinedChartPainter({
    required this.candles,
    required this.points,
    required this.startMs,
    required this.endMs,
    required this.textColor,
    required this.gridColor,
    required this.profitColor,
    required this.lossColor,
    required this.pnlColor,
  });

  final List<LBankKline> candles;
  final List<_PnlPoint> points;
  final int startMs;
  final int endMs;
  final Color textColor;
  final Color gridColor;
  final Color profitColor;
  final Color lossColor;
  final Color pnlColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const leftAxis = 54.0;
    const rightAxis = 68.0;
    const top = 12.0;
    const bottom = 25.0;
    final plotLeft = leftAxis;
    final plotRight = size.width - rightAxis;
    final plotTop = top;
    final plotBottom = size.height - bottom;
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 4 || plotHeight <= 4) return;

    final safeEnd = endMs <= startMs ? startMs + 60000 : endMs;
    double xFor(int timeMs) =>
        plotLeft +
        ((timeMs - startMs) / (safeEnd - startMs))
                .clamp(0.0, 1.0)
                .toDouble() *
            plotWidth;

    var priceValues = <double>[
      ...candles.expand((candle) => [candle.low, candle.high]),
      ...points.map((point) => point.price),
    ].where((value) => value.isFinite && value > 0).toList();
    if (priceValues.isEmpty) return;
    var minPrice = priceValues.reduce(math.min);
    var maxPrice = priceValues.reduce(math.max);
    if (maxPrice <= minPrice) {
      final delta = math.max(0.00000001, maxPrice.abs() * 0.001);
      minPrice -= delta;
      maxPrice += delta;
    }
    final pricePadding = (maxPrice - minPrice) * 0.06;
    minPrice -= pricePadding;
    maxPrice += pricePadding;
    final priceRange = maxPrice - minPrice;

    var pnlValues = points
        .map((point) => point.pnl)
        .where((value) => value.isFinite)
        .toList();
    if (pnlValues.isEmpty) pnlValues = [0];
    var minPnl = pnlValues.reduce(math.min);
    var maxPnl = pnlValues.reduce(math.max);
    if (maxPnl <= minPnl) {
      final delta = math.max(0.01, maxPnl.abs() * 0.08);
      minPnl -= delta;
      maxPnl += delta;
    }
    final pnlPadding = (maxPnl - minPnl) * 0.08;
    minPnl -= pnlPadding;
    maxPnl += pnlPadding;
    final pnlRange = maxPnl - minPnl;

    double yForPrice(double price) =>
        plotTop + (maxPrice - price) / priceRange * plotHeight;
    double yForPnl(double pnl) =>
        plotBottom - (pnl - minPnl) / pnlRange * plotHeight;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.7;
    final axisStyle = TextStyle(color: textColor, fontSize: 8);
    for (var i = 0; i <= 4; i++) {
      final fraction = i / 4;
      final y = plotTop + plotHeight * fraction;
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);
      final price = maxPrice - priceRange * fraction;
      final pnl = maxPnl - pnlRange * fraction;
      _drawText(
        canvas,
        _formatPrice(price),
        Offset(plotRight + 4, y - 5),
        axisStyle,
        rightAxis - 5,
      );
      _drawText(
        canvas,
        _formatPnl(pnl),
        Offset(1, y - 5),
        axisStyle,
        leftAxis - 5,
      );
    }

    final candleWidth = math.max(
      1.2,
      math.min(7.0, plotWidth / math.max(1, candles.length) * 0.68),
    );
    for (final candle in candles) {
      final time = candle.time.millisecondsSinceEpoch;
      if (time < startMs || time > safeEnd) continue;
      final x = xFor(time);
      final rising = candle.close >= candle.open;
      final color = rising ? profitColor : lossColor;
      final paint = Paint()
        ..color = color
        ..strokeWidth = math.max(1, candleWidth * 0.22);
      canvas.drawLine(
        Offset(x, yForPrice(candle.high)),
        Offset(x, yForPrice(candle.low)),
        paint,
      );
      final openY = yForPrice(candle.open);
      final closeY = yForPrice(candle.close);
      final rect = Rect.fromLTRB(
        x - candleWidth / 2,
        math.min(openY, closeY),
        x + candleWidth / 2,
        math.max(math.min(openY, closeY) + 1.1, math.max(openY, closeY)),
      );
      canvas.drawRect(rect, Paint()..color = color);
    }

    if (points.isNotEmpty) {
      final ordered = [...points]
        ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
      final path = Path();
      for (var i = 0; i < ordered.length; i++) {
        final point = ordered[i];
        final offset = Offset(
          xFor(point.timeMs),
          yForPnl(point.pnl),
        );
        if (i == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = pnlColor
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      final first = ordered.first;
      final last = ordered.last;
      canvas.drawCircle(
        Offset(xFor(first.timeMs), yForPnl(first.pnl)),
        3,
        Paint()..color = first.pnl >= 0 ? profitColor : lossColor,
      );
      canvas.drawCircle(
        Offset(xFor(last.timeMs), yForPnl(last.pnl)),
        3,
        Paint()..color = last.pnl >= 0 ? profitColor : lossColor,
      );
    }

    final entryX = xFor(startMs);
    canvas.drawLine(
      Offset(entryX, plotTop),
      Offset(entryX, plotBottom),
      Paint()
        ..color = textColor.withValues(alpha: 0.55)
        ..strokeWidth = 0.8,
    );
    if (endMs > startMs) {
      final endX = xFor(endMs);
      canvas.drawLine(
        Offset(endX, plotTop),
        Offset(endX, plotBottom),
        Paint()
          ..color = textColor.withValues(alpha: 0.55)
          ..strokeWidth = 0.8,
      );
    }

    final startDate = DateTime.fromMillisecondsSinceEpoch(startMs).toLocal();
    final endDate = DateTime.fromMillisecondsSinceEpoch(endMs).toLocal();
    final longRange = endDate.difference(startDate).inHours >= 24;
    final startLabel = _formatTime(startDate, longRange);
    final endLabel = _formatTime(endDate, longRange);
    _drawText(
      canvas,
      startLabel,
      Offset(plotLeft, plotBottom + 5),
      axisStyle,
      plotWidth / 2,
    );
    _drawText(
      canvas,
      endLabel,
      Offset(plotRight - plotWidth / 2, plotBottom + 5),
      axisStyle,
      plotWidth / 2,
    );
  }

  static String _formatPrice(double value) {
    if (value.abs() >= 1000) return value.toStringAsFixed(1);
    if (value.abs() >= 1) return value.toStringAsFixed(3);
    return value.toStringAsPrecision(4);
  }

  static String _formatPnl(double value) {
    final prefix = value > 0 ? '+' : '';
    return '$prefix${value.toStringAsFixed(2)}';
  }

  static String _formatTime(DateTime value, bool longRange) {
    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
    if (!longRange) return time;
    return '${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')} $time';
  }

  static void _drawText(
    Canvas canvas,
    String value,
    Offset offset,
    TextStyle style,
    double maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(1.0, maxWidth));
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TradeCombinedChartPainter oldDelegate) => true;
}
