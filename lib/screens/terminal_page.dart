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
  final TextEditingController _symbolController =
      TextEditingController(text: 'BTCUSDT');

  final List<String> _intervals = const ['1m', '5m', '15m', '30m', '1h', '4h', '1d'];
  String _interval = '1m';
  String _priceSource = 'lbank_futures';
  String _candleSource = 'lbank_futures';

  MarketPriceProvider get _selectedPriceProvider =>
      MarketDataRegistry.priceById(_priceSource)!;

  MarketCandleProvider get _selectedCandleProvider =>
      MarketDataRegistry.candleById(_candleSource)!;
  MarketPrice? _price;
  List<MarketCandle> _candles = const [];
  bool _loadingPrice = false;
  bool _loadingCandles = false;
  String? _priceError;
  String? _candleError;
  Timer? _priceTimer;
  int _priceGeneration = 0;
  int _candleGeneration = 0;

  @override
  void initState() {
    super.initState();
    _refreshAll();
    _priceTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) _loadPrice();
    });
  }

  @override
  void dispose() {
    _priceTimer?.cancel();
    _symbolController.dispose();
    super.dispose();
  }

  String get _symbol => _symbolController.text.trim().toUpperCase();

  Future<void> _refreshAll() async {
    _priceGeneration++;
    _candleGeneration++;
    if (mounted) {
      setState(() {
        _price = null;
        _candles = const [];
        _priceError = null;
        _candleError = null;
        _loadingPrice = false;
        _loadingCandles = false;
      });
    }
    await Future.wait([_loadPrice(), _loadCandles()]);
  }

  Future<void> _loadPrice() async {
    if (_symbol.isEmpty || _loadingPrice) return;
    final generation = ++_priceGeneration;
    setState(() {
      _loadingPrice = true;
      _priceError = null;
    });
    try {
      final result = await _selectedPriceProvider.fetchPrice(_symbol);
      if (!mounted || generation != _priceGeneration) return;
      setState(() => _price = result);
    } catch (error) {
      if (mounted && generation == _priceGeneration) {
        setState(() => _priceError = error.toString());
      }
    } finally {
      if (mounted && generation == _priceGeneration) {
        setState(() => _loadingPrice = false);
      }
    }
  }

  Future<void> _loadCandles() async {
    if (_symbol.isEmpty || _loadingCandles) return;
    final generation = ++_candleGeneration;
    setState(() {
      _loadingCandles = true;
      _candleError = null;
    });
    try {
      final result = await _selectedCandleProvider.fetchCandles(
        symbol: _symbol,
        interval: _interval,
      );
      if (!mounted || generation != _candleGeneration) return;
      setState(() => _candles = result);
    } catch (error) {
      if (mounted && generation == _candleGeneration) {
        setState(() => _candleError = error.toString());
      }
    } finally {
      if (mounted && generation == _candleGeneration) {
        setState(() => _loadingCandles = false);
      }
    }
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(child: Text(title, style: const TextStyle(
          fontSize: 16, fontWeight: FontWeight.bold,
        ))),
        if (trailing != null) trailing,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ترمینال'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _loadingCandles || _loadingPrice ? null : _refreshAll,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('نماد و بازار'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _symbolController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'نماد بازار',
                            hintText: 'BTCUSDT',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => _refreshAll(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _refreshAll,
                        child: const Text('اعمال'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _interval,
                    decoration: const InputDecoration(
                      labelText: 'بازه زمانی کندل',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: _intervals.map((value) => DropdownMenuItem(
                      value: value, child: Text(value),
                    )).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _interval = value);
                      _loadCandles();
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('قیمت لحظه‌ای', trailing: Text(
                    _selectedPriceProvider.displayName,
                    style: theme.textTheme.labelMedium,
                  )),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _priceSource,
                    decoration: const InputDecoration(
                      labelText: 'منبع قیمت',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: MarketDataRegistry.priceProviders.map((provider) =>
                      DropdownMenuItem(value: provider.id, child: Text(provider.displayName)),
                    ).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _priceSource = value;
                        _price = null;
                        _priceError = null;
                        _loadingPrice = false;
                        _priceGeneration++;
                      });
                      _loadPrice();
                    },
                  ),
                  if (_priceSource == 'biquote')
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('نماد را مطابق فهرست BiQuote وارد کن؛ نمونه: BTCUSD یا XAUUSD.',
                        style: TextStyle(fontSize: 12)),
                    ),
                  if (_priceSource == 'deriv_public')
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('برای Deriv باید کد بومی نماد را وارد کنی؛ نمونه: R_100.',
                        style: TextStyle(fontSize: 12)),
                    ),
                  if (MarketDataRegistry.candleById(_priceSource) == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'این منبع فقط قیمت لحظه‌ای ارائه می‌کند؛ داده کندلی واقعی ندارد.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (_loadingPrice && _price == null)
                    const LinearProgressIndicator()
                  else if (_priceError != null && _price == null)
                    Text(_priceError!, style: TextStyle(color: theme.colorScheme.error))
                  else
                    Text(
                      _price == null ? '—' : _price!.price.toString(),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [],
                      ),
                    ),
                  if (_price != null)
                    Text('آخرین دریافت: ${_price!.timestamp.toLocal()}',
                      style: theme.textTheme.bodySmall),
                  if (_priceError != null && _price != null)
                    Text('آخرین خطا: $_priceError',
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('کندل‌ها', trailing: Text(
                    '${_selectedCandleProvider.displayName} · $_interval',
                    style: theme.textTheme.labelMedium,
                  )),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _candleSource,
                    decoration: const InputDecoration(
                      labelText: 'منبع کندل',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: MarketDataRegistry.candleProviders.map((provider) =>
                      DropdownMenuItem(value: provider.id, child: Text(provider.displayName)),
                    ).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _candleSource = value;
                        _candles = const [];
                        _candleError = null;
                        _loadingCandles = false;
                        _candleGeneration++;
                      });
                      _loadCandles();
                    },
                  ),
                  const SizedBox(height: 10),
                  if (_loadingCandles && _candles.isEmpty)
                    const LinearProgressIndicator()
                  else if (_candleError != null && _candles.isEmpty)
                    Text(_candleError!, style: TextStyle(color: theme.colorScheme.error))
                  else if (_candles.isEmpty)
                    const Text('داده کندلی در دسترس نیست.')
                  else
                    ..._candles.reversed.take(30).map((candle) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(flex: 2, child: Text(
                            candle.time.toLocal().toString().substring(0, 16),
                            style: theme.textTheme.bodySmall,
                          )),
                          Expanded(child: Text('O ${candle.open}')),
                          Expanded(child: Text('H ${candle.high}')),
                          Expanded(child: Text('L ${candle.low}')),
                          Expanded(child: Text('C ${candle.close}')),
                        ],
                      ),
                    )),
                  if (_candleError != null && _candles.isNotEmpty)
                    Text('به‌روزرسانی کندل ناموفق بود: $_candleError',
                      style: TextStyle(color: theme.colorScheme.error)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'منابع قیمت و کندل مستقل انتخاب می‌شوند. فقط منابع دارای داده OHLC واقعی در فهرست کندل‌ها نمایش داده می‌شوند؛ منابع قیمت‌محور در بخش قیمت لحظه‌ای باقی می‌مانند.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
