import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../core/utils/responsive_layout.dart';
import '../../domain/models/order_model.dart';

/// Confirmation screen shown immediately after an order executes cleanly.
class OrderConfirmScreen extends StatelessWidget {
  const OrderConfirmScreen({
    super.key,
    required this.order,
    required this.updatedBalancePaise,
  });

  final OrderModel order;
  final int updatedBalancePaise;

  @override
  Widget build(BuildContext context) {
    final bool isBuy = order.side == OrderSide.buy;
    final Color sideColor = isBuy ? AppTheme.profitGreen : AppTheme.lossRed;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Order Confirmation'),
      ),
      body: ResponsiveLayout(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: AppTheme.profitGreen.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.profitGreen.withValues(alpha: 0.6),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 38,
                              color: AppTheme.profitGreen,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Order Executed',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your ${order.side.label} order for ${order.symbol} was filled at market.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppTheme.cardBackground,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.borderSubtle),
                            ),
                            child: Column(
                              children: [
                                _DetailRow(
                                  label: 'Order ID',
                                  value: order.id,
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Side',
                                  value: order.side.label,
                                  valueColor: sideColor,
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Symbol',
                                  value: order.symbol,
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Quantity',
                                  value:
                                      '${order.quantity} ${order.quantity == 1 ? 'share' : 'shares'}',
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Execution Price',
                                  value: MoneyUtils.formatPaise(
                                      order.execPricePaise),
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Total Value',
                                  value:
                                      MoneyUtils.formatPaise(order.totalPaise),
                                  isBold: true,
                                ),
                                const Divider(
                                    height: 20, color: AppTheme.borderSubtle),
                                _DetailRow(
                                  label: 'Updated Balance',
                                  value: MoneyUtils.formatPaise(
                                      updatedBalancePaise),
                                  valueColor: AppTheme.primaryAccent,
                                  isBold: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTheme.tabularStyle(
            fontSize: isBold ? 15 : 14,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor ?? AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}
