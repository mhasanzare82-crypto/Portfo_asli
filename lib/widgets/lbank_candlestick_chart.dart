import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/lbank_kline_service.dart';

class LBankCandlestickChart extends StatefulWidget {
  const LBankCandlestickChart({
    super.key,
    required this.symbol,
  });

  final String symbol;

  @override
  State<LBankCandlestickChart> createState() =>
      _LBankCandlestickChartState();
}

class _LBankCandlestickChartState extends State<LBankCandlestickChart> {
  static const List<String> _intervals = [
    '1m',
    '5m',
    '15m',
    '1h',
    '4h',
    '1d',
  ];

  final LBankKlineService _service = LBankKlineService();
  StreamSubscription<List<LBankKline>>? _subscription;
  List<LBankKline> _candles = const [];
  String _interval = '1m';
  String? _error;
  bool _loading = true;
  int _visibleCount = 70;
  int _panOffset = 0;
  int _scaleStartCount = 70;
  Offset? _crosshair;
  double _chartWidth = 1;

  String get _symbol => widget.symbol.trim().toUpperCase().isEmpty
      ? 'GOLDUSDT'
      : widget.symbol.trim().toUpperCase();

  @override
  void initState() {
    super.initState();
    _subscription = _service.candlesStream.listen((candles) {
      if (!mounted) return;
      setState(() {
        _candles = candles;
        _loading = false;
        _error = null;
        if (_panOffset == 0) _crosshair = null;
      });
    });
    _load();
  }

