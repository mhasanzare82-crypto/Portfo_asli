# LBank Futures Inventory Export

This manual GitHub Actions workflow downloads LBank's public **linear futures**
instrument list and the full ticker feed, then creates JSON, CSV, and raw API
response files as a downloadable Actions artifact.

## Run it

1. Open the repository's **Actions** tab.
2. Select **Export LBank Futures Inventory**.
3. Press **Run workflow** on branch `feature/lbank-futures-inventory-export`.
4. Open the completed run and download artifact
   `lbank-linear-futures-inventory`.

No API key or secret is required for these public market-data endpoints.

## API endpoints

- `POST https://openapi.lbank.com/api/v3/market/symbols` with
  `{"category":"linear"}`
- `POST https://openapi.lbank.com/api/v3/market/tickers-full` with
  `{"category":"linear"}`

The script does not assume the exchange has exactly 800 contracts. It exports
all records returned by the API and reports the actual count and ticker matches.

## Asset classification caveat

LBank's documented instruments response contains fields such as symbol,
symbolName, category (spot/linear), baseCoin, quoteCoin, status, precision and
trading limits. It does **not** document a Stock/Metal/Commodity asset-class
field. Accordingly, the script marks rows as `Unclassified` unless an exact
symbol or baseCoin is entered in
`scripts/lbank_asset_type_overrides.json` after independent verification.
The example APP mapping is a starter override from the APPUSDT example in this
investigation; review it before relying on it.

The raw JSON file preserves the complete responses so additional fields are
not lost.
