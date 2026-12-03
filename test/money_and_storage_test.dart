import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_021/core/constants/stocks_seed.dart';
import 'package:trading_app_021/core/storage/local_storage_service.dart';
import 'package:trading_app_021/core/utils/money_utils.dart';
import 'package:trading_app_021/data/services/mock_market_feed.dart';
import 'package:trading_app_021/domain/models/order_model.dart';

void main() {
  group('MoneyUtils exact integer-paise math', () {
    test('formats Indian Rupee strings with exact paise and grouping', () {
      expect(MoneyUtils.formatPaise(128540), '₹1,285.40');
      expect(MoneyUtils.formatPaise(10000000), '₹1,00,000.00');
      expect(MoneyUtils.formatPaise(0), '₹0.00');
      expect(MoneyUtils.formatPaise(5), '₹0.05');
      expect(MoneyUtils.formatPaise(-1210), '-₹12.10');
      expect(MoneyUtils.formatPaise(4250, showSign: true), '+₹42.50');
      expect(MoneyUtils.formatPaise(-4250, showSign: true), '-₹42.50');
    });

    test('computes order value and weighted average cost accurately', () {
      expect(
        MoneyUtils.calculateOrderTotalPaise(quantity: 12, pricePaise: 128540),
        1542480,
      );

      // Buy 10 @ ₹100.00, then Buy 10 @ ₹120.00 => Avg ₹110.00
      expect(
        MoneyUtils.calculateWeightedAvgCostPaise(
          oldQty: 10,
          oldAvgCostPaise: 10000,
          buyQty: 10,
          execPricePaise: 12000,
        ),
        11000,
      );

      // Odd division uses floor integer division (~/)
      expect(
        MoneyUtils.calculateWeightedAvgCostPaise(
          oldQty: 2,
          oldAvgCostPaise: 10000,
          buyQty: 1,
          execPricePaise: 10002,
        ),
        10000,
      );

      // Guard against zero invested capital
      expect(
        MoneyUtils.calculatePnlPercent(pnlPaise: 0, investedPaise: 0),
        0.0,
      );
    });
  });

  group('Persistence & trade execution via Riverpod + SharedPreferences', () {
    late MockMarketFeed testFeed;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      testFeed = MockMarketFeed(autoStart: false);
    });

    tearDown(() {
      testFeed.dispose();
    });

    Future<ProviderContainer> createContainer() async {
      final prefs = await SharedPreferences.getInstance();
      return ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          marketFeedProvider.overrideWithValue(testFeed),
        ],
      );
    }

    test('initializes default wallet, watchlist, holdings, and orders',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      expect(container.read(walletProvider), kDefaultWalletBalancePaise);
      final watchlists = container.read(watchlistsProvider);
      expect(watchlists.length, 1);
      expect(watchlists.first.name, kDefaultWatchlistName);
      expect(watchlists.first.symbols, kDefaultWatchlistSymbols);
      expect(container.read(holdingsProvider), isEmpty);
      expect(container.read(ordersProvider), isEmpty);
    });

    test('persists watchlist create, rename, reorder, remove, and delete all',
        () async {
      final container = await createContainer();

      final wlNotifier = container.read(watchlistsProvider.notifier);
      expect(await wlNotifier.createWatchlist('   '), isNull);

      final created = await wlNotifier.createWatchlist('  Banks  ');
      expect(created, isNotNull);
      expect(created!.name, 'Banks');

      await wlNotifier.toggleSymbol(created.id, 'HDFCBANK');
      await wlNotifier.toggleSymbol(created.id, 'ICICIBANK');
      await wlNotifier.toggleSymbol(created.id, 'AXISBANK');

      // Move index 0 ('HDFCBANK') to end (onReorderItem passes newIndex = 2)
      await wlNotifier.reorderSymbols(created.id, 0, 2);
      var reloadedWl = container
          .read(watchlistsProvider)
          .firstWhere((w) => w.id == created.id);
      expect(reloadedWl.symbols, ['ICICIBANK', 'AXISBANK', 'HDFCBANK']);

      await wlNotifier.renameWatchlist(created.id, 'Top Banks');
      await wlNotifier.removeSymbol(created.id, 'AXISBANK');
      container.dispose();

      // Re-instantiate fresh ProviderContainer reading same SharedPreferences
      final container2 = await createContainer();
      addTearDown(container2.dispose);
      reloadedWl = container2
          .read(watchlistsProvider)
          .firstWhere((w) => w.id == created.id);
      expect(reloadedWl.name, 'Top Banks');
      expect(reloadedWl.symbols, ['ICICIBANK', 'HDFCBANK']);

      // Deleting all watchlists remains empty across restart
      for (final wl in List.of(container2.read(watchlistsProvider))) {
        await container2.read(watchlistsProvider.notifier).deleteWatchlist(wl.id);
      }
      expect(container2.read(watchlistsProvider), isEmpty);

      final container3 = await createContainer();
      addTearDown(container3.dispose);
      expect(container3.read(watchlistsProvider), isEmpty);
    });

    test('executes buy & sell orders with validation and persists across reload',
        () async {
      final container = await createContainer();
      final tradeService = container.read(tradeExecutionServiceProvider);

      // Buy 10 RELIANCE @ 128540 = 1285400 paise
      final buy1 = await tradeService.executeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        quantity: 10,
      );
      expect(buy1.isSuccess, isTrue);
      expect(container.read(walletProvider), 10000000 - 1285400);

      // Price moves up to 130000; buy 10 more -> weighted avg 129270
      testFeed.setPriceForTest('RELIANCE', 130000);
      final buy2 = await tradeService.executeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        quantity: 10,
      );
      expect(buy2.isSuccess, isTrue);

      var holdings = container.read(holdingsProvider);
      expect(holdings.length, 1);
      expect(holdings.first.quantity, 20);
      expect(holdings.first.avgCostPaise, 129270);

      // Oversized buy fails validation
      final badBuy = await tradeService.executeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        quantity: 100,
      );
      expect(badBuy.isSuccess, isFalse);
      expect(badBuy.errorMessage, contains('Insufficient balance'));

      // Oversized sell fails validation
      final badSell = await tradeService.executeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        quantity: 25,
      );
      expect(badSell.isSuccess, isFalse);
      expect(badSell.errorMessage, contains('Insufficient holdings'));

      // Partial sell preserves avgCostPaise
      final sell1 = await tradeService.executeOrder(
        symbol: 'RELIANCE',
        side: OrderSide.sell,
        quantity: 5,
      );
      expect(sell1.isSuccess, isTrue);
      holdings = container.read(holdingsProvider);
      expect(holdings.first.quantity, 15);
      expect(holdings.first.avgCostPaise, 129270);

      final expectedWallet = container.read(walletProvider);
      container.dispose();

      // Reload from SharedPreferences
      final container2 = await createContainer();
      addTearDown(container2.dispose);
      expect(container2.read(walletProvider), expectedWallet);
      expect(container2.read(holdingsProvider).first.quantity, 15);
      expect(container2.read(ordersProvider).length, 3);

      // Sell remaining 15 removes holding
      final sell2 = await container2
          .read(tradeExecutionServiceProvider)
          .executeOrder(
            symbol: 'RELIANCE',
            side: OrderSide.sell,
            quantity: 15,
          );
      expect(sell2.isSuccess, isTrue);
      expect(container2.read(holdingsProvider), isEmpty);
    });
  });
}

