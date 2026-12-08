import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/lbank_historical_kline_service.dart';
import '../services/lbank_kline_service.dart';

/// User-selected historical time range with candle or close-price line view.
class LBankHistoricalRangeChart extends StatefulWidget {
  const LBankHistoricalRangeChart({super.key, required this.symbol});
  final String symbol;

  @override
  State<LBankHistoricalRangeChart> createState() =>
      _LBankHistoricalRangeChartState();
}

class _LBankHistoricalRangeChartState extends State<LBankHistoricalRangeChart> {
  final LBankHistoricalKlineService _service = LBankHistoricalKlineService();
  late DateTime _start;
  late DateTime _end;
  String _interval = '1m';
  bool _lineMode = false;
  bool _loading = false;
  String? _error;
  List<LBankKline> _candles = const [];

  static const List<String> _intervals = ['1m', '5m', '15m', '1h', '4h', '1d'];

  @override
  void initState() {
    super.initState();
    _end = DateTime.now();
    _start = _end.subtract(const Duration(hours: 22));
  }

  @override
  void didUpdateWidget(covariant LBankHistoricalRangeChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol.trim().toUpperCase() !=
        widget.symbol.trim().toUpperCase()) {
      _candles = const [];
      _error = null;
    }
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime initial) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2019),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
  }

  Future<void> _chooseDate({required bool start}) async {
    final current = start ? _start : _end;
    final selected = await _pickDate(current);
    if (selected == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        selected.year, selected.month, selected.day,
        current.hour, current.minute,
      );
      if (start) {
        _start = updated;
      } else {
        _end = updated;
      }
    });
  }

  Future<void> _chooseTime({required bool start}) async {
    final current = start ? _start : _end;
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (selected == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        current.year, current.month, current.day,
        selected.hour, selected.minute,
      );
      if (start) {
        _start = updated;
      } else {
        _end = updated;
      }
    });
  }

  String _two(int value) => value.toString().padLeft(2, '0');
  String _dateText(DateTime value) =>
      '${value.year}/${_two(value.month)}/${_two(value.day)}';
  String _timeText(DateTime value) =>
      '${_two(value.hour)}:${_two(value.minute)}';

  Future<void> _submit() async {
    if (!_start.isBefore(_end)) {
      setState(() => _error = 'زمان پایان باید بعد از زمان شروع باشد.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _candles = const [];
    });
    try {
      final result = await _service.fetchRange(
        symbol: widget.symbol,
        interval: _interval,
        start: _start,
        end: _end,
      );
      if (!mounted) return;
      setState(() {
        _candles = result;
        _loading = false;
        if (result.isEmpty) {
          _error = 'برای این نماد و بازه زمانی، کندلی از LBank دریافت نشد.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Widget _dateTimeButton({
    required String label,
    required DateTime value,
    required VoidCallback onDate,
    required VoidCallback onTime,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10)),
        const SizedBox(height: 3),
        Wrap(
          spacing: 4,
          runSpacing: 2,
          children: [
            OutlinedButton(
              onPressed: onDate,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(_dateText(value), style: const TextStyle(fontSize: 10)),
            ),
            OutlinedButton(
              onPressed: onTime,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(_timeText(value), style: const TextStyle(fontSize: 10)),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      leading: const Icon(Icons.manage_search, size: 19),
      title: const Text(
        'دریافت تاریخچه قیمت از LBank',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      subtitle: const Text(
        'انتخاب بازه دلخواه و نمایش کندل یا نمودار خطی',
        style: TextStyle(fontSize: 9),
      ),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _dateTimeButton(
              label: 'از تاریخ و ساعت',
              value: _start,
              onDate: () => _chooseDate(start: true),
              onTime: () => _chooseTime(start: true),
            ),
            _dateTimeButton(
              label: 'تا تاریخ و ساعت',
              value: _end,
              onDate: () => _chooseDate(start: false),
              onTime: () => _chooseTime(start: false),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('تایم‌فریم', style: TextStyle(fontSize: 10)),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _interval,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: _intervals.map((value) => DropdownMenuItem(
                value: value,
                child: Text(value, style: const TextStyle(fontSize: 11)),
              )).toList(growable: false),
              onChanged: _loading ? null : (value) {
                if (value != null) setState(() => _interval = value);
              },
            ),
            const Spacer(),
            ChoiceChip(
              label: const Text('کندلی', style: TextStyle(fontSize: 10)),
              selected: !_lineMode,
              visualDensity: VisualDensity.compact,
              onSelected: _loading ? null : (_) => setState(() => _lineMode = false),
            ),
            const SizedBox(width: 5),
            ChoiceChip(
              label: const Text('خطی', style: TextStyle(fontSize: 10)),
              selected: _lineMode,
              visualDensity: VisualDensity.compact,
              onSelected: _loading ? null : (_) => setState(() => _lineMode = true),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: _loading
                ? const SizedBox(
                    width: 14, height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send, size: 15),
            label: Text(_loading ? 'در حال دریافت...' : 'ارسال'),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 10),
            ),
          ),
        if (_candles.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text('${_candles.length} کندل',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(
                '${_dateText(_candles.first.time.toLocal())} ${_timeText(_candles.first.time.toLocal())}'
                '  تا  '
                '${_dateText(_candles.last.time.toLocal())} ${_timeText(_candles.last.time.toLocal())}',
                style: const TextStyle(fontSize: 9),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 220,
            width: double.infinity,
            child: CustomPaint(
              painter: _HistoricalRangePainter(
                candles: _candles,
                lineMode: _lineMode,
                textColor: theme.colorScheme.onSurface,
                gridColor: theme.dividerColor.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _HistoricalRangePainter extends CustomPainter {
  const _HistoricalRangePainter({
    required this.candles,
    required this.lineMode,
    required this.textColor,
    required this.gridColor,
  });

  final List<LBankKline> candles;
  final bool lineMode;
  final Color textColor;
  final Color gridColor;

  static const Color _up = Color(0xFF16A36A);
  static const Color _down = Color(0xFFE05260);

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty || size.width <= 0 || size.height <= 0) return;
    const left = 8.0;
    const right = 62.0;
    const top = 8.0;
    const bottom = 22.0;
    final plotWidth = size.width - left - right;
    final plotHeight = size.height - top - bottom;
    if (plotWidth <= 0 || plotHeight <= 0) return;

    double minPrice = candles
        .map((c) => lineMode ? c.close : c.low)
        .reduce((a, b) => a < b ? a : b);
    double maxPrice = candles
        .map((c) => lineMode ? c.close : c.high)
        .reduce((a, b) => a > b ? a : b);
    if (maxPrice <= minPrice) {
      final extra = math.max(0.00000001, maxPrice.abs() * 0.002).toDouble();
      minPrice -= extra;
      maxPrice += extra;
    }
    final padding = (maxPrice - minPrice) * 0.08;
    minPrice -= padding;
    maxPrice += padding;
    final range = maxPrice - minPrice;
    double yFor(double price) => top + (maxPrice - price) / range * plotHeight;
    double xFor(int index) => left + (index + 0.5) / candles.length * plotWidth;

    final grid = Paint()..color = gridColor..strokeWidth = 0.7;
    final labelStyle = TextStyle(color: textColor, fontSize: 8);
    for (var i = 0; i <= 4; i++) {
      final y = top + plotHeight * i / 4;
      canvas.drawLine(Offset(left, y), Offset(left + plotWidth, y), grid);
      final price = maxPrice - range * i / 4;
      _drawLabel(
        canvas,
        price.toStringAsPrecision(price.abs() >= 100 ? 7 : 6),
        Offset(left + plotWidth + 4, y - 5),
        labelStyle,
        right - 4,
      );
    }

    if (lineMode) {
      final path = Path();
      for (var i = 0; i < candles.length; i++) {
        final point = Offset(xFor(i), yFor(candles[i].close));
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF42A5F5)
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke,
      );
    } else {
      final slot = plotWidth / candles.length;
      final bodyWidth = math.max(1.0, math.min(7.0, slot * 0.62)).toDouble();
      for (var i = 0; i < candles.length; i++) {
        final candle = candles[i];
        final color = candle.close >= candle.open ? _up : _down;
        final x = xFor(i);
        canvas.drawLine(
          Offset(x, yFor(candle.high)),
          Offset(x, yFor(candle.low)),
          Paint()..color = color..strokeWidth = math.max(1.0, bodyWidth * 0.22).toDouble(), 
        );
        final openY = yFor(candle.open);
        final closeY = yFor(candle.close);
        final bodyTop = math.min(openY, closeY).toDouble();
        final bodyBottom = math.max(openY, closeY).toDouble();
        canvas.drawRect(
          Rect.fromLTRB(
            x - bodyWidth / 2,
            bodyTop,
            x + bodyWidth / 2,
            math.max(bodyTop + 1.2, bodyBottom).toDouble(), 
          ),
          Paint()..color = color,
        );
      }
    }

    final first = candles.first.time.toLocal();
    final last = candles.last.time.toLocal();
    _drawLabel(
      canvas,
      '${first.month}/${first.day} ${first.hour.toString().padLeft(2, '0')}:${first.minute.toString().padLeft(2, '0')}',
      Offset(left, size.height - 14),
      labelStyle,
      plotWidth / 2,
    );
    _drawLabel(
      canvas,
      '${last.month}/${last.day} ${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}',
      Offset(left + plotWidth / 2, size.height - 14),
      labelStyle,
      plotWidth / 2,
    );
  }

  void _drawLabel(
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
    )..layout(maxWidth: math.max(1.0, maxWidth).toDouble());
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _HistoricalRangePainter oldDelegate) =>
      oldDelegate.candles != candles ||
      oldDelegate.lineMode != lineMode ||
      oldDelegate.textColor != textColor ||
      oldDelegate.gridColor != gridColor;
}
