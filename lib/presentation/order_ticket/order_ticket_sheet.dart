import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/stocks_seed.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../data/services/mock_market_feed.dart';
import '../../domain/models/holding_model.dart';
import '../../domain/models/order_model.dart';
import '../../domain/models/stock_tick.dart';
import 'order_confirm_screen.dart';

/// Feature 3: Pre-filled Buy/Sell Order Ticket bound directly to live LTP ticks
/// with exact integer validation and atomic local persistence.
class OrderTicketSheet extends ConsumerStatefulWidget {
  const OrderTicketSheet({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  static Future<void> show(
    BuildContext context, {
    required String symbol,
    OrderSide initialSide = OrderSide.buy,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => OrderTicketSheet(
        symbol: symbol,
        initialSide: initialSide,
      ),
    );
  }

  @override
  ConsumerState<OrderTicketSheet> createState() => _OrderTicketSheetState();
}

class _OrderTicketSheetState extends ConsumerState<OrderTicketSheet> {
  late OrderSide _side;
  late final TextEditingController _qtyController;
  String? _submitError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _side = widget.initialSide;
    _qtyController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  int? _parseQty() {
    final text = _qtyController.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    return parsed;
  }

  void _setQty(int qty) {
    final clamped = qty < 0 ? 0 : qty;
    final text = clamped == 0 ? '' : clamped.toString();
    _qtyController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _submitError = null);
  }

  void _incrementQty(int delta) {
    final current = _parseQty() ?? 0;
    _setQty(current + delta);
  }

  String? _validateOrder({
    required int? qty,
    required int liveLtpPaise,
    required int walletBalancePaise,
    required int heldQty,
  }) {
    if (qty == null || qty < 1) {
      return 'Enter a valid whole number quantity (min 1)';
    }
    if (_side == OrderSide.buy) {
      final totalPaise = MoneyUtils.calculateOrderTotalPaise(
        quantity: qty,
        pricePaise: liveLtpPaise,
      );
      if (totalPaise > walletBalancePaise) {
        return 'Insufficient balance. Need ${MoneyUtils.formatPaise(totalPaise)}, '
            'available ${MoneyUtils.formatPaise(walletBalancePaise)}';
      }
    } else {
      if (heldQty == 0 || qty > heldQty) {
        return 'Insufficient holdings. You hold $heldQty ${heldQty == 1 ? 'share' : 'shares'}';
      }
    }
    return null;
  }

  Future<void> _submitOrder() async {
    final qty = _parseQty();
    if (qty == null || qty < 1 || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final result = await ref.read(tradeExecutionServiceProvider).executeOrder(
          symbol: widget.symbol,
          side: _side,
          quantity: qty,
        );

    if (!mounted) return;

    if (!result.isSuccess) {
      setState(() {
        _isSubmitting = false;
        _submitError = result.errorMessage;
      });
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => OrderConfirmScreen(
          order: result.order!,
          updatedBalancePaise: result.updatedBalancePaise!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(marketFeedProvider);
    final walletBalancePaise = ref.watch(walletProvider);
    final holdings = ref.watch(holdingsProvider);
    final HoldingModel? heldPosition = holdings
        .cast<HoldingModel?>()
        .firstWhere((h) => h?.symbol == widget.symbol, orElse: () => null);
    final int heldQty = heldPosition?.quantity ?? 0;
    final companyName =
        kStocksSeedBySymbol[widget.symbol]?.name ?? widget.symbol;

    final bool isBuy = _side == OrderSide.buy;
    final Color activeColor = isBuy ? AppTheme.profitGreen : AppTheme.lossRed;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: ValueListenableBuilder<StockTick>(
        valueListenable: feed.notifierFor(widget.symbol),
        builder: (context, tick, _) {
          final int? qty = _parseQty();
          final int estimatedTotalPaise = (qty != null && qty > 0)
              ? MoneyUtils.calculateOrderTotalPaise(
                  quantity: qty,
                  pricePaise: tick.ltpPaise,
                )
              : 0;

          final String? inlineError = _submitError ??
              _validateOrder(
                qty: qty,
                liveLtpPaise: tick.ltpPaise,
                walletBalancePaise: walletBalancePaise,
                heldQty: heldQty,
              );

          final bool canSubmit = inlineError == null && !_isSubmitting;
          final int maxBuyQty =
              tick.ltpPaise > 0 ? (walletBalancePaise ~/ tick.ltpPaise) : 0;
          final int maxQty = isBuy ? maxBuyQty : heldQty;

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Header: Symbol + Company + Live LTP
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.symbol,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            companyName,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          MoneyUtils.formatPaise(tick.ltpPaise),
                          style: AppTheme.tabularStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${MoneyUtils.formatPaise(tick.changePaise, showSign: true)} '
                          '(${MoneyUtils.formatPercent(tick.changePercent)})',
                          style: AppTheme.tabularStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.pnlColor(tick.changePaise),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // Segmented BUY / SELL Toggle
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppTheme.scaffoldBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SideSegmentButton(
                          label: 'BUY',
                          selected: isBuy,
                          activeColor: AppTheme.profitGreen,
                          onTap: () {
                            setState(() {
                              _side = OrderSide.buy;
                              _submitError = null;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _SideSegmentButton(
                          label: 'SELL',
                          selected: !isBuy,
                          activeColor: AppTheme.lossRed,
                          onTap: () {
                            setState(() {
                              _side = OrderSide.sell;
                              _submitError = null;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Available Balance / Held Qty Info Strip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.scaffoldBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isBuy ? 'Available Wallet Balance' : 'Available Holdings',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      Text(
                        isBuy
                            ? MoneyUtils.formatPaise(walletBalancePaise)
                            : '$heldQty ${heldQty == 1 ? 'share' : 'shares'}',
                        style: AppTheme.tabularStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Quantity Input
                const Text(
                  'Quantity',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _qtyController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: AppTheme.tabularStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Enter shares (e.g. 10)',
                    suffixText: 'SHARES',
                    suffixStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  onChanged: (_) => setState(() => _submitError = null),
                ),

                const SizedBox(height: 10),

                // Quick-increment chips (1, 5, 10, 25, Max)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final inc in [1, 5, 10, 25])
                      ActionChip(
                        label: Text('+$inc'),
                        onPressed: () => _incrementQty(inc),
                        backgroundColor: AppTheme.scaffoldBackground,
                        side: const BorderSide(color: AppTheme.borderSubtle),
                        labelStyle: AppTheme.tabularStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ActionChip(
                      label: Text('Max ($maxQty)'),
                      onPressed: () => _setQty(maxQty),
                      backgroundColor: AppTheme.primaryAccent.withValues(
                        alpha: 0.14,
                      ),
                      side: BorderSide(
                        color: AppTheme.primaryAccent.withValues(alpha: 0.5),
                      ),
                      labelStyle: AppTheme.tabularStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryAccent,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Live Estimated Order Value
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.scaffoldBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Estimated Order Value',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      Text(
                        MoneyUtils.formatPaise(estimatedTotalPaise),
                        style: AppTheme.tabularStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                if (inlineError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.lossRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.lossRed.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 16,
                          color: AppTheme.lossRed,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            inlineError,
                            style: AppTheme.tabularStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.lossRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                // Submit CTA
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: canSubmit ? _submitOrder : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: activeColor,
                      disabledBackgroundColor:
                          activeColor.withValues(alpha: 0.25),
                      foregroundColor: isBuy ? Colors.black : Colors.white,
                      disabledForegroundColor:
                          AppTheme.textMuted.withValues(alpha: 0.8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isSubmitting
                          ? 'Executing...'
                          : '${_side.label} ${widget.symbol}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideSegmentButton extends StatelessWidget {
  const _SideSegmentButton({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? activeColor : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: selected ? activeColor : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
