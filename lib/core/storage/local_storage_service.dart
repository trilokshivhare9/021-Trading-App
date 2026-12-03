import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/services/mock_market_feed.dart';
import '../../domain/models/holding_model.dart';
import '../../domain/models/order_model.dart';
import '../../domain/models/watchlist_model.dart';
import '../constants/stocks_seed.dart';
import '../utils/money_utils.dart';

/// Persistence layer backed by [SharedPreferences] storing all user state
/// (wallet balance in paise, watchlists, holdings, and orders) as JSON.
class LocalStorageService {
  LocalStorageService(this._prefs);

  final SharedPreferences _prefs;

  static const String _walletKey = '021_wallet_balance_paise';
  static const String _watchlistsKey = '021_watchlists_json';
  static const String _holdingsKey = '021_holdings_json';
  static const String _ordersKey = '021_orders_json';

  /// Loads wallet balance in paise, defaulting to ₹1,00,000.00 on first launch.
  int loadWalletBalancePaise() {
    if (!_prefs.containsKey(_walletKey)) {
      _prefs.setInt(_walletKey, kDefaultWalletBalancePaise);
      return kDefaultWalletBalancePaise;
    }
    return _prefs.getInt(_walletKey) ?? kDefaultWalletBalancePaise;
  }

  Future<void> saveWalletBalancePaise(int balancePaise) async {
    await _prefs.setInt(_walletKey, balancePaise);
  }

  /// Loads persisted watchlists. Seeds the default watchlist only when no
  /// watchlists key has ever been persisted (so deleting all lists stays empty).
  List<WatchlistModel> loadWatchlists() {
    if (!_prefs.containsKey(_watchlistsKey)) {
      final defaults = [
        WatchlistModel(
          id: kDefaultWatchlistId,
          name: kDefaultWatchlistName,
          symbols: kDefaultWatchlistSymbols,
        ),
      ];
      saveWatchlists(defaults);
      return defaults;
    }

    final raw = _prefs.getString(_watchlistsKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => WatchlistModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveWatchlists(List<WatchlistModel> watchlists) async {
    final encoded = jsonEncode(watchlists.map((w) => w.toJson()).toList());
    await _prefs.setString(_watchlistsKey, encoded);
  }

  /// Loads persisted holdings (empty list on first launch).
  List<HoldingModel> loadHoldings() {
    final raw = _prefs.getString(_holdingsKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => HoldingModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHoldings(List<HoldingModel> holdings) async {
    final encoded = jsonEncode(holdings.map((h) => h.toJson()).toList());
    await _prefs.setString(_holdingsKey, encoded);
  }

  /// Loads persisted order ledger sorted newest-first.
  List<OrderModel> loadOrders() {
    final raw = _prefs.getString(_ordersKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => OrderModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOrders(List<OrderModel> orders) async {
    final encoded = jsonEncode(orders.map((o) => o.toJson()).toList());
    await _prefs.setString(_ordersKey, encoded);
  }
}

/// Must be overridden in `main()` with the pre-initialized [SharedPreferences].
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider must be overridden before runApp()',
  );
});

final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService(ref.watch(sharedPreferencesProvider));
});

/// Active bottom navigation tab index (`0=Markets`, `1=Watchlist`,
/// `2=Holdings`, `3=Orders`).
class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void selectTab(int index) {
    state = index;
  }
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(
  SelectedTabNotifier.new,
);

/// Wallet balance state in integer paise.
class WalletNotifier extends Notifier<int> {
  @override
  int build() {
    return ref.read(localStorageServiceProvider).loadWalletBalancePaise();
  }

  Future<void> setBalancePaise(int newBalancePaise) async {
    state = newBalancePaise;
    await ref
        .read(localStorageServiceProvider)
        .saveWalletBalancePaise(newBalancePaise);
  }
}

final walletProvider = NotifierProvider<WalletNotifier, int>(
  WalletNotifier.new,
);

/// Multi-watchlist state with immediate persistence on every mutation.
class WatchlistsNotifier extends Notifier<List<WatchlistModel>> {
  @override
  List<WatchlistModel> build() {
    return ref.read(localStorageServiceProvider).loadWatchlists();
  }

  Future<void> _persist(List<WatchlistModel> next) async {
    state = next;
    await ref.read(localStorageServiceProvider).saveWatchlists(next);
  }

