import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_021/app.dart';
import 'package:trading_app_021/core/constants/stocks_seed.dart';
import 'package:trading_app_021/core/storage/local_storage_service.dart';
import 'package:trading_app_021/core/utils/money_utils.dart';
import 'package:trading_app_021/data/services/mock_market_feed.dart';
import 'package:trading_app_021/domain/models/order_model.dart';
import 'package:trading_app_021/presentation/holdings/holdings_screen.dart';
import 'package:trading_app_021/presentation/markets/markets_screen.dart';
import 'package:trading_app_021/presentation/order_ticket/order_ticket_sheet.dart';
import 'package:trading_app_021/presentation/watchlist/watchlist_screen.dart';

void main() {
  group('1. Paise Math & Average Cost Precision', () {
    test('multiple buys at decimal prices avoid floating-point drift', () {
      // Buy 2 INFY @ ₹1,865.20 (186520), then Buy 1 INFY @ ₹1,871.35 (187135)
      // ((2 * 186520) + (1 * 187135)) ~/ 3 = 560175 ~/ 3 = 186725 (₹1,867.25)
      final avgAfterSecondBuy = MoneyUtils.calculateWeightedAvgCostPaise(
        oldQty: 2,
        oldAvgCostPaise: 186520,
        buyQty: 1,
        execPricePaise: 187135,
      );
      expect(avgAfterSecondBuy, 186725);
      expect(MoneyUtils.formatPaise(avgAfterSecondBuy), '₹1,867.25');

      // Buy 2 more @ ₹1,880.10 (188010)
      // ((3 * 186725) + (2 * 188010)) ~/ 5 = (560175 + 376020) ~/ 5 = 936195 ~/ 5 = 187239
      final avgAfterThirdBuy = MoneyUtils.calculateWeightedAvgCostPaise(
        oldQty: 3,
        oldAvgCostPaise: avgAfterSecondBuy,
        buyQty: 2,
        execPricePaise: 188010,
      );
      expect(avgAfterThirdBuy, 187239);
      expect(MoneyUtils.formatPaise(avgAfterThirdBuy), '₹1,872.39');
    });
  });

  group('2. Buy/Sell Wallet, Holdings Lifecycle & Re-Validation', () {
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

    test('executes full buy/partial-sell/full-exit lifecycle and blocks invalid trades',
        () async {
      final container = await createContainer();
      final tradeService = container.read(tradeExecutionServiceProvider);

      // Buy 2 INFY @ 186520 = 373040 paise
      final buy1 = await tradeService.executeOrder(
        symbol: 'INFY',
        side: OrderSide.buy,
        quantity: 2,
      );
      expect(buy1.isSuccess, isTrue);
      expect(container.read(walletProvider), 10000000 - 373040);

      // Buy 1 more INFY @ 187135 -> avg cost 186725
      testFeed.setPriceForTest('INFY', 187135);
      final buy2 = await tradeService.executeOrder(
        symbol: 'INFY',
        side: OrderSide.buy,
        quantity: 1,
      );
      expect(buy2.isSuccess, isTrue);

      var holding = container.read(holdingsProvider).single;
      expect(holding.quantity, 3);
      expect(holding.avgCostPaise, 186725);

      // Partial sell 1 share @ 190000 preserves avgCostPaise
      testFeed.setPriceForTest('INFY', 190000);
      final sell1 = await tradeService.executeOrder(
        symbol: 'INFY',
        side: OrderSide.sell,
        quantity: 1,
      );
      expect(sell1.isSuccess, isTrue);
      holding = container.read(holdingsProvider).single;
      expect(holding.quantity, 2);
      expect(holding.avgCostPaise, 186725);

      // Reject sell above held qty
      final overSell = await tradeService.executeOrder(
        symbol: 'INFY',
        side: OrderSide.sell,
        quantity: 5,
      );
      expect(overSell.isSuccess, isFalse);
      expect(overSell.errorMessage, contains('You hold 2 shares'));

      // Reject buy above available balance (even if price ticks up at submit)
      testFeed.setPriceForTest('TCS', 412075);
      final overBuy = await tradeService.executeOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        quantity: 100,
      );
      expect(overBuy.isSuccess, isFalse);
      expect(overBuy.errorMessage, contains('Insufficient balance.'));

      // Full exit remaining 2 shares removes holding from state & storage
      final sellAll = await tradeService.executeOrder(
        symbol: 'INFY',
        side: OrderSide.sell,
        quantity: 2,
      );
      expect(sellAll.isSuccess, isTrue);
      expect(container.read(holdingsProvider), isEmpty);

      final expectedWallet =
          10000000 - 373040 - 187135 + 190000 + (2 * 190000);
      expect(container.read(walletProvider), expectedWallet);
      container.dispose();

      // Restart verification: holdings remain empty, orders & wallet persist
      final container2 = await createContainer();
      addTearDown(container2.dispose);
      expect(container2.read(holdingsProvider), isEmpty);
      expect(container2.read(walletProvider), expectedWallet);
      expect(container2.read(ordersProvider).length, 4);
    });
  });

  group('3. Single Source of Truth, UI Polish & Dynamic Sorting', () {
    late MockMarketFeed testFeed;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      testFeed = MockMarketFeed(autoStart: false);
    });

    tearDown(() {
      testFeed.dispose();
    });

    Future<Widget> buildTestApp() async {
      final prefs = await SharedPreferences.getInstance();
      return ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          marketFeedProvider.overrideWithValue(testFeed),
        ],
        child: const TradingApp(),
      );
    }

    testWidgets(
        'syncs live ticks across Markets, Watchlist, Order Ticket & Holdings, shows single tick-rate control, and fixes 1 share grammar',
        (tester) async {
      await tester.pumpWidget(await buildTestApp());
      await tester.pumpAndSettle();

      // Only ONE tick-rate control button exists (no duplicate badge in Markets)
      expect(find.text('4/s'), findsOneWidget);

      // Update RELIANCE tick and verify Markets & Watchlist both show exact LTP
      testFeed.setPriceForTest('RELIANCE', 131245);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.descendant(
          of: find.byType(MarketsScreen),
          matching: find.text('₹1,312.45'),
        ),
        findsOneWidget,
      );

      // Switch to Watchlist -> RELIANCE shows identical live LTP
      await tester.tap(find.text('Watchlist'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(WatchlistScreen),
          matching: find.text('₹1,312.45'),
        ),
        findsOneWidget,
      );

      // Open Order Ticket for RELIANCE -> ticks while open -> buy 1 share
      await tester.tap(find.text('RELIANCE'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(OrderTicketSheet),
          matching: find.text('₹1,312.45'),
        ),
        findsNWidgets(2), // Live LTP + Estimated Order Value for qty 1
      );

      testFeed.setPriceForTest('RELIANCE', 132000);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(OrderTicketSheet),
          matching: find.text('₹1,320.00'),
        ),
        findsNWidgets(2),
      );

      await tester.tap(find.text('BUY RELIANCE'));
      await tester.pumpAndSettle();

      // Singular grammar check on confirmation receipt
      expect(find.text('1 share'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Check Orders ledger singular grammar
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('1 share @ ₹1,320.00'), findsOneWidget);

      // Buy 2 shares of INFY so we have 2 holdings and can test dynamic sort
      await tester.tap(find.text('Markets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('INFY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+1'));
      await tester.pump();
      await tester.tap(find.text('BUY INFY'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Switch to Holdings
      await tester.tap(find.text('Holdings'));
      await tester.pumpAndSettle();

      // RELIANCE profit +₹100.00, INFY loss -₹200.00 -> RELIANCE should be above INFY
      testFeed.setPriceForTest('RELIANCE', 142000); // +₹100.00
      testFeed.setPriceForTest('INFY', 176520); // 2 * -₹100 = -₹200.00
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      final relianceY = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(HoldingsScreen),
              matching: find.text('RELIANCE'),
            ),
          )
          .dy;
      final infyY = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(HoldingsScreen),
              matching: find.text('INFY'),
            ),
          )
          .dy;
      expect(relianceY, lessThan(infyY));

      // Aggregate summary equals exact sum: +₹100.00 + (-₹200.00) = -₹100.00
      expect(
        find.descendant(
          of: find.byType(HoldingsScreen),
          matching: find.text('-₹100.00'),
        ),
        findsOneWidget,
      );

      // Now push INFY into +₹500.00 profit -> dynamic 300ms sort moves INFY above RELIANCE
      testFeed.setPriceForTest('INFY', 211520); // 2 * +₹250.00 = +₹500.00
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      final relianceYAfter = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(HoldingsScreen),
              matching: find.text('RELIANCE'),
            ),
          )
          .dy;
      final infyYAfter = tester
          .getTopLeft(
            find.descendant(
              of: find.byType(HoldingsScreen),
              matching: find.text('INFY'),
            ),
          )
          .dy;
      expect(infyYAfter, lessThan(relianceYAfter));
      expect(
        find.descendant(
          of: find.byType(HoldingsScreen),
          matching: find.text('+₹600.00'),
        ),
        findsOneWidget,
      );
    });
  });

  group('4. Watchlist Persistence & Reordering', () {
    late MockMarketFeed testFeed;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      testFeed = MockMarketFeed(autoStart: false);
    });

    tearDown(() {
      testFeed.dispose();
    });

    test('create, rename, reorder, remove, and persist across restarts',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final container1 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          marketFeedProvider.overrideWithValue(testFeed),
        ],
      );

      final wlNotifier = container1.read(watchlistsProvider.notifier);

      // Default watchlist starts with RELIANCE, TCS, INFY, HDFCBANK
      final defaultWl = container1.read(watchlistsProvider).first;
      expect(defaultWl.symbols, kDefaultWatchlistSymbols);

      // Drag HDFCBANK (index 3) to top (index 0)
      await wlNotifier.reorderSymbols(defaultWl.id, 3, 0);
      expect(
        container1.read(watchlistsProvider).first.symbols,
        ['HDFCBANK', 'RELIANCE', 'TCS', 'INFY'],
      );

      // Create "IT & Banks", rename to "Tech Picks", add TCS & INFY
      final created = await wlNotifier.createWatchlist('IT & Banks');
      expect(created, isNotNull);
      await wlNotifier.renameWatchlist(created!.id, 'Tech Picks');
      await wlNotifier.toggleSymbol(created.id, 'TCS');
      await wlNotifier.toggleSymbol(created.id, 'INFY');
      await wlNotifier.removeSymbol(created.id, 'INFY');
      container1.dispose();

      // Re-open fresh container and verify full persistence
      final container2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          marketFeedProvider.overrideWithValue(testFeed),
        ],
      );
      addTearDown(container2.dispose);

      final persisted = container2.read(watchlistsProvider);
      expect(persisted.length, 2);
      expect(
        persisted[0].symbols,
        ['HDFCBANK', 'RELIANCE', 'TCS', 'INFY'],
      );
      expect(persisted[1].name, 'Tech Picks');
      expect(persisted[1].symbols, ['TCS']);
    });
  });
}