  @override
  void didUpdateWidget(covariant LBankCandlestickChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol.trim().toUpperCase() != _symbol) {
      _panOffset = 0;
      _crosshair = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _candles = const [];
      _panOffset = 0;
      _crosshair = null;
    });
    try {
      await _service.connect(symbol: _symbol, interval: _interval);
      if (mounted && _candles.isEmpty) {
        setState(() => _loading = false);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _changeInterval(String value) async {
    if (_interval == value) return;
    setState(() {
      _interval = value;
      _visibleCount = 70;
      _panOffset = 0;
      _crosshair = null;
    });
    await _load();
  }

  void _onScaleStart(ScaleStartDetails details) {
    _scaleStartCount = _visibleCount;
    _crosshair = details.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (_candles.isEmpty) return;
    setState(() {
      if (details.pointerCount > 1) {
        _visibleCount = (_scaleStartCount / details.scale)
            .round()
            .clamp(25, 180)
            .toInt();
      } else {
        final shift = (-details.focalPointDelta.dx /
                math.max(1, _chartWidth) *
                _visibleCount)
            .round();
        _panOffset = (_panOffset + shift)
            .clamp(0, math.max(0, _candles.length - 25))
            .toInt();
      }
      _crosshair = details.localFocalPoint;
    });
  }

  void _resetView() {
    setState(() {
      _visibleCount = 70;
      _panOffset = 0;
      _crosshair = null;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.candlestick_chart, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'LBank Futures  •  $_symbol',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  _loading
                      ? Icons.sync
                      : (_error == null ? Icons.circle : Icons.error_outline),
                  size: 10,
                  color: _error == null
                      ? Colors.green
                      : theme.colorScheme.error,
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'بارگذاری مجدد',
                  visualDensity: VisualDensity.compact,
                  onPressed: _load,
                  icon: const Icon(Icons.refresh, size: 18),
                ),
              ],
            ),
            SizedBox(
              height: 34,
              child: Row(
                children: [
                  for (final interval in _intervals)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(5),
                          onTap: () => _changeInterval(interval),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _interval == interval
                                  ? theme.colorScheme.primary
                                      .withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              interval,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: _interval == interval
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: _interval == interval
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'بازنشانی بزرگ‌نمایی',
                    visualDensity: VisualDensity.compact,
                    onPressed: _resetView,
                    icon: const Icon(Icons.fit_screen, size: 17),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (_error != null && _candles.isEmpty)
              SizedBox(
                height: 230,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off, size: 28),
                        const SizedBox(height: 8),
                        Text(
                          'دریافت نمودار از LBank ناموفق بود.\n$_error',
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _load,
                          child: const Text('تلاش دوباره'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else if (_loading && _candles.isEmpty)
              const SizedBox(
                height: 230,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_candles.isEmpty)
              const SizedBox(
                height: 230,
                child: Center(
                  child: Text('هنوز کندلی برای این نماد دریافت نشده است.'),
                ),
              )
            else
              SizedBox(
                height: 250,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _chartWidth = constraints.maxWidth;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: _onScaleStart,
                      onScaleUpdate: _onScaleUpdate,
                      onScaleEnd: (_) => setState(() {}),
                      onTapUp: (details) => setState(
                        () => _crosshair = details.localPosition,
                      ),
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _LBankCandlePainter(
                          candles: _candles,
                          visibleCount: _visibleCount,
                          panOffset: _panOffset,
                          crosshair: _crosshair,
                          textColor: theme.colorScheme.onSurface,
                          gridColor: theme.dividerColor.withValues(alpha: 0.55),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (_error != null && _candles.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'اتصال زنده قطع شده؛ تلاش برای اتصال مجدد ادامه دارد.',
                  style: TextStyle(
                    fontSize: 9,
                    color: theme.colorScheme.error,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 3),
            Text(
              'منبع داده: API عمومی LBank  •  برای جابه‌جایی و زوم، نمودار را لمس و حرکت بده.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LBankCandlePainter extends CustomPainter {
  _LBankCandlePainter({
    required this.candles,
    required this.visibleCount,
    required this.panOffset,
    required this.crosshair,
    required this.textColor,
    required this.gridColor,
  });

  final List<LBankKline> candles;
  final int visibleCount;
  final int panOffset;
  final Offset? crosshair;
  final Color textColor;
  final Color gridColor;

  static const Color _up = Color(0xFF16A36A);
  static const Color _down = Color(0xFFE05260);

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.isEmpty || size.width <= 0 || size.height <= 0) return;

    const rightAxis = 66.0;
    const leftPad = 5.0;
    const topPad = 8.0;
    const bottomPad = 20.0;
    final plotWidth = size.width - rightAxis - leftPad;
    final plotHeight = size.height - topPad - bottomPad;
    final candleHeight = plotHeight * 0.77;
    final volumeTop = topPad + candleHeight + 10;
    final volumeHeight = plotHeight - candleHeight - 14;

    final end = math.max(0, candles.length - panOffset);
    final start = math.max(0, end - visibleCount);
    final visible = candles.sublist(start, end);
    if (visible.isEmpty) return;

    var minPrice = visible.map((c) => c.low).reduce(math.min);
    var maxPrice = visible.map((c) => c.high).reduce(math.max);
    if (maxPrice <= minPrice) {
      final delta = math.max(0.00000001, maxPrice.abs() * 0.002);
      minPrice -= delta;
      maxPrice += delta;
    }
    final padding = (maxPrice - minPrice) * 0.08;
    minPrice -= padding;
    maxPrice += padding;
    final priceRange = maxPrice - minPrice;
    final maxVolume = visible.map((c) => c.volume).reduce(math.max);
    final slot = plotWidth / visible.length;
    final bodyWidth = math.max(1.2, math.min(8.0, slot * 0.68));

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.7;
    final textStyle = TextStyle(color: textColor, fontSize: 9);
    final labelWidth = rightAxis - 5;

    double yFor(double price) =>
        topPad + (maxPrice - price) / priceRange * candleHeight;

    for (var i = 0; i <= 4; i++) {
      final y = topPad + candleHeight * i / 4;
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + plotWidth, y), gridPaint);
      final price = maxPrice - priceRange * i / 4;
      _drawText(
        canvas,
        _formatPrice(price),
        Offset(leftPad + plotWidth + 5, y - 6),
        textStyle,
        maxWidth: labelWidth,
      );
    }

    canvas.drawLine(
      Offset(leftPad, volumeTop),
      Offset(leftPad + plotWidth, volumeTop),
      gridPaint,
    );

    for (var i = 0; i < visible.length; i++) {
      final candle = visible[i];
      final x = leftPad + slot * (i + 0.5);
      final rising = candle.close >= candle.open;
      final color = rising ? _up : _down;
      final paint = Paint()
        ..color = color
        ..strokeWidth = math.max(1, bodyWidth * 0.22)
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(x, yFor(candle.high)),
        Offset(x, yFor(candle.low)),
        paint,
      );

      final openY = yFor(candle.open);
      final closeY = yFor(candle.close);
      final bodyTop = math.min(openY, closeY);
      final bodyBottom = math.max(openY, closeY);
      final bodyRect = Rect.fromLTRB(
        x - bodyWidth / 2,
        bodyTop,
        x + bodyWidth / 2,
        math.max(bodyTop + 1.2, bodyBottom),
      );
      canvas.drawRect(
        bodyRect,
        Paint()..color = color,
      );

      final volumeBarHeight = maxVolume <= 0
          ? 0.0
          : candle.volume / maxVolume * math.max(1.0, volumeHeight);
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyWidth / 2,
          volumeTop + volumeHeight - volumeBarHeight,
          x + bodyWidth / 2,
          volumeTop + volumeHeight,
        ),
        Paint()..color = color.withValues(alpha: 0.55),
      );
    }

    final firstTime = visible.first.time;
    final lastTime = visible.last.time;
    _drawText(
      canvas,
      _formatTime(firstTime),
      Offset(leftPad, size.height - bottomPad + 4),
      textStyle,
      maxWidth: plotWidth / 2,
    );
    _drawText(
      canvas,
      _formatTime(lastTime),
      Offset(leftPad + plotWidth / 2, size.height - bottomPad + 4),
      textStyle,
      maxWidth: plotWidth / 2,
    );

    if (crosshair != null &&
        crosshair!.dx >= leftPad &&
        crosshair!.dx <= leftPad + plotWidth &&
        crosshair!.dy >= topPad &&
        crosshair!.dy <= topPad + candleHeight) {
      final crossPaint = Paint()
        ..color = textColor.withValues(alpha: 0.65)
        ..strokeWidth = 0.7;
      canvas.drawLine(
        Offset(crosshair!.dx, topPad),
        Offset(crosshair!.dx, volumeTop + volumeHeight),
        crossPaint,
      );
      canvas.drawLine(
        Offset(leftPad, crosshair!.dy),
        Offset(leftPad + plotWidth, crosshair!.dy),
        crossPaint,
      );
      final index = ((crosshair!.dx - leftPad) / slot)
          .floor()
          .clamp(0, visible.length - 1)
          .toInt();
      final selected = visible[index];
      _drawText(
        canvas,
        _formatPrice(maxPrice -
            (crosshair!.dy - topPad) / candleHeight * priceRange),
        Offset(leftPad + plotWidth + 5, crosshair!.dy - 6),
        textStyle.copyWith(fontWeight: FontWeight.bold),
        maxWidth: labelWidth,
      );
      final info = 'O ${_formatPrice(selected.open)}  H ${_formatPrice(selected.high)}  L ${_formatPrice(selected.low)}  C ${_formatPrice(selected.close)}';
      _drawText(
        canvas,
        info,
        const Offset(4, 0),
        textStyle.copyWith(fontSize: 8, fontWeight: FontWeight.w600),
        maxWidth: plotWidth,
      );
    }
  }

  String _formatPrice(double value) {
    if (value.abs() >= 1000) return value.toStringAsFixed(2);
    if (value.abs() >= 1) return value.toStringAsFixed(4);
    return value.toStringAsPrecision(5);
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    return '${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  void _drawText(
    Canvas canvas,
    String value,
    Offset offset,
    TextStyle style, {
    required double maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(1.0, maxWidth));
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _LBankCandlePainter oldDelegate) => true;
}
