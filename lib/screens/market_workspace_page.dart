import 'package:flutter/material.dart';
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
    extends State<_LBankFuturesCategoriesTab> {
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: _TickerProvider(this));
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
            tabAlignment: TabAlignment.start,
            tabs: _categories
                .map((category) => Tab(text: category.label))
                .toList(),
          ),
        ),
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
    );
  }
}

class _MarketCategory {
  const _MarketCategory(this.label, this.url);

  final String label;
  final String url;
}

/// A small ticker provider keeps the category TabController local to this tab.
class _TickerProvider extends ChangeNotifier implements TickerProvider {
  _TickerProvider(this.owner);

  final State owner;

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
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
