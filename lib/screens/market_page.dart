import 'package:flutter/material.dart';

import 'analysis_page.dart';

/// Main market section: analysis tools and the market workspace.
class MarketPage extends StatelessWidget {
  const MarketPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: 0,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 0,
          bottom: const TabBar(
            tabs: [
              Tab(text: 'تحلیل', icon: Icon(Icons.analytics_outlined)),
              Tab(text: 'مارکت', icon: Icon(Icons.show_chart)),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            AnalysisPage(embedded: true),
            _MarketWorkspace(),
          ],
        ),
      ),
    );
  }
}

class _MarketWorkspace extends StatelessWidget {
  const _MarketWorkspace();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'بخش مارکت\n\nفضای مستقل مشاهده و بررسی بازار در این قسمت قرار می‌گیرد.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
