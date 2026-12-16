#!/usr/bin/env python3
"""Fetch all LBank linear futures instruments and their public ticker data.

No API key is required for these public market-data endpoints.
Asset classification is deliberately conservative: only explicit symbol/alias
hints are classified; everything else is marked Unknown for manual review.
"""
import csv
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

BASE = "https://openapi.lbank.com"
OUT = Path(os.environ.get("OUTPUT_DIR", "lbank-futures-report"))
HEADERS = {"Content-Type": "application/json", "User-Agent": "PortfoAsli-LBank-Instrument-Audit/1.0"}

# Conservative, transparent classification hints. Expand only with verified data.
METAL = {"XAU", "XAG", "XPT", "XPD", "GOLD", "SILVER", "PLATINUM", "PALLADIUM"}
COMMODITY = {"OIL", "WTI", "BRENT", "NG", "NATGAS", "GAS", "CORN", "WHEAT", "SOY"}
INDEX = {"SPX", "SP500", "NDX", "NASDAQ", "DJI", "DJ30", "DAX", "FTSE", "HSI"}
FOREX = {"EUR", "GBP", "JPY", "CHF", "AUD", "CAD", "NZD", "CNY"}


def request_json(path, payload):
    body = json.dumps(payload).encode()
    last_error = None
    for attempt in range(4):
        request_headers = dict(HEADERS)
        request_headers["ex-timestamp"] = str(time.time_ns())
        req = urllib.request.Request(
            BASE + path, data=body, headers=request_headers, method="POST"
        )
        try:
            with urllib.request.urlopen(req, timeout=35) as response:
                raw = response.read()
                data = json.loads(raw.decode("utf-8"))
            if str(data.get("code")) not in ("200", "0", "None") and data.get("code") is not None:
                raise RuntimeError(f"LBank API error at {path}: {data}")
            return data
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, RuntimeError) as exc:
            last_error = exc
            if attempt < 3:
                time.sleep(2 ** attempt)
    raise RuntimeError(f"Request failed: {path}: {last_error}")


def extract_list(payload):
    data = payload.get("data", {})
    if isinstance(data, list):
        return data
    if isinstance(data, dict):
        for key in ("list", "data", "rows", "result"):
            value = data.get(key)
            if isinstance(value, list):
                return value
    raise RuntimeError("Unexpected LBank response shape: " + json.dumps(payload)[:1200])


