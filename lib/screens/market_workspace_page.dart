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
  final Set<String> _selectedSources = {'lbank_futures'};
  final Map<String, MarketPrice> _prices = {};
  final Map<String, String> _errors = {};
  bool _loading = false;
  Timer? _timer;
  int _generation = 0;
  int? _sortColumn = 0;
  bool _ascending = true;

  List<MarketPriceProvider> get _providers =>
      MarketDataRegistry.priceProviders;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _symbolController.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    final symbol = _symbolController.text.trim().toUpperCase();
    if (symbol.isEmpty || _selectedSources.isEmpty || _loading) return;
    final generation = ++_generation;
    final selected = _providers
        .where((provider) => _selectedSources.contains(provider.id))
        .toList(growable: false);
    setState(() {
      _loading = true;
      if (!silent) {
        _prices.clear();
        _errors.clear();
      }
    });

    await Future.wait(selected.map((provider) async {
      try {
        final price = await provider.fetchPrice(symbol);
        if (!mounted || generation != _generation) return;
        setState(() {
          _prices[provider.id] = price;
          _errors.remove(provider.id);
        });
      } catch (error) {
        if (!mounted || generation != _generation) return;
        setState(() {
          _prices.remove(provider.id);
          _errors[provider.id] = error.toString();
        });
      }
    }));

    if (mounted && generation == _generation) {
      setState(() => _loading = false);
    }
  }

  void _toggleSource(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedSources.add(id);
      } else {
        _selectedSources.remove(id);
        _prices.remove(id);
        _errors.remove(id);
      }
    });
    if (selected) _refresh();
  }

  String _sourceName(String id) => _providers
      .where((provider) => provider.id == id)
      .map((provider) => provider.displayName)
      .firstOrNull ?? id;

  List<MarketPrice> get _rows {
    final result = _selectedSources
        .map((id) => _prices[id])
        .whereType<MarketPrice>()
        .toList();
    result.sort((a, b) {
      int comparison;
      switch (_sortColumn) {
        case 1:
          comparison = _sourceName(a.source).compareTo(_sourceName(b.source));
          break;
        case 2:
          comparison = a.price.compareTo(b.price);
          break;
        case 3:
          comparison = (a.changePercent1h ?? double.negativeInfinity)
              .compareTo(b.changePercent1h ?? double.negativeInfinity);
          break;
        case 4:
          comparison = (a.changePercent4h ?? double.negativeInfinity)
              .compareTo(b.changePercent4h ?? double.negativeInfinity);
          break;
        case 5:
          comparison = (a.changePercent12h ?? double.negativeInfinity)
              .compareTo(b.changePercent12h ?? double.negativeInfinity);
          break;
        case 6:
          comparison = (a.changePercent24h ?? double.negativeInfinity)
              .compareTo(b.changePercent24h ?? double.negativeInfinity);
          break;
        default:
          comparison = a.symbol.compareTo(b.symbol);
      }
      return _ascending ? comparison : -comparison;
    });
    return result;
  }

  DataColumn _column(String label, int index, {bool numeric = false}) {
    return DataColumn(
      numeric: numeric,
      label: Text(label),
      onSort: (column, ascending) {
        setState(() {
          _sortColumn = column;
          _ascending = ascending;
        });
      },
    );
  }

  DataCell _changeCell(double? value, ThemeData theme) {
    if (value == null) return const DataCell(Text('—'));
    return DataCell(Text(
      '${value >= 0 ? '+' : ''}${value.toStringAsFixed(2)}%',
      style: TextStyle(
        color: value >= 0 ? Colors.green : theme.colorScheme.error,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = _rows;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('منابع قیمت',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Text('${_selectedSources.length} انتخاب‌شده',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _providers.map((provider) {
                    final selected = _selectedSources.contains(provider.id);
                    final failed = _errors.containsKey(provider.id);
                    final connected = _prices.containsKey(provider.id);
                    return FilterChip(
                      selected: selected,
                      showCheckmark: true,
                      avatar: Icon(
                        failed ? Icons.error_outline :
                        connected ? Icons.cloud_done_outlined : Icons.cloud_outlined,
                        size: 16,
                        color: failed ? theme.colorScheme.error :
                            connected ? Colors.green : null,
                      ),
                      label: Text(provider.displayName),
                      onSelected: (value) => _toggleSource(provider.id, value),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _symbolController,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'جست‌وجوی نماد؛ مانند BTCUSDT',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _refresh(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _refresh,
                  child: const Text('جست‌وجو'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('قیمت‌های بازار',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Text('${rows.length} نتیجه',
                        style: theme.textTheme.bodySmall),
                    IconButton(
                      tooltip: 'به‌روزرسانی',
                      onPressed: _loading ? null : _refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (_loading) const LinearProgressIndicator(),
                ..._errors.entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${_sourceName(entry.key)}: ${entry.value}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.colorScheme.error, fontSize: 11),
                  ),
                )),
                if (rows.isEmpty && !_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('نتیجه‌ای برای نمایش وجود ندارد.')),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      sortColumnIndex: _sortColumn,
                      sortAscending: _ascending,
                      columnSpacing: 18,
                      columns: [
                        _column('نام نماد', 0),
                        _column('صرافی', 1),
                        _column('قیمت', 2, numeric: true),
                        _column('۱ ساعت', 3, numeric: true),
                        _column('۴ ساعت', 4, numeric: true),
                        _column('۱۲ ساعت', 5, numeric: true),
                        _column('۲۴ ساعت', 6, numeric: true),
                      ],
                      rows: rows.map((price) => DataRow(cells: [
                        DataCell(Text(price.symbol)),
                        DataCell(Text(_sourceName(price.source))),
                        DataCell(Text(price.price.toString())),
                        _changeCell(price.changePercent1h, theme),
                        _changeCell(price.changePercent4h, theme),
                        _changeCell(price.changePercent12h, theme),
                        _changeCell(price.changePercent24h, theme),
                      ])).toList(),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  'درصدها فقط از داده واقعی هر منبع نمایش داده می‌شوند؛ بازه فاقد داده با خط تیره مشخص است.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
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
