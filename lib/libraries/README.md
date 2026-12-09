# Internal capability libraries

The library layer is the reusable capability surface of Portfo_asli. This catalogue covers the current application areas discovered in the repository. It is an incremental migration: some capabilities are still compatibility exports, while extracted implementations are owned by their library's `src/` directory.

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
| `accounts/accounts.dart` | Account and trading-experience domain | `AccountService` orchestrates account operations; `AccountRepository` remains the persistence adapter and compatibility API |
| `assets/assets.dart` | Asset management domain | `AssetService` owns symbol normalization, validation, protected-asset and trade-dependency rules; `AssetRepository` provides persistence primitives and legacy compatibility methods |
| `notes/trade_notes.dart` | Trade notes, tags, subjects, custom fields | `TradeNoteService`, `NoteTagService`, `NoteSubjectService`, and `CustomFieldService` are the screen-facing application APIs; repositories remain persistence/legacy adapters during the staged extraction |
| `pre_trade/pre_trade.dart` | Pre-trade preparation and trade answers | `PreTradeService` is the screen-facing application API; `PreTradeRepository` remains the persistence/legacy adapter during the staged extraction |
| `alerts/price_alerts.dart` | Price-alert domain, evaluation, persistence, and notification delivery | Implementations now live under `alerts/src/`; legacy paths re-export the library API |
| `media/image_tools.dart` | Image file storage and custom-gallery persistence | Shared storage service and gallery repository under `media/src/`; annotation/gallery screens remain in feature UI |
| `export_import/export_import.dart` | Import, export, backup | Existing page and export service |
| `analytics/analytics.dart` | Reusable performance and portfolio analytics | Closed-trade performance and dashboard portfolio calculations under `analytics/src/` |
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
- Completed incrementally: move custom-gallery persistence and image-file storage into `media/src/`.
- Completed incrementally: move price-alert evaluation, persistence, and notification delivery into `alerts/src/`; legacy import paths remain as compatibility exports.
- Completed incrementally: move asset symbol normalization, creation/update validation, protected GOLDUSDT handling, and trade-dependency deletion rules into `assets/src/`; `AssetRepository` exposes persistence primitives and retains legacy compatibility methods.
- In progress — Notes: note screens use the library services; note create/update orchestration, tag uniqueness/normalization, subject hierarchy validation (including cycle prevention), and custom-field category/archive rules are owned by services. Search-term normalization now lives in `TradeNoteService`; `TradeNoteRepository` exposes the parameterized search query and retains legacy wrappers. `NoteMediaStorageService` owns media validation, type/extension inference, note-scoped file copying, single-file cleanup, and note-directory cleanup. `TradeNoteService` owns media-type validation, order allocation, add/update/delete orchestration, delete-note cleanup, and media reordering; `TradeNoteRepository` exposes low-level media-row operations while retaining legacy wrappers. Note/tag/subject relation orchestration still requires extraction, so Notes is not yet complete. Custom-field value write rules, persisted-row mapping, and delete-all-value orchestration now live in `CustomFieldService`; the repository exposes raw row and atomic write/delete primitives while retaining legacy wrappers. 
- In progress — Pre-Trade: management and trade-entry screens use `PreTradeService`; item title/folder normalization, per-category order allocation, and move-up/down orchestration are owned by the service. `PreTradeRepository` retains legacy methods and persistence primitives; answer save rules now live in `PreTradeService`, while the repository performs the atomic batch write. Read-answer row mapping and delete-all-answer orchestration now live in `PreTradeService`; the repository exposes raw row and delete primitives while retaining legacy wrappers. Remaining checklist persistence/query responsibilities still require review.
- Completed incrementally: move live LBank futures price polling into `market_data/src/`; the previous `services/lbank_service.dart` path remains a backward-compatible export, and alert delivery is consumed through the alerts library entry point.
- Next: inspect alert price-feed call sites and define the lifecycle for background monitoring before enabling any persistent polling. The current manifest declares foreground-service permissions/plugin metadata, but the alert evaluation service is not yet wired to an app-wide periodic price source.
- Then: add background monitoring with an explicit Android lifecycle/permission design, battery-impact review, and integration tests.
- Later: migrate feature screens and remove temporary compatibility paths.

## Safety and acceptance

- All work stays on `feature/architecture-modularization`.
- Each extraction is a separate commit and reviewable change.
- Preserve user-visible behavior, database schema, persisted data, and existing chart independence.
- Run formatting, static analysis, tests, and the Android build workflow after code-bearing migrations.
- Do not merge to `main` until the user tests the APK and explicitly approves.
