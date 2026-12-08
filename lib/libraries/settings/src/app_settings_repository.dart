import 'package:shared_preferences/shared_preferences.dart';

/// Central typed persistence gateway for lightweight application settings.
///
/// Existing preference keys are intentionally preserved so current user
/// configuration remains readable after this refactor.
class AppSettingsRepository {
  AppSettingsRepository._(this._preferences);

  final SharedPreferences _preferences;

  static Future<AppSettingsRepository> getInstance() async {
    final preferences = await SharedPreferences.getInstance();
    return AppSettingsRepository._(preferences);
  }

  int? getInt(String key) => _preferences.getInt(key);

  String? getString(String key) => _preferences.getString(key);

  bool? getBool(String key) => _preferences.getBool(key);

  double? getDouble(String key) => _preferences.getDouble(key);

  Future<bool> setInt(String key, int value) =>
      _preferences.setInt(key, value);

  Future<bool> setString(String key, String value) =>
      _preferences.setString(key, value);

  Future<bool> setBool(String key, bool value) =>
      _preferences.setBool(key, value);

  Future<bool> setDouble(String key, double value) =>
      _preferences.setDouble(key, value);

  Future<bool> remove(String key) => _preferences.remove(key);
}