  /// Creates a new watchlist with a validated non-empty trimmed name.
  Future<WatchlistModel?> createWatchlist(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;

    final created = WatchlistModel(
      id: 'wl_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      symbols: const [],
    );
    await _persist([...state, created]);
    return created;
  }

  /// Renames an existing watchlist if [rawName] is non-empty after trimming.
  Future<bool> renameWatchlist(String watchlistId, String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return false;

    final next = [
      for (final wl in state)
        if (wl.id == watchlistId) wl.copyWith(name: trimmed) else wl,
    ];
    await _persist(next);
    return true;
  }

  /// Deletes a watchlist by [watchlistId].
  Future<void> deleteWatchlist(String watchlistId) async {
    final next = state.where((wl) => wl.id != watchlistId).toList();
    await _persist(next);
  }

  /// Toggles [symbol] membership in [watchlistId].
  Future<void> toggleSymbol(String watchlistId, String symbol) async {
    final next = [
      for (final wl in state)
        if (wl.id == watchlistId)
          wl.copyWith(
            symbols: wl.symbols.contains(symbol)
                ? wl.symbols.where((s) => s != symbol).toList()
                : [...wl.symbols, symbol],
          )
        else
          wl,
    ];
    await _persist(next);
  }

  /// Removes [symbol] from [watchlistId].
  Future<void> removeSymbol(String watchlistId, String symbol) async {
    final next = [
      for (final wl in state)
        if (wl.id == watchlistId)
          wl.copyWith(
            symbols: wl.symbols.where((s) => s != symbol).toList(),
          )
        else
          wl,
    ];
    await _persist(next);
  }

  /// Reorders symbols within [watchlistId] following Flutter's
  /// `ReorderableListView.onReorderItem` index semantics (`newIndex` is already
  /// adjusted for removing [oldIndex]).
  Future<void> reorderSymbols(
    String watchlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final index = state.indexWhere((wl) => wl.id == watchlistId);
    if (index == -1) return;

    final current = state[index];
    final updatedSymbols = List<String>.from(current.symbols);
    if (oldIndex < 0 || oldIndex >= updatedSymbols.length) return;

    final moved = updatedSymbols.removeAt(oldIndex);
    final int targetIndex = newIndex.clamp(0, updatedSymbols.length);
    updatedSymbols.insert(targetIndex, moved);

    final next = List<WatchlistModel>.from(state);
    next[index] = current.copyWith(symbols: updatedSymbols);
    await _persist(next);
  }
}

final watchlistsProvider =
    NotifierProvider<WatchlistsNotifier, List<WatchlistModel>>(
  WatchlistsNotifier.new,
);

/// Portfolio holdings state persisted across app restarts.
class HoldingsNotifier extends Notifier<List<HoldingModel>> {
  @override
  List<HoldingModel> build() {
    return ref.read(localStorageServiceProvider).loadHoldings();
  }

  Future<void> _persist(List<HoldingModel> next) async {
    state = next;
    await ref.read(localStorageServiceProvider).saveHoldings(next);
  }

  /// Applies a filled buy trade using exact integer weighted average cost.
  Future<void> applyBuy({
    required String symbol,
    required int quantity,
    required int execPricePaise,
  }) async {
    final idx = state.indexWhere((h) => h.symbol == symbol);
    final next = List<HoldingModel>.from(state);

    if (idx == -1) {
      next.add(
        HoldingModel(
          symbol: symbol,
          quantity: quantity,
          avgCostPaise: execPricePaise,
        ),
      );
    } else {
      final existing = next[idx];
      final newAvgCost = MoneyUtils.calculateWeightedAvgCostPaise(
        oldQty: existing.quantity,
        oldAvgCostPaise: existing.avgCostPaise,
        buyQty: quantity,
        execPricePaise: execPricePaise,
      );
      next[idx] = existing.copyWith(
        quantity: existing.quantity + quantity,
        avgCostPaise: newAvgCost,
      );
    }

    await _persist(next);
  }

  /// Applies a filled sell trade, preserving [avgCostPaise] and removing the
  /// position when quantity reaches zero.
  Future<void> applySell({
    required String symbol,
    required int quantity,
  }) async {
    final idx = state.indexWhere((h) => h.symbol == symbol);
    if (idx == -1) return;

    final existing = state[idx];
    final remainingQty = existing.quantity - quantity;
    final next = List<HoldingModel>.from(state);

    if (remainingQty <= 0) {
      next.removeAt(idx);
    } else {
      next[idx] = existing.copyWith(quantity: remainingQty);
    }

    await _persist(next);
  }
}

final holdingsProvider =
    NotifierProvider<HoldingsNotifier, List<HoldingModel>>(
  HoldingsNotifier.new,
);

/// Persisted order execution ledger (newest first).
class OrdersNotifier extends Notifier<List<OrderModel>> {
  @override
  List<OrderModel> build() {
    return ref.read(localStorageServiceProvider).loadOrders();
  }

