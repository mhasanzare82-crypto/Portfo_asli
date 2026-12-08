import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lbank_gold/libraries/settings/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppSettingsRepository', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persists and reads typed settings', () async {
      final settings = await AppSettingsRepository.getInstance();

      await settings.setBool('background_enabled', true);
      await settings.setInt('refresh_interval', 60);
      await settings.setDouble('risk_limit', 2.5);
      await settings.setString('selected_market', 'XAUUSDT');

      expect(settings.getBool('background_enabled'), isTrue);
      expect(settings.getInt('refresh_interval'), 60);
      expect(settings.getDouble('risk_limit'), 2.5);
      expect(settings.getString('selected_market'), 'XAUUSDT');
    });

    test('removes a setting without affecting other values', () async {
      final settings = await AppSettingsRepository.getInstance();

      await settings.setString('theme', 'dark');
      await settings.setString('language', 'fa');
      await settings.remove('theme');

      expect(settings.getString('theme'), isNull);
      expect(settings.getString('language'), 'fa');
    });
  });
}
