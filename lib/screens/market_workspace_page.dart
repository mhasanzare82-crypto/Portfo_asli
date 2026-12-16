import 'dart:async';

import 'package:flutter/material.dart';

import '../core/market_data/market_data_models.dart';
import '../core/market_data/market_data_registry.dart';
import '../core/market_data/market_data_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
              children: [_LBankFuturesCategoriesTab(), _MarketChartTab()],
            ),
          ),
        ],
      ),
    );
  }
}


/// LBank futures categories. The native price/provider workspace remains
/// available from the category view, so existing market functionality is kept.
class _LBankFuturesCategoriesTab extends StatefulWidget {
  const _LBankFuturesCategoriesTab();

  @override
  State<_LBankFuturesCategoriesTab> createState() =>
      _LBankFuturesCategoriesTabState();
}

class _LBankFuturesCategoriesTabState extends State<_LBankFuturesCategoriesTab>
    with SingleTickerProviderStateMixin {
  static const List<_MarketCategory> _categories = [
    _MarketCategory('فلزات', 'https://www.lbank.com/fa/market/futures/metals'),
    _MarketCategory('برترین‌ها', 'https://www.lbank.com/fa/market/futures/top'),
    _MarketCategory('سهام', 'https://www.lbank.com/fa/market/futures/stocks'),
    _MarketCategory('پیش از عرضه اولیه', 'https://www.lbank.com/fa/market/futures/preipo'),
    _MarketCategory('کالاها', 'https://www.lbank.com/fa/market/futures/commodities'),
    _MarketCategory('شاخص‌ها', 'https://www.lbank.com/fa/market/futures/indices'),
    _MarketCategory('فارکس', 'https://www.lbank.com/fa/market/futures/forex'),
    _MarketCategory('دیفای', 'https://www.lbank.com/fa/market/futures/defi'),
    _MarketCategory('لایه ۱ و ۲', 'https://www.lbank.com/fa/market/futures/layer1-layer2'),
  ];

  late final TabController _tabController;
  late final WebViewController _webViewController;
  int _selectedIndex = 0;
  String? _selectedFavoriteSymbol;
  bool _loading = true;
  String? _loadError;
  bool _showNativePrices = false;

  @override
  void initState() {
    super.initState();
    _FavoriteSymbolsStore.load();
    _tabController = TabController(length: _categories.length + 1, vsync: this)
      ..addListener(_handleTabChange);
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() { _loading = true; _loadError = null; });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() {
              _loading = false;
              _loadError = 'بارگذاری صفحه بازار ناموفق بود. اتصال اینترنت را بررسی و دوباره تلاش کنید.';
            });
          }
        },
      ))
      ..loadRequest(Uri.parse(_categories.first.url));
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) return;
    final next = _tabController.index;
    if (next == _selectedIndex) return;
    setState(() {
      _selectedIndex = next;
      _loading = next < _categories.length;
      _loadError = null;
    });
    if (next < _categories.length) {
      _webViewController.loadRequest(Uri.parse(_categories[next].url));
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_showNativePrices) {
      return Column(children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => setState(() => _showNativePrices = false),
            icon: const Icon(Icons.category_outlined),
            label: const Text('بازگشت به دسته‌بندی‌ها'),
          ),
        ),
        Expanded(child: _MarketPricesTab(initialSymbol: _selectedFavoriteSymbol)),
      ]);
    }
    return Column(children: [
      Material(
        color: theme.colorScheme.surface,
        child: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            ..._categories.map((item) => Tab(text: item.label)),
            const Tab(text: 'علاقه‌مندی‌ها', icon: Icon(Icons.star_outline, size: 16)),
          ],
        ),
      ),
      if (_selectedIndex == _categories.length)
        Expanded(child: _FavoriteSymbolsTab(onSelect: (symbol) {
          setState(() {
            _selectedFavoriteSymbol = symbol;
            _showNativePrices = true;
          });
        }))
      else ...[
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: () => setState(() {
            _selectedFavoriteSymbol = null;
            _showNativePrices = true;
          }),
          icon: const Icon(Icons.search),
          label: const Text('قیمت نماد / انتخاب منبع'),
        ),
      ),
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      if (_loadError != null)
        Material(
          color: theme.colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(child: Text(_loadError!,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer))),
              TextButton(
                onPressed: () => _webViewController.loadRequest(
                    Uri.parse(_categories[_selectedIndex].url)),
                child: const Text('تلاش مجدد'),
              ),
            ]),
          ),
        ),
      Expanded(child: WebViewWidget(controller: _webViewController)),
      ],
    ]);
  }
}

