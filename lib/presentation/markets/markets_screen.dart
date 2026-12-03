import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive_layout.dart';
import '../../data/services/mock_market_feed.dart';
import '../order_ticket/order_ticket_sheet.dart';
import '../shared_widgets/stock_list_tile.dart';

/// Feature 2: Live 10-stock NSE overview with granular per-symbol updates and
/// an isolated live market-breadth indicator.
class MarketsScreen extends ConsumerWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(marketFeedProvider);
    final symbols = feed.symbols;
    final notifiers = [for (final s in symbols) feed.notifierFor(s)];

    return ResponsiveLayout(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NSE Live Equities',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Tap any stock to place a Buy / Sell order',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge(notifiers),
                  builder: (context, _) {
                    int gainers = 0;
                    int losers = 0;
                    for (final s in symbols) {
                      final delta = feed.currentTick(s).changePaise;
                      if (delta > 0) {
                        gainers++;
                      } else if (delta < 0) {
                        losers++;
                      }
                    }

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.cardBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$gainers▲',
                            style: AppTheme.tabularStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.profitGreen,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$losers▼',
                            style: AppTheme.tabularStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.lossRed,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
              itemCount: symbols.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final symbol = symbols[index];
                return StockListTile(
                  key: ValueKey(symbol),
                  symbol: symbol,
                  showAvatar: true,
                  tickListenable: feed.notifierFor(symbol),
                  onTap: () => OrderTicketSheet.show(context, symbol: symbol),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
