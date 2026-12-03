import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/local_storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../core/utils/responsive_layout.dart';
import '../../data/services/mock_market_feed.dart';
import '../../domain/models/holding_model.dart';
import '../../domain/models/stock_tick.dart';
import '../order_ticket/order_ticket_sheet.dart';
import '../shared_widgets/empty_state_view.dart';

enum HoldingsSortOption {
  pnlDesc('P&L (High → Low)'),
  symbolAsc('Symbol (A → Z)'),
  valueDesc('Value (High → Low)');

  const HoldingsSortOption(this.label);
  final String label;
}

/// Feature 4: Live portfolio holdings with synchronized aggregate summary,
/// per-row granular P&L updates, and 300ms-throttled dynamic sorting.
class HoldingsScreen extends ConsumerStatefulWidget {
  const HoldingsScreen({super.key});

  @override
  ConsumerState<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends ConsumerState<HoldingsScreen> {
  HoldingsSortOption _sortOption = HoldingsSortOption.pnlDesc;
  List<String> _orderedSymbols = const [];
  List<ValueListenable<StockTick>> _listeningTo = const [];
  Timer? _sortThrottleTimer;
  List<HoldingModel> _latestHoldings = const [];

  @override
  void dispose() {
    _detachListeners();
    _sortThrottleTimer?.cancel();
    super.dispose();
  }

  void _detachListeners() {
    for (final listenable in _listeningTo) {
      listenable.removeListener(_onHeldTick);
    }
    _listeningTo = const [];
  }

  void _syncSubscriptionsAndOrder(
    List<HoldingModel> holdings,
    MockMarketFeed feed,
  ) {
    final bool holdingsChanged = !listEquals(holdings, _latestHoldings);
    _latestHoldings = holdings;
    final desiredSymbols = holdings.map((h) => h.symbol).toSet();
    final currentSymbols = _orderedSymbols.toSet();

    final bool membershipChanged =
        desiredSymbols.length != currentSymbols.length ||
            !desiredSymbols.every(currentSymbols.contains);

    if (membershipChanged || _listeningTo.length != holdings.length) {
      _detachListeners();
      _listeningTo = [
        for (final h in holdings) feed.notifierFor(h.symbol),
      ];
      for (final listenable in _listeningTo) {
        listenable.addListener(_onHeldTick);
      }
      _orderedSymbols = _computeSortedSymbols(holdings, feed);
    } else if (holdingsChanged) {
      // Re-sort immediately when quantity or avg cost updates on fill.
      _orderedSymbols = _computeSortedSymbols(holdings, feed);
    }
  }

  void _onHeldTick() {
    if (!mounted || _sortOption == HoldingsSortOption.symbolAsc) return;
    if (_sortThrottleTimer?.isActive ?? false) return;

    _sortThrottleTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final feed = ref.read(marketFeedProvider);
      final nextOrder = _computeSortedSymbols(_latestHoldings, feed);
      if (!listEquals(nextOrder, _orderedSymbols)) {
        setState(() {
          _orderedSymbols = nextOrder;
        });
      }
    });
  }

  List<String> _computeSortedSymbols(
    List<HoldingModel> holdings,
    MockMarketFeed feed,
  ) {
    final sorted = List<HoldingModel>.from(holdings);
    sorted.sort((a, b) {
      switch (_sortOption) {
        case HoldingsSortOption.pnlDesc:
          final pnlA = a.pnlPaise(feed.currentTick(a.symbol).ltpPaise);
          final pnlB = b.pnlPaise(feed.currentTick(b.symbol).ltpPaise);
          final cmp = pnlB.compareTo(pnlA);
          return cmp != 0 ? cmp : a.symbol.compareTo(b.symbol);
        case HoldingsSortOption.symbolAsc:
          return a.symbol.compareTo(b.symbol);
        case HoldingsSortOption.valueDesc:
          final valA =
              a.currentValuePaise(feed.currentTick(a.symbol).ltpPaise);
          final valB =
              b.currentValuePaise(feed.currentTick(b.symbol).ltpPaise);
          final cmp = valB.compareTo(valA);
          return cmp != 0 ? cmp : a.symbol.compareTo(b.symbol);
      }
    });
    return sorted.map((h) => h.symbol).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final holdings = ref.watch(holdingsProvider);
    final feed = ref.watch(marketFeedProvider);

    if (holdings.isEmpty) {
      _detachListeners();
      _sortThrottleTimer?.cancel();
      _orderedSymbols = const [];

      return ResponsiveLayout(
        child: EmptyStateView(
          icon: Icons.pie_chart_outline_rounded,
          title: 'No Holdings Yet',
          subtitle:
              'Buy shares from Markets or Watchlist to track your live P&L and portfolio valuation here.',
          actionLabel: 'Explore Markets',
          onAction: () {
            ref.read(selectedTabProvider.notifier).selectTab(0);
          },
        ),
      );
    }

    _syncSubscriptionsAndOrder(holdings, feed);

    final Map<String, HoldingModel> holdingsBySymbol = {
      for (final h in holdings) h.symbol: h,
    };
    final List<ValueListenable<StockTick>> heldNotifiers = [
      for (final h in holdings) feed.notifierFor(h.symbol),
    ];

    return ResponsiveLayout(
      child: Column(
        children: [
          // Top Aggregate Summary Card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: AnimatedBuilder(
              animation: Listenable.merge(heldNotifiers),
              builder: (context, _) {
                int totalInvestedPaise = 0;
                int totalCurrentPaise = 0;

                for (final holding in holdings) {
                  final liveLtp = feed.currentTick(holding.symbol).ltpPaise;
                  totalInvestedPaise += holding.investedPaise;
                  totalCurrentPaise += holding.currentValuePaise(liveLtp);
                }

                final int totalPnlPaise = totalCurrentPaise - totalInvestedPaise;
                final double totalPnlPercent = MoneyUtils.calculatePnlPercent(
                  pnlPaise: totalPnlPaise,
                  investedPaise: totalInvestedPaise,
                );
                final Color pnlColor = AppTheme.pnlColor(totalPnlPaise);

                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.elevatedSurface,
                        AppTheme.cardBackground,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: totalPnlPaise == 0
                          ? AppTheme.borderSubtle
                          : pnlColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Portfolio Valuation',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: pnlColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: pnlColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (totalPnlPaise != 0)
                                  Icon(
                                    totalPnlPaise > 0
                                        ? Icons.arrow_drop_up_rounded
                                        : Icons.arrow_drop_down_rounded,
                                    size: 16,
                                    color: pnlColor,
                                  ),
                                Text(
                                  MoneyUtils.formatPercent(totalPnlPercent),
                                  style: AppTheme.tabularStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: pnlColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        MoneyUtils.formatPaise(totalCurrentPaise),
                        style: AppTheme.tabularStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppTheme.borderSubtle),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Total Invested',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  MoneyUtils.formatPaise(totalInvestedPaise),
                                  style: AppTheme.tabularStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Total P&L',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  MoneyUtils.formatPaise(
                                    totalPnlPaise,
                                    showSign: true,
                                  ),
                                  style: AppTheme.tabularStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: pnlColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Sort Chips
          SizedBox(
            height: 40,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: HoldingsSortOption.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final option = HoldingsSortOption.values[index];
                final selected = _sortOption == option;
                return ChoiceChip(
                  label: Text(option.label),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (_sortOption == option) return;
                    setState(() {
                      _sortOption = option;
                      _orderedSymbols = _computeSortedSymbols(holdings, feed);
                    });
                  },
                  selectedColor:
                      AppTheme.primaryAccent.withValues(alpha: 0.18),
                  backgroundColor: AppTheme.cardBackground,
                  side: BorderSide(
                    color: selected
                        ? AppTheme.primaryAccent
                        : AppTheme.borderSubtle,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? AppTheme.primaryAccent
                        : AppTheme.textSecondary,
                  ),
                  visualDensity: VisualDensity.compact,
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // Live Holding Rows
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: _orderedSymbols.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final symbol = _orderedSymbols[index];
                final holding = holdingsBySymbol[symbol];
                if (holding == null) return const SizedBox.shrink();

                return _HoldingRow(
                  key: ValueKey(symbol),
                  holding: holding,
                  tickListenable: feed.notifierFor(symbol),
                  onTap: () => OrderTicketSheet.show(
                    context,
                    symbol: holding.symbol,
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

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({
    super.key,
    required this.holding,
    required this.tickListenable,
    required this.onTap,
  });

  final HoldingModel holding;
  final ValueListenable<StockTick> tickListenable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardBackground,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      holding.symbol,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${holding.quantity} Qty • Avg ${MoneyUtils.formatPaise(holding.avgCostPaise)}',
                      style: AppTheme.tabularStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Invested ${MoneyUtils.formatPaise(holding.investedPaise)}',
                      style: AppTheme.tabularStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ValueListenableBuilder<StockTick>(
                valueListenable: tickListenable,
                builder: (context, tick, _) {
                  final currentValue = holding.currentValuePaise(tick.ltpPaise);
                  final pnlPaise = holding.pnlPaise(tick.ltpPaise);
                  final pnlPercent = holding.pnlPercent(tick.ltpPaise);
                  final pnlColor = AppTheme.pnlColor(pnlPaise);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        MoneyUtils.formatPaise(currentValue),
                        style: AppTheme.tabularStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: pnlPaise == 0
                              ? AppTheme.elevatedSurface
                              : pnlColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${MoneyUtils.formatPaise(pnlPaise, showSign: true)} '
                          '(${MoneyUtils.formatPercent(pnlPercent)})',
                          style: AppTheme.tabularStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: pnlColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'LTP ${MoneyUtils.formatPaise(tick.ltpPaise)}',
                        style: AppTheme.tabularStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
