import 'dart:async';

import 'package:flutter/material.dart';

import '../core/market_data/market_data_models.dart';
import '../core/market_data/market_data_provider.dart';
import '../core/market_data/market_data_registry.dart';

class TerminalPage extends StatefulWidget {
  const TerminalPage({super.key});

  @override
  State<TerminalPage> createState() => _TerminalPageState();
}

class _TerminalPageState extends State<TerminalPage> {
  final TextEditingController _searchController =
      TextEditingController(text: 'BTCUSDT');

  static const List<String> _intervals = [
    '1m', '5m', '15m', '30m', '1h', '4h', '1d',
  ];

  final Set<String> _selectedSources = {'lbank_futures'};
  String _candleSource = 'lbank_futures';
  String _interval = '1m';

  final Map<String, MarketPrice> _prices = {};
  final Map<String, String> _sourceErrors = {};
  List<MarketCandle> _candles = const [];

  bool _loadingPrices = false;
  bool _loadingCandles = false;
  String? _candleError;

  int? _sortColumnIndex = 0;
  bool _sortAscending = true;
  Timer? _refreshTimer;
  int _priceRequestGeneration = 0;
  int _candleRequestGeneration = 0;

  List<MarketPriceProvider> get _priceProviders =>
      MarketDataRegistry.priceProviders;

  List<MarketCandleProvider> get _candleProviders =>
      MarketDataRegistry.candleProviders;

  String get _symbol => _searchController.text.trim().toUpperCase();

