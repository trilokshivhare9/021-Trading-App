# 021 Trading App

A high-frequency local NSE trading simulation built with Flutter (stable channel), `flutter_riverpod`, `shared_preferences`, and `intl` — with zero external backend, zero code-generation (`build_runner`), and smooth 60fps rendering under 50–100+ ticks/sec stress loads.

---

## Features

1. **Multi-Watchlist Manager (`WatchlistScreen`)**
   - Horizontal scrollable watchlist tabs with `+` create, rename, and delete actions.
   - Modal stock picker (`AddStockSheet`) displaying all 10 NSE stocks with instant toggle persistence.
   - Drag-to-reorder (`ReorderableListView.builder` with `ValueKey(symbol)`) and one-tap removal while live ticks stream uninterrupted.
   - Clean empty states when a watchlist has zero stocks or when all watchlists are deleted.

2. **Live Markets Feed & Tick Rate Stress Control (`MarketsScreen`)**
   - Streams live prices for 10 hardcoded NSE equities (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`).
   - Displays symbol, company name, live LTP (`₹`), session change (`₹` & `%`), and a 250ms emerald-green / crimson-red flash highlight on every tick.
   - Built-in **Tick Rate Control** (`TickRateSheet`) with presets (`2/s`, `10/s`, `60/s`, `100/s`) and a `1–100 ticks/sec` slider for live performance stress testing.

3. **Real-Time Buy/Sell Order Ticket (`OrderTicketSheet` & `OrderConfirmScreen`)**
   - Pre-filled modal ticket bound directly to the stock's `ValueNotifier<StockTick>` so LTP and Estimated Order Value update live while typing.
   - Whole-number-only quantity input (`FilteringTextInputFormatter.digitsOnly`) with quick-increment chips (`+1`, `+5`, `+10`, `+25`, `Max`).
   - Inline validation for invalid/zero quantities, insufficient wallet balance (Buy), and insufficient holdings (Sell), with an atomic re-validation snapshot of `execPricePaise` on submit.
   - Confirmation receipt screen (`OrderConfirmScreen`) and persistent **Orders** history ledger (`OrdersHistoryScreen`).

4. **Live Holdings & Synchronized Portfolio Valuation (`HoldingsScreen`)**
   - Top aggregate summary card subscribing to all held symbols via `Listenable.merge`, keeping Total Invested, Current Value, and Total P&L mathematically identical to the sum of individual rows at every instant.
   - Dynamic sorting (`P&L High → Low`, `Symbol A → Z`, `Current Value High → Low`) throttled at 300ms during rapid ticks so row positions stay readable without flicker.

---

## Setup & Run Instructions

```bash
flutter pub get
flutter run
```

To run static analysis and the test suite:

```bash
flutter analyze
flutter test
```

---

## Architecture & Folder Structure

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/
│   │   └── stocks_seed.dart          # 10 NSE stocks, company names, starting prices in paise
│   ├── theme/
│   │   └── app_theme.dart            # Dark financial theme, color tokens, tabular figures
│   ├── utils/
│   │   ├── money_utils.dart          # Exact integer-paise arithmetic & ₹ formatting
│   │   └── responsive_layout.dart    # Native LayoutBuilder responsive wrapper (600dp / 720dp)
│   └── storage/
│       └── local_storage_service.dart # SharedPreferences JSON persistence & Riverpod notifiers
├── domain/
│   └── models/
│       ├── stock_tick.dart           # symbol, name, openPaise, ltpPaise, prevLtpPaise, timestamp
│       ├── watchlist_model.dart      # id, name, List<String> symbols
│       ├── holding_model.dart        # symbol, quantity, avgCostPaise
│       └── order_model.dart          # id, symbol, side, quantity, execPricePaise, totalPaise, timestamp
├── data/
│   └── services/
│       └── mock_market_feed.dart     # Singleton market feed + per-symbol ValueNotifiers
└── presentation/
    ├── navigation/
    │   └── main_shell.dart           # BottomNavigationBar + persistent Available Margin AppBar
    ├── shared_widgets/
    │   ├── price_flash_badge.dart    # 250ms fade-out green/red tick flash + tabular price
    │   ├── stock_list_tile.dart      # Granular stock row (ValueListenableBuilder on price only)
    │   └── empty_state_view.dart     # Reusable empty state with CTA
    ├── markets/
    │   ├── markets_screen.dart       # Live 10-stock overview + Tick Rate badge
    │   └── tick_rate_sheet.dart      # Slider (1–100 ticks/s) + Stress Test presets
    ├── watchlist/
    │   ├── watchlist_screen.dart     # Multi-watchlist tabs, drag reorder, remove, CRUD dialogs
    │   └── add_stock_sheet.dart      # Modal picker for toggling the 10 NSE stocks
    ├── order_ticket/
    │   ├── order_ticket_sheet.dart   # Buy/Sell form, live LTP, inline validation
    │   └── order_confirm_screen.dart # Executed trade confirmation screen
    └── holdings/
        ├── holdings_screen.dart      # Aggregate valuation, throttled sorting, live P&L rows
        └── orders_history_screen.dart # Persisted order execution ledger
```

---

## High-Frequency Tick Performance (50–100+ Ticks/Sec)

1. **Per-Symbol `ValueNotifier` Isolation**: `MockMarketFeed` stores a `Map<String, ValueNotifier<StockTick>>` — one dedicated notifier per symbol. Updating `RELIANCE` notifies only widgets listening to `feed.notifierFor('RELIANCE')`.
2. **Leaf-Level `ValueListenableBuilder`**: Inside `StockListTile` and `_HoldingRow`, static fields (symbol, company name, drag handles, action buttons) sit outside `ValueListenableBuilder<StockTick>`. Only the live price/P&L badge rebuilds when that specific stock ticks.
3. **Keyed Row Identity & Off-Screen Ticker Pausing**: Every list row uses `ValueKey(symbol)` so reordering or deletions never bleed flash animations across symbols, and `MainShell` wraps inactive tabs in `TickerMode(enabled: false)` so off-screen flash animations consume zero frame budget.
4. **Frame-Paced High-Rate Batching**: Above `50 ticks/sec`, `MockMarketFeed` paces its timer at `16ms` (~60Hz) and distributes exact tick counts via a fractional accumulator so `60–100 ticks/sec` stay aligned with the UI frame budget.
5. **Tabular Numerics**: All numeric readouts enforce `FontFeature.tabularFigures()`, preventing horizontal layout jitter during rapid price updates.

---

## Exact Integer-Paise Math (Zero Floating-Point Drift)

- Every balance, price, average cost, and order total is stored strictly as an `int` in **paise** (`₹1 = 100 paise`).
- Currency strings (`₹1,285.40`, `+₹42.50`, `-₹12.10`) are formatted in `MoneyUtils.formatPaise` via exact integer division (`paise ~/ 100`) and modulo (`paise.abs() % 100`) combined with `NumberFormat('#,##,##0', 'en_IN')`.
- Weighted average cost on buys uses integer floor division:
  ```dart
  newAvgCostPaise = ((oldQty * oldAvgCostPaise) + (buyQty * execPricePaise)) ~/ (oldQty + buyQty);
  ```
- Holding P&L (`(quantity * liveLtpPaise) - (quantity * avgCostPaise)`) is computed purely in integer paise; `double` is only ever used transiently for display percentages (`changePercent`, `pnlPercent`).
