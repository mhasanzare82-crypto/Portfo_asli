import 'package:shared_preferences/shared_preferences.dart';

import '../models/lbank_fibonacci_profile.dart';

/// Persists five independent Fibonacci profile slots across app restarts.
class LBankFibonacciProfileStore {
  static const String storageKey = 'lbank_fibonacci_profiles_v1';

  Future<List<LBankFibonacciProfile>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final source = preferences.getString(storageKey);
    if (source == null || source.isEmpty) {
      return LBankFibonacciProfilesCodec.defaults();
    }
    try {
      return LBankFibonacciProfilesCodec.decode(source);
    } on FormatException {
      return LBankFibonacciProfilesCodec.defaults();
    } on TypeError {
      return LBankFibonacciProfilesCodec.defaults();
    }
  }

  Future<bool> save(List<LBankFibonacciProfile> profiles) async {
    if (profiles.length != 5 ||
        profiles.map((profile) => profile.slot).toSet().length != 5 ||
        profiles.any((profile) => profile.slot < 1 || profile.slot > 5)) {
      throw ArgumentError('Exactly five unique Fibonacci profiles (1–5) are required.');
    }
    final normalized = [...profiles]..sort((a, b) => a.slot.compareTo(b.slot));
    return (await SharedPreferences.getInstance()).setString(
      storageKey,
      LBankFibonacciProfilesCodec.encode(normalized),
    );
  }
}