class _MarketCategory {
  const _MarketCategory(this.label, this.url);
  final String label;
  final String url;
}

class _MarketPricesTab extends StatefulWidget {
  const _MarketPricesTab({this.initialSymbol});
  final String? initialSymbol;

  @override
  State<_MarketPricesTab> createState() => _MarketPricesTabState();
}

class _MarketPricesTabState extends State<_MarketPricesTab> {
  final TextEditingController _symbolController =
      TextEditingController(text: 'BTCUSDT');
  final TextEditingController _refreshIntervalController =
      TextEditingController(text: '5');
  bool _autoRefreshEnabled = true;
  int _refreshIntervalSeconds = 5;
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
    if (widget.initialSymbol != null && widget.initialSymbol!.isNotEmpty) {
      _symbolController.text = widget.initialSymbol!;
    }
    _FavoriteSymbolsStore.load();
    _refresh();
    _scheduleAutoRefresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _symbolController.dispose();
    _refreshIntervalController.dispose();
    super.dispose();
  }

  void _scheduleAutoRefresh() {
    _timer?.cancel();
    _timer = null;
    if (!_autoRefreshEnabled) return;
    _timer = Timer.periodic(
      Duration(seconds: _refreshIntervalSeconds),
      (_) => _refresh(silent: true),
    );
  }

  void _setAutoRefresh(bool enabled) {
    setState(() => _autoRefreshEnabled = enabled);
    _scheduleAutoRefresh();
  }

  void _applyRefreshInterval(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed < 1 || parsed > 3600) {
      _refreshIntervalController.text = _refreshIntervalSeconds.toString();
      return;
    }
    setState(() => _refreshIntervalSeconds = parsed);
    _scheduleAutoRefresh();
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

  String _sourceName(String id) {
    for (final provider in _providers) {
      if (provider.id == id) return provider.displayName;
    }
    return id;
  }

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
          comparison = (a.changePercent24h ?? double.negativeInfinity)
              .compareTo(b.changePercent24h ?? double.negativeInfinity);
          break;
        case 6:
          comparison = (a.quoteVolume1hUsdt ?? double.negativeInfinity)
              .compareTo(b.quoteVolume1hUsdt ?? double.negativeInfinity);
          break;
        case 7:
          comparison = (a.quoteVolume4hUsdt ?? double.negativeInfinity)
              .compareTo(b.quoteVolume4hUsdt ?? double.negativeInfinity);
          break;
        case 8:
          comparison = (a.quoteVolume24hUsdt ?? double.negativeInfinity)
              .compareTo(b.quoteVolume24hUsdt ?? double.negativeInfinity);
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

  String _formatUsdt(double? value) {
    if (value == null || !value.isFinite) return '—';
    return value.toStringAsFixed(2);
  }

  Future<void> _toggleFavorite(String symbol) async {
    await _FavoriteSymbolsStore.toggle(symbol);
    if (mounted) setState(() {});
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
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      hintText: 'جست‌وجوی نماد؛ مانند BTCUSDT',
                      hintStyle: TextStyle(fontSize: 11),
                      prefixIcon: Icon(Icons.search, size: 18),
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 9, vertical: 8),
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
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                    Text('${rows.length} نتیجه',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 10)),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'به‌روزرسانی خودکار',
                      child: Transform.scale(
                        scale: 0.78,
                        child: Switch(
                          value: _autoRefreshEnabled,
                          onChanged: _setAutoRefresh,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: TextField(
                        controller: _refreshIntervalController,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11),
                        decoration: const InputDecoration(
                          suffixText: 'ث',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 3, vertical: 7),
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: _applyRefreshInterval,
                      ),
                    ),
                    IconButton(
                      tooltip: 'به‌روزرسانی دستی',
                      visualDensity: VisualDensity.compact,
                      onPressed: _loading ? null : _refresh,
                      icon: const Icon(Icons.refresh, size: 19),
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
                      columnSpacing: 12,
                      horizontalMargin: 8,
                      headingRowHeight: 32,
                      dataRowMinHeight: 29,
                      dataRowMaxHeight: 34,
                      headingTextStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                      dataTextStyle: const TextStyle(fontSize: 10),
                      columns: [
                        _column('نام نماد', 0),
                        _column('صرافی', 1),
                        _column('قیمت لحظه‌ای', 2, numeric: true),
                        _column('تغییر ۱h (%)', 3, numeric: true),
                        _column('تغییر ۴h (%)', 4, numeric: true),
                        _column('تغییر ۲۴h (%)', 5, numeric: true),
                        _column('حجم ۱h (USDT)', 6, numeric: true),
                        _column('حجم ۴h (USDT)', 7, numeric: true),
                        _column('حجم ۲۴h (USDT)', 8, numeric: true),
                        const DataColumn(label: Text('علاقه‌مندی')), 
                      ],
                      rows: rows.map((price) => DataRow(cells: [
                        DataCell(Text(price.symbol)),
                        DataCell(Text(_sourceName(price.source))),
                        DataCell(Text(price.price.toString())),
                        _changeCell(price.changePercent1h, theme),
                        _changeCell(price.changePercent4h, theme),
                        _changeCell(price.changePercent24h, theme),
                        DataCell(Text(_formatUsdt(price.quoteVolume1hUsdt))),
                        DataCell(Text(_formatUsdt(price.quoteVolume4hUsdt))),
                        DataCell(Text(_formatUsdt(price.quoteVolume24hUsdt))),
                        DataCell(IconButton(
                          tooltip: _FavoriteSymbolsStore.symbols.value.contains(price.symbol)
                              ? 'حذف از علاقه‌مندی‌ها' : 'افزودن به علاقه‌مندی‌ها',
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                          onPressed: () => _toggleFavorite(price.symbol),
                          icon: Icon(
                            _FavoriteSymbolsStore.symbols.value.contains(price.symbol)
                                ? Icons.star : Icons.star_border,
                            color: _FavoriteSymbolsStore.symbols.value.contains(price.symbol)
                                ? Colors.amber : null,
                          ),
                        )), 
                      ])).toList(),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  'حجم‌ها ارزش معاملات برحسب USDT هستند؛ منبع فاقد داده معتبر با خط تیره نمایش داده می‌شود.',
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


/// Persistent favorites shared by the price table and the category navigator.
class _FavoriteSymbolsStore {
  static const String _storageKey = 'market_favorite_symbols_v1';
  static final ValueNotifier<Set<String>> symbols =
      ValueNotifier<Set<String>>(<String>{});
  static Future<void>? _loading;

  static Future<void> load() {
    return _loading ??= _load();
  }

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    symbols.value = prefs.getStringList(_storageKey)?.toSet() ?? <String>{};
  }

  static Future<void> toggle(String rawSymbol) async {
    await load();
    final symbol = rawSymbol.trim().toUpperCase();
    if (symbol.isEmpty) return;
    final next = Set<String>.from(symbols.value);
    if (!next.add(symbol)) next.remove(symbol);
    symbols.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey, next.toList()..sort());
  }

  static Future<void> remove(String symbol) => toggle(symbol);
}

class _FavoriteSymbolsTab extends StatelessWidget {
  const _FavoriteSymbolsTab({required this.onSelect});
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Set<String>>(
      valueListenable: _FavoriteSymbolsStore.symbols,
      builder: (context, favorites, _) {
        final items = favorites.toList()..sort();
        if (items.isEmpty) {
          return const Center(child: Text('هنوز نمادی به علاقه‌مندی‌ها اضافه نشده است.'));
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final symbol = items[index];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.star, color: Colors.amber),
              title: Text(symbol),
              onTap: () => onSelect(symbol),
              trailing: IconButton(
                tooltip: 'حذف از علاقه‌مندی‌ها',
                icon: const Icon(Icons.star_remove_outlined),
                onPressed: () => _FavoriteSymbolsStore.remove(symbol),
              ),
            );
          },
        );
      },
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
