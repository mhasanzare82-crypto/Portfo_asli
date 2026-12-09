import '../database/app_database.dart';
import '../models/asset.dart';

/// Persistence adapter for asset records.
///
/// Domain validation and lifecycle rules belong to AssetService. The public
/// legacy methods remain available for compatibility with older call sites.
class AssetRepository {
  AssetRepository({
    AppDatabase? database,
  }) : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<List<Asset>> getAllAssets({
    bool includeDisabled = true,
  }) async {
    final db = await _database.database;

    final rows = await db.query(
      'assets',
      where: includeDisabled ? null : 'asset_enabled = ?',
      whereArgs: includeDisabled ? null : [1],
      orderBy: 'asset_symbol ASC',
    );

    return rows.map((row) => Asset.fromMap(row)).toList();
  }

  Future<List<Asset>> getEnabledAssets() =>
      getAllAssets(includeDisabled: false);

  Future<Asset?> getAsset(String symbol) async {
    final db = await _database.database;
    final rows = await db.query(
      'assets',
      where: 'asset_symbol = ?',
      whereArgs: [symbol.toUpperCase()],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return Asset.fromMap(rows.first);
  }

  Future<Asset?> getAssetById(int assetId) async {
    final db = await _database.database;
    final rows = await db.query(
      'assets',
      where: 'asset_id = ?',
      whereArgs: [assetId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Asset.fromMap(rows.first);
  }

  /// Low-level insert used by the domain service after validation.
  Future<int> insertAssetRecord(Asset asset) async {
    final db = await _database.database;
    return db.insert('assets', {
      'asset_symbol': asset.assetSymbol,
      'asset_name': asset.assetName,
      'asset_enabled': asset.assetEnabled ? 1 : 0,
      'created_at': asset.createdAt.toIso8601String(),
    });
  }

  /// Legacy compatibility method. New application code should use AssetService.
  Future<int> createAsset(Asset asset) async {
    final symbol = asset.assetSymbol.trim().toUpperCase();
    if (symbol.isEmpty) {
      throw Exception('Asset symbol cannot be empty.');
    }
    if (await getAsset(symbol) != null) {
      throw Exception('Asset already exists.');
    }
    return insertAssetRecord(asset.copyWith(
      assetSymbol: symbol,
      assetName: asset.assetName.trim(),
    ));
  }

  /// Persists a symbol discovered from a trade, without duplicating it.
  Future<void> insertSymbolIfAbsent(String symbol) async {
    final db = await _database.database;
    await db.rawInsert(
      '''
      INSERT OR IGNORE INTO assets (
        asset_symbol,
        asset_name,
        asset_enabled,
        created_at
      ) VALUES (?, ?, 1, ?)
      ''',
      [symbol, symbol, DateTime.now().toIso8601String()],
    );
  }

  /// Legacy compatibility method. New application code should use AssetService.
  Future<void> saveSymbolIfAbsent(String value) async {
    final symbol = value.trim().toUpperCase();
    if (symbol.isEmpty) return;
    await insertSymbolIfAbsent(symbol);
  }

  /// Low-level update used by the domain service after validation.
  Future<void> updateAssetRecord(Asset asset) async {
    final db = await _database.database;
    await db.update(
      'assets',
      {
        'asset_symbol': asset.assetSymbol,
        'asset_name': asset.assetName,
        'asset_enabled': asset.assetEnabled ? 1 : 0,
      },
      where: 'asset_id = ?',
      whereArgs: [asset.assetId],
    );
  }

  /// Legacy compatibility method. New application code should use AssetService.
  Future<void> updateAsset(Asset asset) async {
    if (asset.assetId == null) {
      throw Exception('Asset ID is required.');
    }
    final symbol = asset.assetSymbol.trim().toUpperCase();
    if (symbol.isEmpty) {
      throw Exception('Asset symbol cannot be empty.');
    }
    await updateAssetRecord(asset.copyWith(
      assetSymbol: symbol,
      assetName: asset.assetName.trim(),
    ));
  }

  Future<void> setAssetEnabled({
    required int assetId,
    required bool enabled,
  }) async {
    final db = await _database.database;
    await db.update(
      'assets',
      {'asset_enabled': enabled ? 1 : 0},
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  Future<bool> hasTradesForAsset(String symbol) async {
    final db = await _database.database;
    final rows = await db.query(
      'trades',
      columns: ['trade_id'],
      where: 'asset_symbol = ?',
      whereArgs: [symbol],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Low-level delete used by the domain service after lifecycle checks.
  Future<void> deleteAssetRecord(int assetId) async {
    final db = await _database.database;
    await db.delete(
      'assets',
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  /// Legacy compatibility method. New application code should use AssetService.
  Future<void> deleteAsset(int assetId) async {
    final asset = await getAssetById(assetId);
    if (asset == null) return;
    if (asset.assetSymbol == 'GOLDUSDT') {
      throw Exception('GOLDUSDT cannot be deleted.');
    }
    if (await hasTradesForAsset(asset.assetSymbol)) {
      throw Exception(
        'This asset has trades and cannot be deleted. Disable it instead.',
      );
    }
    await deleteAssetRecord(assetId);
  }
}
