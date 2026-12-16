import 'package:flutter/material.dart';

import 'analysis_page.dart';
import 'market_workspace_page.dart';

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
            MarketWorkspacePage(),
          ],
        ),
      ),
    );
  }
}