  @override
  void initState() {
    super.initState();
    _loadCandles();
    _searchPrices();
    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && _selectedSources.isNotEmpty && _symbol.isNotEmpty) {
        _searchPrices(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchPrices({bool silent = false}) async {
    if (_symbol.isEmpty || _selectedSources.isEmpty || _loadingPrices) return;

    final generation = ++_priceRequestGeneration;
    final symbol = _symbol;
    final selected = _priceProviders
        .where((provider) => _selectedSources.contains(provider.id))
        .toList(growable: false);

    if (mounted) {
      setState(() {
        _loadingPrices = true;
        if (!silent) {
          _prices.clear();
          _sourceErrors.clear();
        }
      });
    }

    await Future.wait(selected.map((provider) async {
      try {
        final price = await provider.fetchPrice(symbol);
        if (!mounted || generation != _priceRequestGeneration) return;
        setState(() {
          _prices[provider.id] = price;
          _sourceErrors.remove(provider.id);
        });
      } catch (error) {
        if (!mounted || generation != _priceRequestGeneration) return;
        setState(() {
          _prices.remove(provider.id);
          _sourceErrors[provider.id] = error.toString();
        });
      }
    }));

    if (mounted && generation == _priceRequestGeneration) {
      setState(() => _loadingPrices = false);
    }
  }

  Future<void> _loadCandles() async {
    if (_symbol.isEmpty) return;
    final provider = MarketDataRegistry.candleById(_candleSource);
    if (provider == null) {
      setState(() {
        _candles = const [];
        _candleError = 'این منبع قابلیت دریافت کندل ندارد.';
      });
      return;
    }

    final generation = ++_candleRequestGeneration;
    setState(() {
      _loadingCandles = true;
      _candleError = null;
    });

    try {
      final result = await provider.fetchCandles(
        symbol: _symbol,
        interval: _interval,
      );
      if (!mounted || generation != _candleRequestGeneration) return;
      setState(() => _candles = result);
    } catch (error) {
      if (!mounted || generation != _candleRequestGeneration) return;
      setState(() {
        _candles = const [];
        _candleError = error.toString();
      });
    } finally {
      if (mounted && generation == _candleRequestGeneration) {
        setState(() => _loadingCandles = false);
      }
    }
  }

  void _toggleSource(String id, bool enabled) {
    setState(() {
      if (enabled) {
        _selectedSources.add(id);
      } else {
        _selectedSources.remove(id);
        _prices.remove(id);
        _sourceErrors.remove(id);
      }
    });
    if (enabled) _searchPrices();
  }

  void _sort<T extends Comparable<dynamic>>(
    int columnIndex,
    T Function(MarketPrice price) valueOf,
  ) {
    setState(() {
      if (_sortColumnIndex == columnIndex) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumnIndex = columnIndex;
        _sortAscending = true;
      }
      final rows = _sortedPrices;
      rows.sort((a, b) {
        final comparison = valueOf(a).compareTo(valueOf(b));
        return _sortAscending ? comparison : -comparison;
      });
      _sortedPrices = rows;
    });
  }

  List<MarketPrice> _sortedPrices = [];

  List<MarketPrice> get _visiblePrices {
    final values = _selectedSources
        .map((id) => _prices[id])
        .whereType<MarketPrice>()
        .toList(growable: true);
    if (_sortColumnIndex == null) return values;
    values.sort((a, b) {
      int result;
      switch (_sortColumnIndex) {
        case 1:
          result = a.source.compareTo(b.source);
          break;
        case 2:
          result = a.price.compareTo(b.price);
          break;
        case 3:
          result = (a.changePercent1h ?? double.negativeInfinity)
              .compareTo(b.changePercent1h ?? double.negativeInfinity);
          break;
        case 4:
          result = (a.changePercent4h ?? double.negativeInfinity)
              .compareTo(b.changePercent4h ?? double.negativeInfinity);
          break;
        case 5:
          result = (a.changePercent12h ?? double.negativeInfinity)
              .compareTo(b.changePercent12h ?? double.negativeInfinity);
          break;
        case 6:
          result = (a.changePercent24h ?? double.negativeInfinity)
              .compareTo(b.changePercent24h ?? double.negativeInfinity);
          break;
        default:
          result = a.symbol.compareTo(b.symbol);
      }
      return _sortAscending ? result : -result;
    });
    return values;
  }

  String _sourceName(String id) {
    for (final provider in _priceProviders) {
      if (provider.id == id) return provider.displayName;
    }
    return id;
  }

  Widget _sectionHeader(String title, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildCandleBox(ThemeData theme) {
    final provider = MarketDataRegistry.candleById(_candleSource);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'کندل‌ها',
              trailing: Text(
                provider?.displayName ?? 'منبع انتخاب نشده',
                style: theme.textTheme.labelSmall,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    value: _candleSource,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'منبع کندل',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _candleProviders.map((item) {
                      return DropdownMenuItem(
                        value: item.id,
                        child: Text(item.displayName,
                            overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _candleSource = value);
                      _loadCandles();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    value: _interval,
                    decoration: const InputDecoration(
                      labelText: 'بازه',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _intervals.map((value) {
                      return DropdownMenuItem(
                        value: value,
                        child: Text(value),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _interval = value);
                      _loadCandles();
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'به‌روزرسانی کندل‌ها',
                  onPressed: _loadingCandles ? null : _loadCandles,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingCandles && _candles.isEmpty)
              const LinearProgressIndicator()
            else if (_candleError != null)
              Text(
                _candleError!,
                style: TextStyle(color: theme.colorScheme.error),
              )
            else if (_candles.isEmpty)
              const Text('برای نمایش کندل‌ها نماد را جست‌وجو کن.')
            else
              SizedBox(
                height: 128,
                child: ListView.separated(
                  itemCount: _candles.length > 12 ? 12 : _candles.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final candle = _candles[_candles.length - 1 - index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              candle.time.toLocal().toString().substring(0, 16),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          Expanded(child: Text('O  ${candle.open}')),
                          Expanded(child: Text('H  ${candle.high}')),
                          Expanded(child: Text('L  ${candle.low}')),
                          Expanded(child: Text('C  ${candle.close}')),
                        ],
                      ),
                    );
                  },
                ),
              ),
            if (_loadingCandles && _candles.isNotEmpty)
              const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceSelector(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'منابع قیمت',
              trailing: Text(
                '${_selectedSources.length} انتخاب‌شده',
                style: theme.textTheme.labelSmall,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 0,
              children: _priceProviders.map((provider) {
                final selected = _selectedSources.contains(provider.id);
                final hasError = _sourceErrors.containsKey(provider.id);
                final connected = _prices.containsKey(provider.id);
                return FilterChip(
                  selected: selected,
                  showCheckmark: true,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        hasError
                            ? Icons.error_outline
                            : connected
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_outlined,
                        size: 15,
                        color: hasError
                            ? theme.colorScheme.error
                            : connected
                                ? Colors.green
                                : null,
                      ),
                      const SizedBox(width: 5),
                      Text(provider.displayName),
                    ],
                  ),
                  onSelected: (value) => _toggleSource(provider.id, value),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'جست‌وجوی نماد؛ مانند BTCUSDT',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (_) {
                  _loadCandles();
                  _searchPrices();
                },
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _loadingPrices
                  ? null
                  : () {
                      _loadCandles();
                      _searchPrices();
                    },
              child: const Text('جست‌وجو'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceTable(ThemeData theme) {
    final rows = _visiblePrices;
    final errors = _selectedSources
        .where((id) => _sourceErrors.containsKey(id))
        .toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              'نتایج بازار',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_loadingPrices)
                    const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  const SizedBox(width: 7),
                  Text('${rows.length} نتیجه',
                      style: theme.textTheme.labelSmall),
                  IconButton(
                    tooltip: 'مرتب‌سازی مجدد / تازه‌سازی',
                    onPressed: _loadingPrices ? null : _searchPrices,
                    icon: const Icon(Icons.refresh, size: 19),
                  ),
                ],
              ),
            ),
            if (errors.isNotEmpty) ...[
              const SizedBox(height: 6),
              ...errors.map((id) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '${_sourceName(id)}: ${_sourceErrors[id]}',
                      style: TextStyle(
                        color: theme.colorScheme.error,
                        fontSize: 11,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  )),
            ],
            const SizedBox(height: 8),
            if (rows.isEmpty && !_loadingPrices)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('نتیجه‌ای برای نمایش وجود ندارد.')),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  sortColumnIndex: _sortColumnIndex,
                  sortAscending: _sortAscending,
                  columnSpacing: 22,
                  horizontalMargin: 8,
                  columns: [
                    DataColumn(
                      label: const Text('نام نماد'),
                      onSort: (index, ascending) => setState(() {
                        _sortColumnIndex = index;
                        _sortAscending = ascending;
                      }),
                    ),
                    DataColumn(
                      label: const Text('صرافی'),
                      onSort: (index, ascending) => setState(() {
                        _sortColumnIndex = index;
                        _sortAscending = ascending;
                      }),
                    ),
                    DataColumn(
                      numeric: true,
                      label: const Text('قیمت'),
                      onSort: (index, ascending) => setState(() {
                        _sortColumnIndex = index;
                        _sortAscending = ascending;
                      }),
                    ),
                    ...['تغییر ۱ساعت', 'تغییر ۴ساعت', 'تغییر ۱۲ساعت', 'تغییر ۲۴ساعت']
                        .map((label) => DataColumn(
                              numeric: true,
                              label: Text(label),
                              onSort: (index, ascending) => setState(() {
                                _sortColumnIndex = index;
                                _sortAscending = ascending;
                              }),
                            )),
                  ],
                  rows: rows.map((price) {
                    DataCell percentageCell(double? change) {
                      return DataCell(Text(
                        change == null
                            ? '—'
                            : '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
                        style: TextStyle(
                          color: change == null
                              ? theme.colorScheme.onSurface
                              : change >= 0
                                  ? Colors.green
                                  : theme.colorScheme.error,
                        ),
                      ));
                    }

                    return DataRow(cells: [
                      DataCell(Text(price.symbol)),
                      DataCell(Text(_sourceName(price.source))),
                      DataCell(Text(price.price.toString())),
                      percentageCell(price.changePercent1h),
                      percentageCell(price.changePercent4h),
                      percentageCell(price.changePercent12h),
                      percentageCell(price.changePercent24h),
                    ]);
                  }).toList(),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              'مرتب‌سازی با لمس عنوان هر ستون انجام می‌شود. درصدهای ۱، ۴، ۱۲ و ۲۴ ساعته فقط از فیلدهای واقعی API منبع نمایش داده می‌شوند؛ در صورت نبود داده، خط تیره درج می‌شود.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ترمینال'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
        children: [
          _buildCandleBox(theme),
          const SizedBox(height: 8),
          _buildSourceSelector(theme),
          const SizedBox(height: 8),
          _buildSearchBox(),
          const SizedBox(height: 8),
          _buildPriceTable(theme),
        ],
      ),
    );
  }
}
