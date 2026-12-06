import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../widgets/lbank_positions_panel.dart';

/// LBank Futures with a read-only DOM diagnostic.
/// It never reads input values, submits forms, or triggers trading actions.
class LBankFuturesChartPage extends StatefulWidget {
  const LBankFuturesChartPage({super.key, required this.symbol});
  final String symbol;

  @override
  State<LBankFuturesChartPage> createState() => _LBankFuturesChartPageState();
}

class _LBankFuturesChartPageState extends State<LBankFuturesChartPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _hasError = false;
  bool _scanning = false;
  final GlobalKey<LBankPositionsPanelState> _positionsKey = GlobalKey<LBankPositionsPanelState>();

  Uri get _futuresUri => Uri.https(
        'www.lbank.com',
        '/futures/${widget.symbol.trim().toLowerCase()}',
      );

  static const String _diagnosticScript = r'''
(() => {
  const clean = (v, n = 180) => String(v || '').replace(/\s+/g, ' ').trim().slice(0, n);
  const visible = (el) => {
    if (!el) return false;
    const s = getComputedStyle(el), r = el.getBoundingClientRect();
    return s.display !== 'none' && s.visibility !== 'hidden' &&
      Number(s.opacity) !== 0 && r.width > 0 && r.height > 0;
  };
  const collect = (selector, limit = 80) =>
    Array.from(document.querySelectorAll(selector)).filter(visible).slice(0, limit).map(el => ({
      tag: el.tagName.toLowerCase(),
      role: clean(el.getAttribute('role'), 60),
      type: clean(el.getAttribute('type'), 40),
      ariaLabel: clean(el.getAttribute('aria-label')),
      placeholder: clean(el.getAttribute('placeholder')),
      title: clean(el.getAttribute('title')),
      text: clean(el.innerText || el.textContent, 140),
      className: clean(typeof el.className === 'string' ? el.className : '', 160),
      id: clean(el.id, 100),
      name: clean(el.getAttribute('name'), 100)
    }));
  const frames = Array.from(document.querySelectorAll('iframe')).map(f => ({
    title: clean(f.title),
    srcOrigin: (() => { try { return new URL(f.src, location.href).origin; } catch (_) { return 'unknown'; } })(),
    sameOrigin: (() => { try { return new URL(f.src, location.href).origin === location.origin; } catch (_) { return false; } })()
  }));
  const positionCloseCandidates = Array.from(document.querySelectorAll('button,[role="button"]'))
    .filter(el => visible(el) && clean(el.innerText || el.textContent, 80) === 'بستن')
    .slice(0, 30)
    .map((button, index) => {
      const ancestors = [];
      let node = button;
      for (let depth = 0; node && depth < 8; depth++, node = node.parentElement) {
        ancestors.push({
          depth,
          tag: node.tagName.toLowerCase(),
          id: clean(node.id, 80),
          className: clean(typeof node.className === 'string' ? node.className : '', 180),
          text: clean(node.innerText || node.textContent, 900)
        });
      }
      return { index, buttonText: clean(button.innerText || button.textContent, 80), ancestors };
    });
  return JSON.stringify({
    positionCloseCandidates,
    capturedAt: new Date().toISOString(),
    url: location.href,
    title: document.title,
    readyState: document.readyState,
    language: document.documentElement.lang || '',
    viewport: {width: innerWidth, height: innerHeight},
    bodyText: clean(document.body ? document.body.innerText : '', 12000),
    headings: collect('h1,h2,h3,[role="heading"]', 60),
    buttons: collect('button,[role="button"],input[type="button"],input[type="submit"]', 100),
    inputs: collect('input,textarea,select,[role="textbox"],[contenteditable="true"]', 80),
    tables: collect('table,[role="table"],[role="grid"]', 40),
    landmarks: collect('main,section,article,[role="main"],[role="tabpanel"]', 60),
    frames,
    notes: [
      'Input values are intentionally excluded.',
      'Only the current document DOM is inspected.',
      'Cross-origin iframe contents cannot be inspected from this document.'
    ]
  });
})()
''';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF101318))
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) { if (mounted) setState(() => _progress = p); },
        onPageStarted: (_) {
          if (mounted) setState(() { _hasError = false; _progress = 0; });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _progress = 100);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _positionsKey.currentState?.refreshFromHost();
          });
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _hasError = true);
        },
        onNavigationRequest: (r) {
          final uri = Uri.tryParse(r.url);
          if (uri == null) return NavigationDecision.prevent;
          final host = uri.host.toLowerCase();
          return uri.scheme == 'https' &&
                  (host == 'lbank.com' || host.endsWith('.lbank.com'))
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ))
      ..loadRequest(_futuresUri);
  }

  @override
  void didUpdateWidget(covariant LBankFuturesChartPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol.trim().toLowerCase() != widget.symbol.trim().toLowerCase()) {
      _hasError = false;
      _progress = 0;
      _controller.loadRequest(_futuresUri);
    }
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() { _hasError = false; _progress = 0; });
    await _controller.reload();
  }

  Future<void> _scanDom() async {
    if (_scanning || !mounted) return;
    setState(() => _scanning = true);
    try {
      final result = await _controller.runJavaScriptReturningResult(_diagnosticScript);
      dynamic decoded = result;
      if (decoded is String) {
        try {
          decoded = jsonDecode(decoded);
        } catch (_) {
          try { decoded = jsonDecode(jsonDecode(decoded) as String); } catch (_) {}
        }
      }
      final report = decoded is Map
          ? const JsonEncoder.withIndent('  ').convert(decoded)
          : result.toString();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dctx) => AlertDialog(
          title: const Text('گزارش تشخیص DOM سایت LBank'),
          content: SizedBox(
            width: 720,
            child: SingleChildScrollView(
              child: SelectableText(report, textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: report));
                if (dctx.mounted) {
                  ScaffoldMessenger.of(dctx).showSnackBar(
                    const SnackBar(content: Text('گزارش کپی شد.')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('کپی گزارش'),
            ),
            TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('بستن')),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dctx) => AlertDialog(
          title: const Text('تشخیص DOM ناموفق بود'),
          content: SelectableText('صفحه آماده نیست یا اجرای اسکریپت در WebView ممکن نشد.\n\n$error'),
          actions: [TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('بستن'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight =
            constraints.hasBoundedHeight ? constraints.maxHeight : 560.0;
        return SizedBox(
          height: availableHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
            child: Row(children: [
              const Icon(Icons.candlestick_chart, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(
                '${widget.symbol.toUpperCase()} • LBank Futures',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              )),
              IconButton(
                tooltip: 'تشخیص ساختار صفحه LBank',
                onPressed: _scanning || _progress < 100 ? null : _scanDom,
                icon: _scanning
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.document_scanner_outlined),
              ),
              IconButton(tooltip: 'بارگذاری مجدد نمودار', onPressed: _reload,
                icon: const Icon(Icons.refresh)),
            ]),
          ),
          if (_progress < 100)
            LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100, minHeight: 2),
          Expanded(flex: 3, child: Stack(children: [
            WebViewWidget(controller: _controller),
            if (_hasError)
              Positioned.fill(child: Material(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.wifi_off, size: 42),
                    const SizedBox(height: 12),
                    const Text('بارگذاری صفحه Futures انجام نشد. اتصال اینترنت یا دسترسی WebView به سایت را بررسی کن.',
                      textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(onPressed: _reload, icon: const Icon(Icons.refresh),
                      label: const Text('تلاش دوباره')),
                  ]),
                )),
              )),
          ])),
          const Divider(height: 1),
          Expanded(
            flex: 2,
            child: LBankPositionsPanel(
              key: _positionsKey,
              controller: _controller,
            ),
          ),
            ],
          ),
        );
      },
    );
  }
}
