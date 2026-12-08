# Architecture and Modularization Plan

## Goal
Evolve the existing Flutter application toward reusable internal libraries under `lib/libraries/` while preserving current behavior, stored data, routes, and user-facing features.

## Current baseline
The current `main` branch already has partial separation:
- `models/`: domain/data models
- `repositories/`: persistence-facing repositories
- `services/`: network, background, notification, and export services
- `widgets/`: reusable UI components
- `screens/` and `pages/`: application screens
- `database/`: SQLite database and migrations
- `calculators/` and `utils/`: calculation and formatting helpers

The first migration must respect these existing boundaries rather than move large files blindly.

## Target structure
```
lib/
  app/
    app.dart
    app_bootstrap.dart
    routing/
  core/
    database/
    network/
    storage/
    theme/
    errors/
    utils/
  libraries/
    market_data/
      lbank/
    charts/
      lbank/
      trade_history/
    trade_tools/
      pnl/
      risk/
    alerts/
    trade_records/
    notes/
    media/
    export/
  features/
    dashboard/
    new_trade/
    trade_details/
    trade_history/
    assets/
    analysis/
    settings/
  legacy/                 # temporary only during controlled migration
```

This is the target, not a one-commit directory shuffle. Existing files remain in place until their callers and tests are migrated together.

## Dependency rules
1. A feature may depend on libraries and core.
2. Libraries may depend on core and on lower-level libraries through explicit contracts.
3. Core must not depend on features or screen widgets.
4. A library must not import a screen/page.
5. Avoid circular imports and hidden cross-feature dependencies.
6. Database schema changes must use the existing migration mechanism; no schema rewrite is part of the structural migration.
7. Keep existing public constructors and behavior stable during each extraction, or provide an adapter.

## Migration phases
1. **Foundation:** document boundaries and add library entry points that re-export the current implementations. No runtime behavior changes.
2. **Market data and chart extraction:** move LBank data access, chart models/stores, and chart widgets as one tested vertical slice. Keep the two existing chart experiences independent.
3. **Trade domain extraction:** isolate trade models, calculations, repositories, and PnL tracking behind stable library APIs.
4. **Feature extraction:** migrate screens incrementally into feature folders, starting with the dashboard and trade workflows.
5. **Application composition:** reduce `main.dart` to bootstrap and app composition; centralize routing and dependency construction.
6. **Cleanup:** remove compatibility exports only after all imports are migrated and CI passes.

## Safety and acceptance criteria
- Work on `feature/architecture-modularization`; never restructure `main` directly.
- Each phase is a separate, reviewable commit/PR.
- Preserve database schema/version and existing user data.
- Preserve existing feature behavior and chart independence.
- Run formatting, static analysis, and the Android APK workflow after code-bearing phases.
- Do not merge to `main` until the user has tested the resulting APK and approved the merge.
- Keep secrets and signing material out of source control; handle any credential rotation separately from this refactor.