def classify(row):
    base = str(row.get("baseCoin") or "").upper()
    alias = str(row.get("symbolName") or "").upper()
    symbol = str(row.get("symbol") or "").upper()
    text = " ".join((base, alias, symbol))
    tokens = set(re.findall(r"[A-Z0-9]+", text))
    if tokens & METAL or any(x in text for x in ("GOLD", "SILVER", "PLATINUM", "PALLADIUM")):
        return "Metal", "symbol/alias hint"
    if tokens & COMMODITY or any(x in text for x in ("CRUDE OIL", "NATURAL GAS", "WHEAT", "CORN")):
        return "Commodity", "symbol/alias hint"
    if tokens & INDEX or any(x in text for x in ("INDEX", "S&P 500", "DOW JONES")):
        return "Index", "symbol/alias hint"
    if tokens & FOREX and str(row.get("quoteCoin") or "").upper() in {"USDT", "USDC"}:
        return "Forex", "base-currency hint; verify underlying"
    # No reliable stock-vs-crypto inference from a ticker string alone.
    return "Unknown", "LBank instrument response does not expose a documented asset-class field"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    print("Requesting all LBank linear futures instruments...")
    instruments_payload = request_json("/api/v3/market/symbols", {"category": "linear"})
    instruments = extract_list(instruments_payload)
    print(f"Instrument metadata returned: {len(instruments)}")

    print("Requesting all LBank linear futures tickers...")
    tickers_payload = request_json("/api/v3/market/tickers-full", {"category": "linear"})
    tickers = extract_list(tickers_payload)
    print(f"Ticker records returned: {len(tickers)}")

    ticker_by_symbol = {}
    for ticker in tickers:
        symbol = str(ticker.get("s") or ticker.get("symbol") or "").upper()
        if symbol:
            ticker_by_symbol[symbol] = ticker

    rows = []
    for instrument in instruments:
        symbol = str(instrument.get("symbol") or "").upper()
        ticker = ticker_by_symbol.get(symbol, {})
        asset_type, classification_basis = classify(instrument)
        rows.append({
            "symbol": symbol,
            "symbol_name": instrument.get("symbolName", ""),
            "base_coin": instrument.get("baseCoin", ""),
            "quote_coin": instrument.get("quoteCoin", ""),
            "asset_type": asset_type,
            "classification_basis": classification_basis,
            "market_category": instrument.get("category", "linear"),
            "instrument_status": instrument.get("status", ""),
            "trading_state": instrument.get("state", ""),
            "price_precision": instrument.get("pricePrecision", ""),
            "quantity_precision": instrument.get("quantityPrecision", ""),
            "min_order_qty": instrument.get("minOrderQty", ""),
            "max_order_qty": instrument.get("maxOrderQty", ""),
            "last_price": ticker.get("c", ticker.get("lastPrice", "")),
            "open_24h": ticker.get("o", ticker.get("openPrice24", "")),
            "high_24h": ticker.get("h", ticker.get("highestPrice24", "")),
            "low_24h": ticker.get("l", ticker.get("lowestPrice24", "")),
            "volume_24h": ticker.get("v", ticker.get("volume24", "")),
            "turnover_24h": ticker.get("u", ticker.get("turnover24", "")),
            "change_24h_pct": ticker.get("p", ticker.get("price24hPcnt", "")),
            "bid": ticker.get("b", ticker.get("bid1Price", "")),
            "bid_size": ticker.get("bs", ticker.get("bid1Size", "")),
            "ask": ticker.get("a", ticker.get("ask1Price", "")),
            "ask_size": ticker.get("as", ticker.get("ask1Size", "")),
            "index_price": ticker.get("i", ticker.get("indexPrice", "")),
            "mark_price": ticker.get("m", ticker.get("markPrice", "")),
            "funding_rate": ticker.get("f", ticker.get("fundingRate", "")),
            "funding_interval_hours": ticker.get("fi", ticker.get("fundingRateInterval", "")),
            "next_funding_time_ms": ticker.get("n", ticker.get("nextFundingRateTime", "")),
            "open_interest": ticker.get("oi", ticker.get("openInterest", "")),
            "ticker_timestamp_ms": ticker.get("t", ticker.get("ts", "")),
            "ticker_found": bool(ticker),
        })

    rows.sort(key=lambda r: (r["asset_type"], r["symbol"]))
    fields = list(rows[0].keys()) if rows else []
    csv_path = OUT / "lbank_linear_futures_all_symbols.csv"
    json_path = OUT / "lbank_linear_futures_all_symbols.json"
    with csv_path.open("w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=fields)
        writer.writeheader()
        writer.writerows(rows)

    counts = {}
    for row in rows:
        counts[row["asset_type"]] = counts.get(row["asset_type"], 0) + 1
    report = {
        "source": "LBank public API v3",
        "category": "linear",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "instrument_count": len(instruments),
        "ticker_count": len(tickers),
        "matched_ticker_count": sum(1 for r in rows if r["ticker_found"]),
        "asset_type_counts": counts,
        "classification_warning": "Asset class is not a documented field in the instrument endpoint. Metal/Commodity/Index/Forex labels are conservative symbol/alias hints; Unknown must not be interpreted as Crypto or Stock.",
        "instruments": rows,
        "raw_instruments_response": instruments_payload,
        "raw_tickers_response": tickers_payload,
    }
    json_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("Asset type counts:")
    for key, value in sorted(counts.items()):
        print(f"  {key}: {value}")
    print(f"Matched tickers: {report['matched_ticker_count']} / {len(rows)}")
    print(f"Saved: {csv_path} and {json_path}")
    if not rows:
        sys.exit("LBank returned zero instruments; report is empty.")


if __name__ == "__main__":
    main()
