import 'dart:async';

import 'package:flutter/material.dart';

import '../core/market_data/market_data_models.dart';
import '../core/market_data/market_data_registry.dart';
import '../core/market_data/market_data_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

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

/// Displays the official LBank futures market pages under one native,
/// horizontally-scrollable category selector.
class _LBankFuturesCategoriesTab extends StatefulWidget {
  const _LBankFuturesCategoriesTab();

  @override
  State<_LBankFuturesCategoriesTab> createState() =>
      _LBankFuturesCategoriesTabState();
}

class _LBankFuturesCategoriesTabState
    extends State<_LBankFuturesCategoriesTab> with SingleTickerProviderStateMixin {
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
  bool _loading = true;
  String? _loadError;
  bool _showSymbolLookup = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: this);
    _tabController.addListener(_handleTabChange);
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _loadError = null;
              });
            }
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
        ),
      )
      ..loadRequest(Uri.parse(_categories.first.url));
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) return;
    final nextIndex = _tabController.index;
    if (nextIndex == _selectedIndex) return;
    setState(() {
      _selectedIndex = nextIndex;
      _loading = true;
      _loadError = null;
    });
    _webViewController.loadRequest(Uri.parse(_categories[nextIndex].url));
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
    return Column(
      children: [
        Material(
          color: theme.colorScheme.surface,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabs: _categories
                .map((category) => Tab(text: category.label))
                .toList(),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => setState(() => _showSymbolLookup = !_showSymbolLookup),
            icon: Icon(_showSymbolLookup ? Icons.category_outlined : Icons.search),
            label: Text(_showSymbolLookup ? 'بازگشت به دسته‌بندی‌ها' : 'قیمت یک نماد / انتخاب منبع'),
          ),
        ),
        if (_showSymbolLookup)
          const Expanded(child: _MarketPriceLookupPanel())
        else ...[
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_loadError != null)
          Material(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _loadError!,
                      style: TextStyle(color: theme.colorScheme.onErrorContainer),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _webViewController.loadRequest(
                      Uri.parse(_categories[_selectedIndex].url),
                    ),
                    child: const Text('تلاش مجدد'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(child: WebViewWidget(controller: _webViewController)),
        ],
      ],
    );
  }
}

class _MarketCategory {
  const _MarketCategory(this.label, this.url);

  final String label;
  final String url;
}


class _MarketPriceLookupPanel extends StatefulWidget {
  const _MarketPriceLookupPanel();

  @override
  State<_MarketPriceLookupPanel> createState() => _MarketPriceLookupPanelState();
}

class _MarketPriceLookupPanelState extends State<_MarketPriceLookupPanel> {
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
