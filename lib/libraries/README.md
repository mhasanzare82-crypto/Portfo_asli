# Internal capability libraries

The library layer is the reusable capability surface of Portfo_asli. This catalogue covers the current application areas discovered in the repository. It is an incremental migration: compatibility exports expose existing domain/data/UI components without relocating implementations or changing runtime behavior.

## Library catalogue

| Entry point | Responsibility | Current implementation |
|---|---|---|
| `market_data/market_data.dart` | Market-data facade | LBank services and ticker model |
| `market_data/lbank.dart` | LBank symbols, quotes, and K-lines | Existing LBank services |
| `charts/charts.dart` | Chart capability facade | Independent chart modules |
| `charts/lbank.dart` | LBank candlesticks, drawing tools, Fibonacci | Existing chart widget, models, stores |
| `charts/trade_history.dart` | PnL and price-history charts | Existing history chart widgets |
| `trade_tools/trade_tools.dart` | Trade calculation facade | Calculation modules |
| `trade_tools/pnl.dart` | PnL calculations | Existing PnL calculator |
| `trades/trade_records.dart` | Trade records, PnL history, tracking | Existing model, repositories, tracking service |
| `accounts/accounts.dart` | Account and trading-experience domain | Existing models and repositories |
| `assets/assets.dart` | Asset management domain | Existing model and repository |
| `notes/trade_notes.dart` | Notes, tags, subjects, custom fields | Existing models and repositories |
| `pre_trade/pre_trade.dart` | Pre-trade preparation | Existing repository |
| `alerts/price_alerts.dart` | Price alerts and notifications | Existing model, repository, service |
| `media/image_tools.dart` | Future shared image processing/storage API | Screens remain in feature UI |
| `export_import/export_import.dart` | Import, export, backup | Existing page and export service |
| `analytics/analytics.dart` | Reusable analytics chart API | Existing chart components |
| `settings/settings.dart` | Shared settings configuration | Existing settings model |
| `storage/storage.dart` | Database access facade | Existing database service and database |

## Feature UI is not a library API

Application screens remain in `lib/screens/` and `lib/pages/` during the migration. They are feature-specific composition/UI, not reusable library APIs. Library entry points should expose domain models, services, repositories, calculation logic, and reusable widgets only. A later feature-extraction phase will organize screens under `lib/features/` without exporting whole screens from libraries.

## Dependency rules

1. Feature screens may depend on library entry points.
2. Libraries may depend on core infrastructure and lower-level libraries through explicit contracts.
3. Core infrastructure must not depend on feature screens.
4. Reusable libraries must not import application screens from other feature areas.
5. Avoid circular dependencies; use domain models and interfaces to invert dependencies.
6. Database schema changes must use the existing migration mechanism. Structural refactoring does not authorize schema changes.
7. Keep the LBank candlestick chart, LBank Futures WebView, PnL history chart, and combined chart as distinct capabilities. Do not silently substitute one for another.

## Migration status

- Phase 1: architecture documentation and initial compatibility entry points.
- Phase 1 expansion: catalogue the current application capabilities.
- Next: inspect actual import graphs and validate all exports, then extract one vertical slice at a time (starting with market data and charts).
- Later: migrate feature screens and remove temporary compatibility paths.

## Safety and acceptance

- All work stays on `feature/architecture-modularization`.
- Each extraction is a separate commit and reviewable change.
- Preserve user-visible behavior, database schema, persisted data, and existing chart independence.
- Run formatting, static analysis, tests, and the Android build workflow after code-bearing migrations.
- Do not merge to `main` until the user tests the APK and explicitly approves.
