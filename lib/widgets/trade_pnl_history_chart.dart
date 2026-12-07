import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/trade.dart';
import '../repositories/trade_pnl_history_repository.dart';

enum _PnlChartUnit { usdt, percent }

class TradePnlHistoryChart extends StatefulWidget {
  const TradePnlHistoryChart({super.key, required this.trade});
  final Trade trade;

  @override
  State<TradePnlHistoryChart> createState() => _TradePnlHistoryChartState();
}

class _TradePnlHistoryChartState extends State<TradePnlHistoryChart>
    with WidgetsBindingObserver {
  List<TradePnlHistoryPoint> _points = const [];
  bool _loading = true;
  _PnlChartUnit _unit = _PnlChartUnit.usdt;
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
  void didUpdateWidget(covariant TradePnlHistoryChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trade.tradeId != widget.trade.tradeId ||
        oldWidget.trade.tradeStatus != widget.trade.tradeStatus ||
        oldWidget.trade.exitTime != widget.trade.exitTime ||
        oldWidget.trade.volumeAmount != widget.trade.volumeAmount ||
        oldWidget.trade.marginAmount != widget.trade.marginAmount) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    try {
      final points = await TradePnlHistoryRepository.instance
          .getHistory(widget.trade.tradeId);
      if (!mounted) return;
      setState(() {
        _points = points;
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

  double _value(TradePnlHistoryPoint point) =>
      _unit == _PnlChartUnit.usdt ? point.pnlUsdt : point.roiPercent;

  String _format(double value) {
    final prefix = value > 0 ? '+' : '';
    final suffix = _unit == _PnlChartUnit.usdt ? ' USDT' : '%';
    return '$prefix${value.toStringAsFixed(2)}$suffix';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_points.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Text(
          'برای این معامله هنوز سابقه قیمت ثبت نشده است.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final values = _points.map(_value).toList();
    final maxProfit = values.where((v) => v > 0).fold<double>(
          0,
          (current, value) => math.max(current, value).toDouble(),
        );
    final maxLoss = values.where((v) => v < 0).fold<double>(
          0,
          (current, value) => math.min(current, value).toDouble(),
        );
    final finalValue = values.last;
    final axisStart = widget.trade.entryTime;
    final axisEnd = widget.trade.exitTime ?? DateTime.now();
    final hasUnrecordedEntryGap = _points.first.recordedAt
        .isAfter(widget.trade.entryTime.add(const Duration(minutes: 1)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'نمودار تغییرات سود و زیان',
                textAlign: TextAlign.right,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            SegmentedButton<_PnlChartUnit>(
              segments: const [
                ButtonSegment(value: _PnlChartUnit.usdt, label: Text('USDT')),
                ButtonSegment(value: _PnlChartUnit.percent, label: Text('درصد')),
              ],
              selected: {_unit},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  setState(() => _unit = selection.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          runSpacing: 8,
          children: [
            _Metric(
              label: 'بیشترین سود شناور',
              value: _format(maxProfit),
              color: Colors.green,
            ),
            _Metric(
              label: 'بیشترین ضرر شناور',
              value: _format(maxLoss),
              color: Colors.red,
            ),
            _Metric(
              label: 'آخرین مقدار',
              value: _format(finalValue),
              color: finalValue >= 0 ? Colors.green : Colors.red,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 245,
          width: double.infinity,
          child: CustomPaint(
            painter: _PnlLinePainter(
              values: values,
              timestamps: _points.map((point) => point.recordedAt).toList(),
              axisStart: axisStart,
              axisEnd: axisEnd,
              textColor: colors.onSurfaceVariant,
              gridColor: colors.outlineVariant,
              zeroColor: colors.outline,
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_timeLabel(axisStart),
                style: Theme.of(context).textTheme.labelSmall),
            Text(_timeLabel(axisEnd),
                style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        if (hasUnrecordedEntryGap)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'داده‌های پیش از شروع پایش در دسترس نیستند؛ نمودار از اولین نمونه ثبت‌شده ادامه پیدا می‌کند.',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ),
      ],
    );
  }

  String _timeLabel(DateTime time) {
    final local = time.toLocal();
    return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(label,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelSmall),
          Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _PnlLinePainter extends CustomPainter {
  _PnlLinePainter({
    required this.values,
    required this.timestamps,
    required this.axisStart,
    required this.axisEnd,
    required this.textColor,
    required this.gridColor,
    required this.zeroColor,
  });

  final List<double> values;
  final List<DateTime> timestamps;
  final DateTime axisStart;
  final DateTime axisEnd;
  final Color textColor;
  final Color gridColor;
  final Color zeroColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const left = 54.0;
    const right = 10.0;
    const top = 12.0;
    const bottom = 22.0;
    final chartRight = math.max(left + 1, size.width - right).toDouble();
    final chartBottom = math.max(top + 1, size.height - bottom).toDouble();
    final chart = Rect.fromLTRB(left, top, chartRight, chartBottom);

    final rawMin = values.reduce((a, b) => a < b ? a : b);
    final rawMax = values.reduce((a, b) => a > b ? a : b);
    var minValue = rawMin < 0 ? rawMin : 0.0;
    var maxValue = rawMax > 0 ? rawMax : 0.0;
    if ((maxValue - minValue).abs() < 0.000001) {
      minValue -= 1;
      maxValue += 1;
    } else {
      final padding = (maxValue - minValue) * 0.12;
      minValue -= padding;
      maxValue += padding;
    }

    final totalDuration = axisEnd.difference(axisStart).inMilliseconds;
    double xAt(int index) {
      if (totalDuration <= 0) return chart.center.dx;
      final elapsed = timestamps[index].difference(axisStart).inMilliseconds;
      final fraction = (elapsed / totalDuration).clamp(0.0, 1.0).toDouble();
      return chart.left + chart.width * fraction;
    }
    double yAt(double value) =>
        chart.bottom - ((value - minValue) / (maxValue - minValue)) * chart.height;

    final gridPaint = Paint()..color = gridColor..strokeWidth = 0.7;
    final zeroPaint = Paint()..color = zeroColor..strokeWidth = 1.3;
    for (var i = 0; i <= 4; i++) {
      final value = maxValue - (maxValue - minValue) * i / 4;
      final y = yAt(value);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y),
          value.abs() < (maxValue - minValue) * 0.001 ? zeroPaint : gridPaint);
      _drawText(canvas, value.toStringAsFixed(2), Offset(0, y - 7),
          textColor, 10, left - 7);
    }

    for (var i = 0; i < values.length; i++) {
      final point = Offset(xAt(i), yAt(values[i]));
      if (i > 0) {
        final previous = Offset(xAt(i - 1), yAt(values[i - 1]));
        canvas.drawLine(
          previous,
          point,
          Paint()
            ..color = values[i] >= 0 ? Colors.green : Colors.red
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
      } else if (values.length == 1) {
        canvas.drawCircle(
          point,
          4,
          Paint()..color = values[i] >= 0 ? Colors.green : Colors.red,
        );
      }
      if (values.length > 1) {
        canvas.drawCircle(
          point,
          2.5,
          Paint()..color = values[i] >= 0 ? Colors.green : Colors.red,
        );
      }
    }
  }

  void _drawText(Canvas canvas, String value, Offset offset, Color color,
      double fontSize, double maxWidth) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: color, fontSize: fontSize),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _PnlLinePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.timestamps != timestamps ||
      oldDelegate.axisStart != axisStart ||
      oldDelegate.axisEnd != axisEnd ||
      oldDelegate.textColor != textColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.zeroColor != zeroColor;
}
