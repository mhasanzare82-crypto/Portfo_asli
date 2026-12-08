# Internal libraries

This directory is the stable import surface for reusable application capabilities.

The first step intentionally uses **compatibility exports**: each library entry point exposes existing implementations without moving or rewriting them. This avoids mass import changes and lets the project migrate one module at a time.

## Rules
- Export reusable domain/data/UI components only; never export whole feature screens.
- Keep library APIs narrow and documented.
- New code should import from the relevant library entry point instead of reaching across unrelated feature folders.
- During migration, old paths remain supported until every caller has moved.
- Do not make a library depend on `screens/` or `pages/`.

## Planned modules
- `market_data/lbank.dart`: LBank ticker, symbol, and K-line access.
- `charts/lbank.dart`: independent LBank candlestick chart, drawing and Fibonacci support.
- `charts/trade_history.dart`: PnL and trade-price history chart components.
- `trade_tools/pnl.dart`: PnL calculation API.
- `alerts/price_alerts.dart`: price-alert domain, repository, and service APIs.

The actual implementation files will be relocated only in the matching extraction phase, together with all imports and tests.
