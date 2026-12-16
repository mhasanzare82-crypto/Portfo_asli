#!/usr/bin/env python3
"""Export LBank linear futures instruments and their live tickers.

Uses only LBank public market-data endpoints; no API key is required.
Asset class is NOT present in the documented instrument schema. Therefore,
classification is conservative: use an optional reviewed overrides JSON and
otherwise emit "Unclassified" rather than guessing from a ticker.
"""
from __future__ import annotations

import csv
import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

BASE_URL = "https://openapi.lbank.com"
OUT = Path(os.environ.get("OUTPUT_DIR", "lbank-futures-export"))
CATEGORY = "linear"


def post_json(path: str, payload: dict) -> dict:
    body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    request = urllib.request.Request(
        BASE_URL + path,
        data=body,
        method="POST",
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json",
            # LBank V3 examples include this timestamp on public POST requests.
            "ex-timestamp": str(time.time_ns()),
            "User-Agent": "PortfoAsli-LBank-Futures-Inventory/1.0",
        },
    )
    last_error = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=40) as response:
                raw = response.read().decode("utf-8")
            data = json.loads(raw)
            if str(data.get("code")) not in ("200", "0", "None"):
                raise RuntimeError(
                    f"LBank API error at {path}: code={data.get('code')} "
                    f"message={data.get('message')}"
                )
            return data
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError,
                RuntimeError) as exc:
            last_error = exc
            if attempt == 3:
                break
            time.sleep(2 ** attempt)
    raise RuntimeError(f"Request failed for {path}: {last_error}")


def extract_list(payload: dict) -> list[dict]:
    data = payload.get("data", {})
    if isinstance(data, list):
        rows = data
    elif isinstance(data, dict):
        rows = data.get("list", data.get("data", []))
    else:
        rows = []
    if not isinstance(rows, list):
        raise RuntimeError("Unexpected LBank response: data.list is not a list")
    return [row for row in rows if isinstance(row, dict)]


def load_overrides() -> dict:
    path = Path("scripts/lbank_asset_type_overrides.json")
    if not path.exists():
        return {}
    with path.open(encoding="utf-8") as file:
        data = json.load(file)
    if not isinstance(data, dict):
        raise RuntimeError("Asset type overrides must be a JSON object")
    return {str(k).upper(): str(v) for k, v in data.items()}


def classify(instrument: dict, overrides: dict) -> tuple[str, str]:
    symbol = str(instrument.get("symbol", "")).upper()
    base = str(instrument.get("baseCoin", "")).upper()
    # Overrides are keyed by exact symbol first, then exact baseCoin.
    if symbol in overrides:
        return overrides[symbol], "reviewed_override:symbol"
    if base in overrides:
        return overrides[base], "reviewed_override:baseCoin"
    # LBank's documented symbols response exposes base/quote and contract
    # metadata, but no Stock/Metal/Commodity asset-class field.
    return "Unclassified", "asset_class_not_provided_by_instruments_api"


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    fetched_at = datetime.now(timezone.utc).isoformat()
    print("Requesting all LBank linear futures instruments...")
    instruments_response = post_json(
        "/api/v3/market/symbols", {"category": CATEGORY}
    )
    instruments = extract_list(instruments_response)
    if not instruments:
        raise RuntimeError(
            "LBank returned zero instruments. Check endpoint response and API status."
        )

    print(f"Received {len(instruments)} instrument records.")
    print("Requesting full linear futures ticker feed...")
    tickers_response = post_json(
        "/api/v3/market/tickers-full", {"category": CATEGORY}
    )
    tickers = extract_list(tickers_response)
    ticker_by_symbol = {
        str(row.get("s", row.get("symbol", ""))).upper(): row for row in tickers
    }
    overrides = load_overrides()

    results = []
    for instrument in instruments:
        symbol = str(instrument.get("symbol", "")).upper()
        ticker = ticker_by_symbol.get(symbol, {})
        asset_type, classification_source = classify(instrument, overrides)
        results.append({
            "symbol": symbol,
            "symbol_name": instrument.get("symbolName"),
            "base_coin": instrument.get("baseCoin"),
            "quote_coin": instrument.get("quoteCoin"),
            "market_category": instrument.get("category", CATEGORY),
            "asset_type": asset_type,
            "classification_source": classification_source,
            "status": instrument.get("status"),
            "state": instrument.get("state"),
            "price_precision": instrument.get("pricePrecision"),
            "quantity_precision": instrument.get("quantityPrecision"),
            "min_order_qty": instrument.get("minOrderQty"),
            "max_order_qty": instrument.get("maxOrderQty"),
            "min_order_amount": instrument.get("minOrderAmount"),
            "maker_fee_rate": instrument.get("makerFeeRate"),
            "taker_fee_rate": instrument.get("takerFeeRate"),
            "last_price": ticker.get("c", ticker.get("lastPrice")),
            "open_price_24h": ticker.get("o", ticker.get("openPrice24")),
            "high_price_24h": ticker.get("h", ticker.get("highestPrice24")),
            "low_price_24h": ticker.get("l", ticker.get("lowestPrice24")),
            "volume_24h": ticker.get("v", ticker.get("volume24")),
            "turnover_24h": ticker.get("u", ticker.get("turnover24")),
            "change_24h": ticker.get("p", ticker.get("price24hPcnt")),
            "mark_price": ticker.get("m", ticker.get("markPrice")),
            "index_price": ticker.get("i", ticker.get("indexPrice")),
            "funding_rate": ticker.get("f", ticker.get("fundingRate")),
            "funding_interval_hours": ticker.get("fi", ticker.get("fundingRateInterval")),
            "next_funding_time_ms": ticker.get("n", ticker.get("nextFundingRateTime")),
            "open_interest": ticker.get("oi", ticker.get("openInterest")),
            "ticker_timestamp_ms": ticker.get("t", ticker.get("ts")),
            "fetched_at_utc": fetched_at,
        })

    results.sort(key=lambda row: (row["asset_type"], row["symbol"]))
    json_path = OUT / "lbank_linear_futures_inventory.json"
    csv_path = OUT / "lbank_linear_futures_inventory.csv"
    raw_path = OUT / "lbank_linear_futures_raw.json"
    json_path.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
    raw_path.write_text(json.dumps({
        "fetched_at_utc": fetched_at,
        "instrument_response": instruments_response,
        "ticker_response": tickers_response,
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    columns = list(results[0].keys())
    with csv_path.open("w", newline="", encoding="utf-8-sig") as file:
        writer = csv.DictWriter(file, fieldnames=columns)
        writer.writeheader()
        writer.writerows(results)

    classified = sum(row["asset_type"] != "Unclassified" for row in results)
    print(f"Instrument count: {len(results)}")
    print(f"Ticker matches: {sum(row['last_price'] is not None for row in results)}")
    print(f"Classified by reviewed overrides: {classified}")
    print(f"Unclassified (no asset-class field in API): {len(results) - classified}")
    print(f"Saved: {json_path}, {csv_path}, {raw_path}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as error:
        print(f"ERROR: {error}", file=sys.stderr)
        raise SystemExit(1)
