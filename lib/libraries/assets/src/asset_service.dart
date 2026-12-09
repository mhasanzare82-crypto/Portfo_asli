import '../../../models/asset.dart';
import '../../../repositories/asset_repository.dart';

/// Application-facing asset domain operations.
///
/// Owns symbol normalization and asset lifecycle rules; the repository only
/// persists records and exposes the queries needed by these rules.
class AssetService {
  AssetService({AssetRepository? repository})
      : _repository = repository ?? AssetRepository();

  static final AssetService instance = AssetService();

  final AssetRepository _repository;

  Future<List<Asset>> getAllAssets({bool includeDisabled = true}) =>
      _repository.getAllAssets(includeDisabled: includeDisabled);

  Future<List<Asset>> getEnabledAssets() => _repository.getEnabledAssets();

  Future<Asset?> getAsset(String symbol) =>
      _repository.getAsset(_normalizeSymbol(symbol));

  Future<int> createAsset(Asset asset) async {
    final symbol = _normalizeSymbol(asset.assetSymbol);
    if (symbol.isEmpty) {
      throw Exception('Asset symbol cannot be empty.');
    }
    if (await _repository.getAsset(symbol) != null) {
      throw Exception('Asset already exists.');
    }

    return _repository.insertAssetRecord(
      asset.copyWith(
        assetSymbol: symbol,
        assetName: asset.assetName.trim(),
      ),
    );
  }

  Future<void> updateAsset(Asset asset) async {
    if (asset.assetId == null) {
      throw Exception('Asset ID is required.');
    }

    final symbol = _normalizeSymbol(asset.assetSymbol);
    if (symbol.isEmpty) {
      throw Exception('Asset symbol cannot be empty.');
    }

    await _repository.updateAssetRecord(
      asset.copyWith(
        assetSymbol: symbol,
        assetName: asset.assetName.trim(),
      ),
    );
  }

  Future<void> setAssetEnabled({
    required int assetId,
    required bool enabled,
  }) =>
      _repository.setAssetEnabled(assetId: assetId, enabled: enabled);

  Future<void> deleteAsset(int assetId) async {
    final asset = await _repository.getAssetById(assetId);
    if (asset == null) return;

    if (asset.assetSymbol == 'GOLDUSDT') {
      throw Exception('GOLDUSDT cannot be deleted.');
    }

    if (await _repository.hasTradesForAsset(asset.assetSymbol)) {
      throw Exception(
        'This asset has trades and cannot be deleted. Disable it instead.',
      );
    }

    await _repository.deleteAssetRecord(assetId);
  }

  Future<void> saveSymbolIfAbsent(String value) async {
    final symbol = _normalizeSymbol(value);
    if (symbol.isEmpty) return;
    await _repository.insertSymbolIfAbsent(symbol);
  }

  String _normalizeSymbol(String value) => value.trim().toUpperCase();
}
