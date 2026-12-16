import 'dart:async';

import 'package:flutter/material.dart';

import '../core/market_data/market_data_models.dart';
import '../core/market_data/market_data_registry.dart';
import '../core/market_data/market_data_provider.dart';
import '../widgets/lbank_candlestick_chart.dart';

/// Market workspace shown inside Market > Market.
class MarketWorkspacePage extends StatelessWidget {
  const MarketWorkspacePage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: const TabBar(
              tabs: [
                Tab(text: 'قیمت‌ها', icon: Icon(Icons.price_change_outlined)),
                Tab(text: 'نمودار', icon: Icon(Icons.show_chart)),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [_MarketPricesTab(), _MarketChartTab()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketPricesTab extends StatefulWidget {
  const _MarketPricesTab();

  @override
  State<_MarketPricesTab> createState() => _MarketPricesTabState();
}

class _MarketPricesTabState extends State<_MarketPricesTab> {
  final TextEditingController _symbolController =
      TextEditingController(text: 'BTCUSDT');
  String _sourceId = 'lbank_futures';
  MarketPrice? _price;
  String? _error;
  bool _loading = false;
  Timer? _timer;
  int _requestGeneration = 0;

  MarketPriceProvider get _provider =>
      MarketDataRegistry.priceById(_sourceId)!;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _symbolController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final symbol = _symbolController.text.trim().toUpperCase();
    if (symbol.isEmpty || _loading) return;
    final generation = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _provider.fetchPrice(symbol);
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _price = result);
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted && generation == _requestGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _symbolController,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'نماد بازار',
            hintText: 'BTCUSDT',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              tooltip: 'اعمال نماد',
              onPressed: _refresh,
              icon: const Icon(Icons.check),
            ),
          ),
          onSubmitted: (_) => _refresh(),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _sourceId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'منبع دریافت قیمت',
            border: OutlineInputBorder(),
          ),
          items: MarketDataRegistry.priceProviders
              .map((provider) => DropdownMenuItem(
                    value: provider.id,
                    child: Text(provider.displayName),
                  ))
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _sourceId = value;
              _price = null;
              _error = null;
              _requestGeneration++;
              _loading = false;
            });
            _refresh();
          },
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('قیمت لحظه‌ای',
                          style: theme.textTheme.titleMedium),
                    ),
                    IconButton(
                      tooltip: 'به‌روزرسانی',
                      onPressed: _loading ? null : _refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loading && _price == null)
                  const LinearProgressIndicator()
                else if (_error != null && _price == null)
                  Text(_error!,
                      style: TextStyle(color: theme.colorScheme.error))
                else
                  Text(
                    _price == null ? '—' : _price!.price.toString(),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                if (_price != null) ...[
                  const SizedBox(height: 8),
                  Text('نماد: ' + _price!.symbol),
                  Text('منبع: ' + _provider.displayName),
                  Text('نوع بازار: ' + _price!.marketType),
                  Text('آخرین دریافت: ' +
                      _price!.timestamp.toLocal().toString(),
                      style: theme.textTheme.bodySmall),
                ],
                if (_error != null && _price != null) ...[
                  const SizedBox(height: 8),
                  Text('خطای دریافت جدید: ' + _error!,
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'قیمت‌ها از منبع انتخاب‌شده دریافت می‌شوند. انتخاب منبع قیمت مستقل از منبع نمودار است.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _MarketChartTab extends StatefulWidget {
  const _MarketChartTab();

  @override
  State<_MarketChartTab> createState() => _MarketChartTabState();
}

class _MarketChartTabState extends State<_MarketChartTab> {
  final TextEditingController _symbolController =
      TextEditingController(text: 'BTCUSDT');
  String _activeSymbol = 'BTCUSDT';

  @override
  void dispose() {
    _symbolController.dispose();
    super.dispose();
  }

  void _applySymbol() {
    final symbol = _symbolController.text.trim().toUpperCase();
    if (symbol.isEmpty || symbol == _activeSymbol) return;
    setState(() => _activeSymbol = symbol);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _symbolController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'نماد نمودار',
                    hintText: 'BTCUSDT',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _applySymbol(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'نمایش نمودار',
                onPressed: _applySymbol,
                icon: const Icon(Icons.check),
              ),
            ],
          ),
        ),
        Expanded(
          child: LBankCandlestickChart(
            key: ValueKey(_activeSymbol),
            symbol: _activeSymbol,
            expanded: true,
          ),
        ),
      ],
    );
  }
}
