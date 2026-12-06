import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Displays LBank's official USDT-margined futures trading page in an
/// embedded WebView. This page is for viewing the exchange interface only;
/// the app's own trade form remains responsible for recording local trades.
class LBankFuturesChartPage extends StatefulWidget {
  const LBankFuturesChartPage({
    super.key,
    required this.symbol,
  });

  final String symbol;

  @override
  State<LBankFuturesChartPage> createState() => _LBankFuturesChartPageState();
}

class _LBankFuturesChartPageState extends State<LBankFuturesChartPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;

  Uri get _futuresUri => Uri.https(
        'www.lbank.com',
        '/en-US/futures/${widget.symbol.trim().toLowerCase()}',
      );

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF101318))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _hasError = false;
              _progress = 0;
            });
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _progress = 100);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame != true || !mounted) return;
            setState(() => _hasError = true);
          },
          // Keep the exchange experience inside the app. LBank may use
          // regional subdomains and authentication redirects.
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            final host = uri.host.toLowerCase();
            final isLBank = host == 'lbank.com' ||
                host.endsWith('.lbank.com');
            return isLBank && uri.scheme == 'https'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(_futuresUri);
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _hasError = false;
      _progress = 0;
    });
    await _controller.loadRequest(_futuresUri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.symbol.toUpperCase()} • LBank Futures'),
        actions: [
          IconButton(
            tooltip: 'بارگذاری مجدد',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_progress < 100)
            LinearProgressIndicator(
              value: _progress == 0 ? null : _progress / 100,
              minHeight: 2,
            ),
          Expanded(
            child: Stack(
              children: [
                WebViewWidget(controller: _controller),
                if (_hasError)
                  Positioned.fill(
                    child: Material(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off, size: 42),
                              const SizedBox(height: 12),
                              const Text(
                                'بارگذاری صفحه Futures انجام نشد. '
                                'اتصال اینترنت یا دسترسی WebView به سایت را بررسی کن.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _reload,
                                icon: const Icon(Icons.refresh),
                                label: const Text('تلاش دوباره'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
