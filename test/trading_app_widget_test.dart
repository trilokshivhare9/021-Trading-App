import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app_021/app.dart';
import 'package:trading_app_021/core/storage/local_storage_service.dart';
import 'package:trading_app_021/data/services/mock_market_feed.dart';

void main() {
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

  testWidgets('granular price tick updates only targeted row and buys end-to-end',
      (tester) async {
    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle();

    // Initial Markets screen renders stocks and default wallet balance
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('₹1,285.40'), findsOneWidget);
    expect(find.text('₹1,00,000.00'), findsOneWidget);

    // Tick RELIANCE price and verify live update
    testFeed.setPriceForTest('RELIANCE', 130000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('₹1,300.00'), findsOneWidget);

    // Tap RELIANCE to open OrderTicketSheet
    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();

    expect(find.text('Estimated Order Value'), findsOneWidget);
    expect(find.text('BUY RELIANCE'), findsOneWidget);

    // Tap +5 chip -> qty becomes 6 -> total = 6 * 130000 = ₹7,800.00
    await tester.tap(find.text('+5'));
    await tester.pump();
    expect(find.text('₹7,800.00'), findsOneWidget);

    // Execute Buy
    await tester.tap(find.text('BUY RELIANCE'));
    await tester.pumpAndSettle();

    // Navigates to OrderConfirmScreen
    expect(find.text('Order Executed'), findsOneWidget);
    expect(find.text('6 shares'), findsOneWidget);
    expect(find.text('₹92,200.00'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Switch to Holdings tab and verify live portfolio summary
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();

    expect(find.text('Portfolio Valuation'), findsOneWidget);
    expect(find.text('6 Qty • Avg ₹1,300.00'), findsOneWidget);

    // Move RELIANCE up by ₹50.00 -> total P&L = +₹300.00
    testFeed.setPriceForTest('RELIANCE', 135000);
    await tester.pump();
    expect(find.text('+₹300.00'), findsOneWidget);

    // Switch to Orders tab and verify ledger entry
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Executed Order Ledger'), findsOneWidget);
    expect(find.text('BUY'), findsOneWidget);
    expect(find.text('RELIANCE'), findsOneWidget);
  });

  testWidgets('Holdings empty state Explore Markets button navigates to Markets',
      (tester) async {
    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();

    expect(find.text('No Holdings Yet'), findsOneWidget);
    await tester.tap(find.text('Explore Markets'));
    await tester.pumpAndSettle();

    expect(find.text('NSE Live Equities'), findsOneWidget);
  });

  testWidgets('Order ticket inline validation blocks invalid and oversized orders',
      (tester) async {
    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('RELIANCE'));
    await tester.pumpAndSettle();

    // Enter 0 -> inline validation message
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(
      find.text('Enter a valid whole number quantity (min 1)'),
      findsOneWidget,
    );

    // Enter 100 -> exceeds ₹1,00,000.00 balance
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    expect(find.textContaining('Insufficient balance.'), findsOneWidget);

    // Switch to SELL -> 0 shares held
    await tester.tap(find.text('SELL'));
    await tester.pump();
    expect(find.text('Insufficient holdings. You hold 0 shares'), findsOneWidget);
  });

  testWidgets('Tick Rate Sheet adjusts feed rate presets', (tester) async {
    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tick Rate Control (4/s)'));
    await tester.pumpAndSettle();

    expect(find.text('Market Tick Rate'), findsOneWidget);
    await tester.tap(find.text('Stress Test (60/s)'));
    await tester.pump();

    expect(testFeed.ticksPerSecond, 60);
    expect(find.text('60 ticks/s'), findsOneWidget);
    testFeed.stop();
  });

  testWidgets('Watchlist tab creates, toggles stocks, and handles empty state',
      (tester) async {
    await tester.pumpWidget(await buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();

    expect(find.text('My Watchlist (4)'), findsOneWidget);
    expect(find.text('RELIANCE'), findsWidgets);

    // Create a new watchlist
    await tester.tap(find.byTooltip('Create Watchlist'));
    await tester.pumpAndSettle();

    // Blank submission shows inline validation error
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(find.text('Watchlist name cannot be empty'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Nifty IT');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Nifty IT is Empty'), findsOneWidget);

    // Open Add Stocks sheet and toggle TCS
    await tester.tap(find.text('Add Stocks'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('picker_TCS')));
    await tester.pump();

    await tester.tap(find.text('Done').last);
    await tester.pumpAndSettle();

    expect(find.text('Nifty IT (1)'), findsOneWidget);
  });
}