  Future<void> addOrder(OrderModel order) async {
    final next = [order, ...state];
    state = next;
    await ref.read(localStorageServiceProvider).saveOrders(next);
  }
}

final ordersProvider = NotifierProvider<OrdersNotifier, List<OrderModel>>(
  OrdersNotifier.new,
);

/// Result of attempting to execute a buy/sell market order.
class OrderExecutionResult {
  const OrderExecutionResult._({
    this.order,
    this.errorMessage,
    this.updatedBalancePaise,
  });

  const OrderExecutionResult.success({
    required OrderModel order,
    required int updatedBalancePaise,
  }) : this._(
          order: order,
          updatedBalancePaise: updatedBalancePaise,
        );

  const OrderExecutionResult.failure(String message)
      : this._(errorMessage: message);

  final OrderModel? order;
  final String? errorMessage;
  final int? updatedBalancePaise;

  bool get isSuccess => order != null;
}

/// Validates and executes buy/sell market orders against live feed LTP,
/// atomically updating wallet, holdings, and orders in [SharedPreferences].
class TradeExecutionService {
  TradeExecutionService(this._ref);

  final Ref _ref;

  Future<OrderExecutionResult> executeOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) async {
    if (quantity < 1) {
      return const OrderExecutionResult.failure(
        'Enter a valid whole number quantity (min 1)',
      );
    }

    final feed = _ref.read(marketFeedProvider);
    final execPricePaise = feed.notifierFor(symbol).value.ltpPaise;
    final totalPaise = MoneyUtils.calculateOrderTotalPaise(
      quantity: quantity,
      pricePaise: execPricePaise,
    );

    final walletBalancePaise = _ref.read(walletProvider);
    final holdings = _ref.read(holdingsProvider);
    final existingHolding = holdings.cast<HoldingModel?>().firstWhere(
          (h) => h?.symbol == symbol,
          orElse: () => null,
        );
    final heldQty = existingHolding?.quantity ?? 0;

    if (side == OrderSide.buy) {
      if (totalPaise > walletBalancePaise) {
        return OrderExecutionResult.failure(
          'Insufficient balance. Need ${MoneyUtils.formatPaise(totalPaise)}, '
          'available ${MoneyUtils.formatPaise(walletBalancePaise)}',
        );
      }

      final updatedBalance = walletBalancePaise - totalPaise;
      await _ref.read(walletProvider.notifier).setBalancePaise(updatedBalance);
      await _ref.read(holdingsProvider.notifier).applyBuy(
            symbol: symbol,
            quantity: quantity,
            execPricePaise: execPricePaise,
          );

      final order = OrderModel(
        id: 'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}',
        symbol: symbol,
        side: side,
        quantity: quantity,
        execPricePaise: execPricePaise,
        totalPaise: totalPaise,
        timestamp: DateTime.now(),
      );
      await _ref.read(ordersProvider.notifier).addOrder(order);

      return OrderExecutionResult.success(
        order: order,
        updatedBalancePaise: updatedBalance,
      );
    } else {
      if (heldQty == 0 || quantity > heldQty) {
        return OrderExecutionResult.failure(
          'Insufficient holdings. You hold $heldQty ${heldQty == 1 ? 'share' : 'shares'}',
        );
      }

      final updatedBalance = walletBalancePaise + totalPaise;
      await _ref.read(walletProvider.notifier).setBalancePaise(updatedBalance);
      await _ref.read(holdingsProvider.notifier).applySell(
            symbol: symbol,
            quantity: quantity,
          );

      final order = OrderModel(
        id: 'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}',
        symbol: symbol,
        side: side,
        quantity: quantity,
        execPricePaise: execPricePaise,
        totalPaise: totalPaise,
        timestamp: DateTime.now(),
      );
      await _ref.read(ordersProvider.notifier).addOrder(order);

      return OrderExecutionResult.success(
        order: order,
        updatedBalancePaise: updatedBalance,
      );
    }
  }
}

final tradeExecutionServiceProvider = Provider<TradeExecutionService>((ref) {
  return TradeExecutionService(ref);
});
