import '../../../models/asset.dart';
import '../../../repositories/asset_repository.dart';

/// Application-facing asset management operations.
class AssetService {
  AssetService({AssetRepository? repository})
      : _repository = repository ?? AssetRepository();

  static final AssetService instance = AssetService();

  final AssetRepository _repository;

  Future<List<Asset>> getAllAssets({bool includeDisabled = true}) =>
      _repository.getAllAssets(includeDisabled: includeDisabled);

  Future<List<Asset>> getEnabledAssets() => _repository.getEnabledAssets();

  Future<Asset?> getAsset(String symbol) => _repository.getAsset(symbol);

  Future<int> createAsset(Asset asset) => _repository.createAsset(asset);

  Future<void> updateAsset(Asset asset) => _repository.updateAsset(asset);

  Future<void> setAssetEnabled({
    required int assetId,
    required bool enabled,
  }) =>
      _repository.setAssetEnabled(assetId: assetId, enabled: enabled);

  Future<void> deleteAsset(int assetId) => _repository.deleteAsset(assetId);

  Future<void> saveSymbolIfAbsent(String symbol) =>
      _repository.saveSymbolIfAbsent(symbol);
}
