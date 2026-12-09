import 'package:flutter_test/flutter_test.dart';
import 'package:lbank_gold/libraries/assets/assets.dart';

class _FakeAssetRepository extends AssetRepository {
  final Map<int, Asset> assets = {};
  final Set<String> symbolsWithTrades = {};
  int nextId = 1;
  Asset? insertedAsset;
  int? deletedAssetId;

  @override
  Future<Asset?> getAsset(String symbol) async {
    for (final asset in assets.values) {
      if (asset.assetSymbol == symbol) return asset;
    }
    return null;
  }

  @override
  Future<int> insertAssetRecord(Asset asset) async {
    insertedAsset = asset;
    final id = nextId++;
    assets[id] = asset.copyWith(assetId: id);
    return id;
  }

  @override
  Future<Asset?> getAssetById(int assetId) async => assets[assetId];

  @override
  Future<bool> hasTradesForAsset(String symbol) async =>
      symbolsWithTrades.contains(symbol);

  @override
  Future<void> deleteAssetRecord(int assetId) async {
    deletedAssetId = assetId;
    assets.remove(assetId);
  }
}

void main() {
  group('AssetService', () {
    test('normalizes symbols and trims names before persistence', () async {
      final repository = _FakeAssetRepository();
      final service = AssetService(repository: repository);

      await service.createAsset(
        Asset(
          assetSymbol: '  btcusdt ',
          assetName: ' Bitcoin ',
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      );

      expect(repository.insertedAsset?.assetSymbol, 'BTCUSDT');
      expect(repository.insertedAsset?.assetName, 'Bitcoin');
    });

    test('rejects an empty or duplicate symbol', () async {
      final repository = _FakeAssetRepository();
      final service = AssetService(repository: repository);

      await expectLater(
        service.createAsset(
          Asset(
            assetSymbol: '  ',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        ),
        throwsA(isA<Exception>()),
      );

      repository.assets[1] = Asset(
        assetId: 1,
        assetSymbol: 'BTCUSDT',
        createdAt: DateTime.utc(2026, 1, 1),
      );

      await expectLater(
        service.createAsset(
          Asset(
            assetSymbol: 'btcusdt',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('prevents deleting GOLDUSDT and assets used by trades', () async {
      final repository = _FakeAssetRepository();
      final service = AssetService(repository: repository);
      repository.assets[1] = Asset(
        assetId: 1,
        assetSymbol: 'GOLDUSDT',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      repository.assets[2] = Asset(
        assetId: 2,
        assetSymbol: 'BTCUSDT',
        createdAt: DateTime.utc(2026, 1, 1),
      );
      repository.symbolsWithTrades.add('BTCUSDT');

      await expectLater(service.deleteAsset(1), throwsA(isA<Exception>()));
      await expectLater(service.deleteAsset(2), throwsA(isA<Exception>()));
      expect(repository.deletedAssetId, isNull);
    });

    test('deletes an unreferenced asset through the repository', () async {
      final repository = _FakeAssetRepository();
      final service = AssetService(repository: repository);
      repository.assets[3] = Asset(
        assetId: 3,
        assetSymbol: 'ETHUSDT',
        createdAt: DateTime.utc(2026, 1, 1),
      );

      await service.deleteAsset(3);

      expect(repository.deletedAssetId, 3);
      expect(repository.assets.containsKey(3), isFalse);
    });
  });
}
