import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/stocks_seed.dart';
import '../../domain/models/stock_tick.dart';

/// Singleton live market data generator acting as the single source of truth
/// for all 10 NSE stocks.
///
/// Each stock symbol has its own dedicated [ValueNotifier<StockTick>] so UI
/// rows can subscribe granularly without rebuilding unrelated rows or lists.
class MockMarketFeed {
  MockMarketFeed({
    bool autoStart = true,
    Random? random,
  }) : _random = random ?? Random() {
    final now = DateTime.now();
    _tickNotifiers = {
      for (final stock in kStocksSeed)
        stock.symbol: ValueNotifier<StockTick>(
          StockTick(
            symbol: stock.symbol,
            name: stock.name,
            openPaise: stock.openPaise,
            ltpPaise: stock.openPaise,
            prevLtpPaise: stock.openPaise,
            timestamp: now,
          ),
        ),
    };
    _symbols = kStocksSeed.map((s) => s.symbol).toList(growable: false);

    if (autoStart) {
      start();
    }
  }

  /// Shared singleton instance used across the application.
  static final MockMarketFeed instance = MockMarketFeed();

  final Random _random;
  late final Map<String, ValueNotifier<StockTick>> _tickNotifiers;
  late final List<String> _symbols;

  final ValueNotifier<int> _ticksPerSecondNotifier = ValueNotifier<int>(4);
  Timer? _timer;
  double _tickAccumulator = 0.0;

  /// All tracked NSE symbols in canonical seed order.
  List<String> get symbols => _symbols;

  /// Current configured aggregate tick rate (ticks/sec across all stocks).
  int get ticksPerSecond => _ticksPerSecondNotifier.value;

  /// Listenable tick rate for lightweight UI controls/badges.
  ValueListenable<int> get ticksPerSecondListenable => _ticksPerSecondNotifier;

  /// Returns the granular [ValueListenable<StockTick>] for [symbol].
  ValueListenable<StockTick> notifierFor(String symbol) {
    final notifier = _tickNotifiers[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    return notifier;
  }

  /// Synchronously reads the latest [StockTick] for [symbol].
  StockTick currentTick(String symbol) => notifierFor(symbol).value;

  /// Starts or restarts the periodic market tick timer.
  void start() {
    _scheduleTimer();
  }

  /// Stops the periodic market tick timer without disposing notifiers.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Updates the global tick frequency (`1` to `100` ticks/sec) and
  /// re-schedules the feed timer immediately.
  void setTicksPerSecond(int rate) {
    final clamped = rate.clamp(1, 100);
    if (_ticksPerSecondNotifier.value == clamped && _timer != null) {
      return;
    }
    _ticksPerSecondNotifier.value = clamped;
    _tickAccumulator = 0.0;
    _scheduleTimer();
  }

  void _scheduleTimer() {
    _timer?.cancel();
    final rate = _ticksPerSecondNotifier.value;

    // For rates up to 50 ticks/sec, fire directly at the exact per-tick
    // period. Above 50 ticks/sec, cap timer cadence at 16ms (~60Hz frame
    // pacing) and batch smoothly via an accumulator to avoid timer saturation.
    if (rate <= 50) {
      final intervalMs = (1000 / rate).round().clamp(20, 1000);
      _timer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
        _emitRandomTick();
      });
    } else {
      const int frameMs = 16;
      _timer = Timer.periodic(const Duration(milliseconds: frameMs), (_) {
        _tickAccumulator += (rate * frameMs) / 1000.0;
        final int count = _tickAccumulator.floor();
        _tickAccumulator -= count;
        for (int i = 0; i < count; i++) {
          _emitRandomTick();
        }
      });
    }
  }

  void _emitRandomTick() {
    final symbol = _symbols[_random.nextInt(_symbols.length)];
    final notifier = _tickNotifiers[symbol]!;
    final current = notifier.value;

    // Random movement between -0.45% and +0.45% of current LTP, minimum 5 paise.
    final double percentMove = (_random.nextDouble() * 0.009) - 0.0045;
    final int rawDelta = (current.ltpPaise * percentMove).round();
    final int sign = rawDelta == 0
        ? (_random.nextBool() ? 1 : -1)
        : (rawDelta > 0 ? 1 : -1);
    final int magnitude = max(5, rawDelta.abs());
    final int nextLtp = max(100, current.ltpPaise + (sign * magnitude));

    notifier.value = current.copyWith(
      prevLtpPaise: current.ltpPaise,
      ltpPaise: nextLtp,
      timestamp: DateTime.now(),
    );
  }

  /// Deterministic helper for testing or manual price injection.
  void setPriceForTest(String symbol, int newLtpPaise) {
    final notifier = _tickNotifiers[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    final current = notifier.value;
    notifier.value = current.copyWith(
      prevLtpPaise: current.ltpPaise,
      ltpPaise: max(100, newLtpPaise),
      timestamp: DateTime.now(),
    );
  }

  /// Disposes internal resources (only intended for isolated test instances).
  void dispose() {
    stop();
    _ticksPerSecondNotifier.dispose();
    for (final notifier in _tickNotifiers.values) {
      notifier.dispose();
    }
  }
}

/// Riverpod provider exposing the [MockMarketFeed] singleton.
final marketFeedProvider = Provider<MockMarketFeed>((ref) {
  return MockMarketFeed.instance;
});

