import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/stocks_seed.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../data/services/mock_market_feed.dart';
import '../../domain/models/stock_tick.dart';

/// Modal bottom sheet displaying all 10 NSE stocks so the user can toggle
/// membership in the active watchlist with instant persistence.
class AddStockSheet extends ConsumerWidget {
  const AddStockSheet({
    super.key,
    required this.watchlistId,
  });

  final String watchlistId;

  static Future<void> show(
    BuildContext context, {
    required String watchlistId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddStockSheet(watchlistId: watchlistId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watchlists = ref.watch(watchlistsProvider);
    final watchlist = watchlists.where((w) => w.id == watchlistId).firstOrNull;
    final feed = ref.watch(marketFeedProvider);

    if (watchlist == null) {
      return const SizedBox.shrink();
    }

    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.borderSubtle,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Stocks to ${watchlist.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${watchlist.symbols.length} of ${kStocksSeed.length} selected',
                        style: AppTheme.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.borderSubtle),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: kStocksSeed.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final stock = kStocksSeed[index];
                final isAdded = watchlist.symbols.contains(stock.symbol);

                return Material(
                  key: ValueKey('picker_${stock.symbol}'),
                  color: isAdded
                      ? AppTheme.primaryAccent.withValues(alpha: 0.08)
                      : AppTheme.scaffoldBackground,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      ref
                          .read(watchlistsProvider.notifier)
                          .toggleSymbol(watchlist.id, stock.symbol);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isAdded
                              ? AppTheme.primaryAccent.withValues(alpha: 0.5)
                              : AppTheme.borderSubtle,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stock.symbol,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  stock.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ValueListenableBuilder<StockTick>(
                            valueListenable: feed.notifierFor(stock.symbol),
                            builder: (context, tick, _) {
                              return Text(
                                MoneyUtils.formatPaise(tick.ltpPaise),
                                style: AppTheme.tabularStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 12),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: isAdded
                                  ? AppTheme.primaryAccent
                                  : AppTheme.cardBackground,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isAdded
                                    ? AppTheme.primaryAccent
                                    : AppTheme.borderSubtle,
                              ),
                            ),
                            child: Icon(
                              isAdded ? Icons.check_rounded : Icons.add_rounded,
                              size: 18,
                              color: isAdded
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
