import '../../../database/app_database.dart';
import '../../../repositories/account_repository.dart';

/// Application-facing account operations. The settings table is authoritative
/// for initial capital; account_info remains the source for target amounts.
class AccountService {
  AccountService({AccountRepository? repository, AppDatabase? database})
      : _repository = repository ?? AccountRepository(),
        _database = database ?? AppDatabase.instance;

  static final AccountService instance = AccountService();

  final AccountRepository _repository;
  final AppDatabase _database;

  Future<Map<String, dynamic>> getAccountSummary() async {
    await synchronizeInitialCapital();
    return _repository.getAccountSummary();
  }

  Future<void> synchronizeInitialCapital() async {
    final initialCapital = await _database.getInitialBalance();
    await _repository.synchronizeInitialCapital(initialCapital);
  }

  Future<void> saveAccountSettings({
    required double initialBalance,
    required double dailyTargetAmount,
    required double weeklyTargetAmount,
    required double monthlyTargetAmount,
  }) async {
    await _database.setInitialBalance(initialBalance);
    await _repository.saveAccountSettings(
      initialBalance: initialBalance,
      dailyTargetAmount: dailyTargetAmount,
      weeklyTargetAmount: weeklyTargetAmount,
      monthlyTargetAmount: monthlyTargetAmount,
    );
  }
}
