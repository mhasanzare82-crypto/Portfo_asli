import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تنظیم سراسری شیوه نمایش اعداد؛ مقدار عددی اصلی در محاسبات تغییر نمی‌کند.
class NumberFormatSettings {
  static const String _preferenceKey = 'use_persian_digits';
  static final ValueNotifier<bool> usePersianDigits =
      ValueNotifier<bool>(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    usePersianDigits.value = prefs.getBool(_preferenceKey) ?? false;
  }

  static Future<void> setPersianDigits(bool enabled) async {
    usePersianDigits.value = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_preferenceKey, enabled);
  }
}

String localizeDigits(String input) {
  if (!NumberFormatSettings.usePersianDigits.value) return input;
  const english = '0123456789';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  return input.split('').map((character) {
    final index = english.indexOf(character);
    return index < 0 ? character : persian[index];
  }).join();
}

String formatNumber(
  double value, {
  int decimals = 2,
  bool trimTrailingZeros = true,
}) {
  if (!value.isFinite) return '-';

  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final integerPart = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  String result = '${value < 0 ? '-' : ''}$integerPart';
  if (parts.length > 1) {
    var decimalPart = parts[1];
    if (trimTrailingZeros) {
      decimalPart = decimalPart.replaceFirst(RegExp(r'0+$'), '');
    }
    if (decimalPart.isNotEmpty) result = '$result.$decimalPart';
  }
  return localizeDigits(result);
}

String formatMoney(double value, {int decimals = 2}) =>
    formatNumber(value, decimals: decimals);

String formatPercent(double value, {int decimals = 2}) =>
    '${formatNumber(value, decimals: decimals)}%';

/// قالب‌بندی شمارنده‌ها با جداکننده هزارگان و شیوه ارقام انتخاب‌شده.
String formatInteger(int value) => formatNumber(value.toDouble(), decimals: 0);

/// فقط شکل ارقام را تغییر می‌دهد؛ برای تاریخ، ساعت و کدهایی که نباید گروه‌بندی شوند.
String formatDigits(String value) => localizeDigits(value);

/// Converts Persian/Arabic digits and separators into a form accepted by Dart parsers.
/// It does not change stored values; use only when parsing user-entered numeric text.
String normalizeNumberInput(String input) {
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const englishDigits = '0123456789';
  final output = StringBuffer();
  for (final character in input.split('')) {
    final persianIndex = persianDigits.indexOf(character);
    if (persianIndex >= 0) {
      output.write(englishDigits[persianIndex]);
      continue;
    }
    final arabicIndex = arabicDigits.indexOf(character);
    if (arabicIndex >= 0) {
      output.write(englishDigits[arabicIndex]);
      continue;
    }
    if (character == '٫') {
      output.write('.');
    } else if (character == '٬' || character == '،') {
      output.write(',');
    } else {
      output.write(character);
    }
  }
  return output.toString();
}
