import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/trade.dart';
import '../../../repositories/trade_pnl_history_repository.dart';

class TradePriceHistoryChart extends StatefulWidget {
  const TradePriceHistoryChart({super.key, required this.trade});

  final Trade trade;

  @override
  State<TradePriceHistoryChart> createState() =>
      _TradePriceHistoryChartState();
}

class _TradePriceHistoryChartState extends State<TradePriceHistoryChart>
    with WidgetsBindingObserver {
  List<TradePnlHistoryPoint> _points = const [];
  bool _loading = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHistory();
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _loadHistory(),
    );
  }

  @override
  void didUpdateWidget(covariant TradePriceHistoryChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trade.tradeId != widget.trade.tradeId ||
        oldWidget.trade.tradeStatus != widget.trade.tradeStatus ||
        oldWidget.trade.exitTime != widget.trade.exitTime) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    try {
      final points = await TradePnlHistoryRepository.instance
          .getHistory(widget.trade.tradeId);
      if (!mounted) return;
      setState(() {
        _points = points
            .where((point) =>
                point.marketPrice.isFinite && point.marketPrice > 0)
            .toList(growable: false);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadHistory();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  String _price(double value) {
    final digits = value >= 1000
        ? 2
        : value >= 1
            ? 4
            : 7;
    return value.toStringAsFixed(digits);
  }

  String _timeLabel(DateTime value) {
    final local = value.toLocal();
    return '${local.month.toString().padLeft(2, '0')}/'
        '${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'نمودار تاریخچه قیمت دارایی',
          textAlign: TextAlign.right,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_points.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'برای این معامله هنوز تاریخچه قیمت ثبت نشده است.',
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 8,
            children: [
              _PriceMetric(
                label: 'قیمت ورود',
                value: widget.trade.entryPrice == null
                    ? '—'
                    : _price(widget.trade.entryPrice!),
              ),
              _PriceMetric(
                label: 'آخرین قیمت ثبت‌شده',
                value: _price(_points.last.marketPrice),
              ),
              _PriceMetric(
                label: 'قیمت خروج',
                value: widget.trade.exitPrice == null
                    ? 'در حال معامله'
                    : _price(widget.trade.exitPrice!),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 245,
            width: double.infinity,
            child: CustomPaint(
              painter: _TradePriceLinePainter(
                points: _points,
                axisStart: widget.trade.entryTime,
                axisEnd: widget.trade.exitTime ?? DateTime.now(),
                textColor: colors.onSurfaceVariant,
                gridColor: colors.outlineVariant,
                lineColor: colors.primary,
                markerColor: colors.secondary,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _timeLabel(widget.trade.entryTime),
                style: theme.textTheme.labelSmall,
              ),
              Text(
                _timeLabel(widget.trade.exitTime ?? DateTime.now()),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'هر نقطه نشان‌دهنده قیمت ثبت‌شده در زمان مربوط به خودش است.',
            textAlign: TextAlign.right,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ],
    );
  }
}

class _PriceMetric extends StatelessWidget {
  const _PriceMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _TradePriceLinePainter extends CustomPainter {
  _TradePriceLinePainter({
    required this.points,
    required this.axisStart,
    required this.axisEnd,
    required this.textColor,
    required this.gridColor,
    required this.lineColor,
    required this.markerColor,
  });

  final List<TradePnlHistoryPoint> points;
  final DateTime axisStart;
  final DateTime axisEnd;
  final Color textColor;
  final Color gridColor;
  final Color lineColor;
  final Color markerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const left = 76.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 10.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      math.max(left + 1, size.width - right).toDouble(),
      math.max(top + 1, size.height - bottom).toDouble(),
    );

    final values = points.map((point) => point.marketPrice).toList();
    final rawMin = values.reduce((a, b) => a < b ? a : b);
    final rawMax = values.reduce((a, b) => a > b ? a : b);
    final spread = rawMax - rawMin;
    final padding = (spread.abs() < 0.0000001
        ? math.max(rawMax.abs() * 0.002, 0.000001)
        : spread * 0.12).toDouble();
    final minValue = rawMin - padding;
    final maxValue = rawMax + padding;

    final duration = axisEnd.difference(axisStart).inMilliseconds;
    double xAt(DateTime time) {
      if (duration <= 0) return chart.center.dx;
      final elapsed = time.difference(axisStart).inMilliseconds;
      final fraction = (elapsed / duration).clamp(0.0, 1.0).toDouble();
      return chart.left + chart.width * fraction;
    }

    double yAt(double value) =>
        chart.bottom -
        ((value - minValue) / (maxValue - minValue)) * chart.height;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.7;
    for (var i = 0; i <= 4; i++) {
      final value = maxValue - (maxValue - minValue) * i / 4;
      final y = yAt(value);
      canvas.drawLine(
        Offset(chart.left, y),
        Offset(chart.right, y),
        gridPaint,
      );
      _drawLabel(
        canvas,
        _formatAxisPrice(value),
        Offset(0, y - 7),
        textColor,
        left - 7,
      );
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final point = Offset(
        xAt(points[i].recordedAt),
        yAt(points[i].marketPrice),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final first = Offset(
      xAt(points.first.recordedAt),
      yAt(points.first.marketPrice),
    );
    final last = Offset(
      xAt(points.last.recordedAt),
      yAt(points.last.marketPrice),
    );
    canvas.drawCircle(first, 4, Paint()..color = markerColor);
    canvas.drawCircle(last, 4, Paint()..color = lineColor);
  }

  String _formatAxisPrice(double value) {
    final digits = value.abs() >= 1000
        ? 2
        : value.abs() >= 1
            ? 4
            : 7;
    return value.toStringAsFixed(digits);
  }

  void _drawLabel(
    Canvas canvas,
    String value,
    Offset offset,
    Color color,
    double maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: color, fontSize: 9),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TradePriceLinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.axisStart != axisStart ||
        oldDelegate.axisEnd != axisEnd ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.gridColor != gridColor;
  }
}
