import 'dart:math' as math;

import 'package:flutter/material.dart';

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
  String _interval = '1m';
  String? _error;
  bool _loading = true;

  Trade get _trade => widget.trade;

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
        oldWidget.trade.volumeAmount != widget.trade.volumeAmount ||
        oldWidget.trade.tradeFee != widget.trade.tradeFee ||
        oldWidget.trade.entryPrice != widget.trade.entryPrice ||
        oldWidget.trade.tradeDirection != widget.trade.tradeDirection) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _interval = '1m';
      final cached = await _historyRepository.getHistory(_trade.tradeId);
      final candles = <LBankKline>[];
      final points = <_PnlPoint>[];
      if (cached != null) {
        _interval = cached['candle_interval']?.toString() ?? '1m';
        final rawCandles = cached['candles'];
        if (rawCandles is List) {
          for (final item in rawCandles.whereType<Map>()) {
            final time = item['time'];
            final open = item['open'];
            final high = item['high'];
            final low = item['low'];
            final close = item['close'];
            if (time is! num || open is! num || high is! num ||
                low is! num || close is! num) {
              continue;
            }
            candles.add(LBankKline(
              time: DateTime.fromMillisecondsSinceEpoch(time.toInt(), isUtc: true),
              open: open.toDouble(),
              high: high.toDouble(),
              low: low.toDouble(),
              close: close.toDouble(),
              volume: (item['volume'] as num?)?.toDouble() ?? 0,
            ));
          }
        }
        final rawPoints = cached['pnl_points'];
        if (rawPoints is List) {
          for (final item in rawPoints.whereType<Map>()) {
            final time = item['time'];
            final price = item['price'];
            final pnl = item['pnl'];
            if (time is! num || price is! num || pnl is! num) continue;
            points.add(_PnlPoint(
              timeMs: time.toInt(),
              price: price.toDouble(),
              pnl: pnl.toDouble(),
            ));
          }
        }
      } else if (_trade.tradeStatus == TradeStatus.closed) {
        _error = 'تاریخچه نمودار برای این معامله ذخیره نشده است.';
      }
      candles.sort((a, b) => a.time.compareTo(b.time));
      points.sort((a, b) => a.timeMs.compareTo(b.timeMs));
      if (!mounted) return;
      setState(() {
        _candles = candles;
        _points = points;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = _trade.exitTime ?? _trade.entryTime;
    final displayPoints = [..._points];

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
            'کندل‌های تاریخی LBank و خط سود/زیان خالص معامله',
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
              _error!,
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
