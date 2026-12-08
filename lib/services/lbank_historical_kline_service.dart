import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'lbank_kline_service.dart';

/// Read-only historical OHLCV retrieval for LBank linear futures.
/// Requests are split into <= 1000-candle windows and merged by timestamp.
class LBankHistoricalKlineService {
  static const String _endpoint =
      'https://openapi.lbank.com/api/v3/market/kline';
  static const int _maxCandlesPerRequest = 1000;
  static const int _maxRequestWindows = 250;

  final http.Client _client;

  LBankHistoricalKlineService({http.Client? client})
      : _client = client ?? http.Client();

  static int intervalMilliseconds(String interval) {
    switch (interval) {
      case '1m': return 60 * 1000;
      case '3m': return 3 * 60 * 1000;
      case '5m': return 5 * 60 * 1000;
      case '15m': return 15 * 60 * 1000;
      case '30m': return 30 * 60 * 1000;
      case '1h': return 60 * 60 * 1000;
      case '2h': return 2 * 60 * 60 * 1000;
      case '4h': return 4 * 60 * 60 * 1000;
      case '6h': return 6 * 60 * 60 * 1000;
      case '8h': return 8 * 60 * 60 * 1000;
      case '12h': return 12 * 60 * 60 * 1000;
      case '1d': return 24 * 60 * 60 * 1000;
      case '1w': return 7 * 24 * 60 * 60 * 1000;
      default:
        throw ArgumentError.value(interval, 'interval', 'بازه زمانی پشتیبانی نمی‌شود');
    }
  }

  Future<List<LBankKline>> fetchRange({
    required String symbol,
    required String interval,
    required DateTime start,
    required DateTime end,
  }) async {
    final normalizedSymbol = symbol.trim().toUpperCase();
    if (normalizedSymbol.isEmpty) throw ArgumentError('نماد دارایی خالی است.');

    final intervalMs = intervalMilliseconds(interval);
    final startMs = start.toUtc().millisecondsSinceEpoch;
    final endMs = end.toUtc().millisecondsSinceEpoch;
    if (startMs >= endMs) {
      throw ArgumentError('زمان پایان باید بعد از زمان شروع باشد.');
    }

    final estimatedCandles = ((endMs - startMs) / intervalMs).ceil() + 1;
    final estimatedWindows = (estimatedCandles / _maxCandlesPerRequest).ceil();
    if (estimatedWindows > _maxRequestWindows) {
      throw StateError('بازه انتخابی بیش از حد طولانی است. لطفاً بازه کوتاه‌تری انتخاب کن.');
    }

    final candlesByTime = <int, LBankKline>{};
    var cursor = startMs;
    var windows = 0;

    while (cursor <= endMs) {
      windows++;
      if (windows > _maxRequestWindows) {
        throw StateError('تعداد درخواست‌های تاریخچه از حد مجاز بیشتر شد.');
      }

      final windowEnd = math.min(
        endMs,
        cursor + intervalMs * (_maxCandlesPerRequest - 1),
      ).toInt();
      final requestTimestampNs =
          (DateTime.now().microsecondsSinceEpoch * 1000).toString();

      final response = await _client.post(
        Uri.parse(_endpoint),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'ex-timestamp': requestTimestampNs,
        },
        body: jsonEncode({
          'category': 'linear',
          'symbol': normalizedSymbol,
          'interval': interval,
          'startTime': cursor,
          'endTime': windowEnd,
          'limit': _maxCandlesPerRequest,
        }),
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode != 200) {
        throw HttpException(
          'LBank K-Line HTTP ${response.statusCode}: ${response.body}',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('پاسخ تاریخچه LBank معتبر نیست.');
      }

      final code = decoded['code']?.toString();
      if (code != null && code != '200' && code != '0') {
        throw FormatException(
          'LBank K-Line: ${decoded['message'] ?? decoded['msg'] ?? code}',
        );
      }

      final rawData = decoded['data'];
      final rawCandles = rawData is Map
          ? (rawData['list'] ?? rawData['data'] ?? rawData['rows'])
          : rawData;
      if (rawCandles is! List) {
        throw const FormatException('فهرست کندل‌ها در پاسخ LBank پیدا نشد.');
      }

      for (final raw in rawCandles) {
        try {
          final candle = _parseCandle(raw);
          final timestamp = candle.time.millisecondsSinceEpoch;
          if (timestamp >= startMs && timestamp <= endMs) {
            candlesByTime[timestamp] = candle;
          }
        } catch (_) {
          // Keep valid rows even if the response contains malformed entries.
        }
      }

      cursor = windowEnd + intervalMs;
    }

    final timestamps = candlesByTime.keys.toList()..sort();
    return timestamps
        .map((timestamp) => candlesByTime[timestamp]!)
        .toList(growable: false);
  }

  LBankKline _parseCandle(dynamic raw) {
    dynamic timestamp;
    dynamic open;
    dynamic high;
    dynamic low;
    dynamic close;
    dynamic volume;

    if (raw is Map) {
      timestamp = raw['timestamp'] ?? raw['time'] ?? raw['ts'] ?? raw['t'];
      open = raw['open'] ?? raw['o'];
      high = raw['high'] ?? raw['h'];
      low = raw['low'] ?? raw['l'];
      close = raw['close'] ?? raw['c'];
      volume = raw['qty'] ?? raw['volume'] ?? raw['vol'] ?? raw['v'] ?? 0;
    } else if (raw is List && raw.length >= 5) {
      timestamp = raw[0];
      open = raw[1];
      high = raw[2];
      low = raw[3];
      close = raw[4];
      volume = raw.length > 5 ? raw[5] : 0;
    } else {
      throw const FormatException('ساختار ردیف کندل نامعتبر است.');
    }

    if (timestamp == null) throw const FormatException('Timestamp missing');
    var milliseconds = int.parse(timestamp.toString());
    if (milliseconds.abs() < 1000000000000) milliseconds *= 1000;

    double number(dynamic value, String field) {
      final parsed = double.tryParse(value.toString());
      if (parsed == null || !parsed.isFinite) {
        throw FormatException('مقدار $field در کندل نامعتبر است.');
      }
      return parsed;
    }

    return LBankKline(
      time: DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true),
      open: number(open, 'open'),
      high: number(high, 'high'),
      low: number(low, 'low'),
      close: number(close, 'close'),
      volume: double.tryParse((volume ?? 0).toString()) ?? 0,
    );
  }

  void dispose() => _client.close();
}
