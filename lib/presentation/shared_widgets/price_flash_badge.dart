import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/money_utils.dart';
import '../../domain/models/stock_tick.dart';

/// Displays a stock's live LTP, directional session change pill (`₹` & `%`),
/// and triggers a 250ms fade-out flash highlight whenever [tick.ltpPaise]
/// changes from [tick.prevLtpPaise].
class PriceFlashBadge extends StatefulWidget {
  const PriceFlashBadge({
    super.key,
    required this.tick,
    this.compact = false,
  });

  final StockTick tick;
  final bool compact;

  @override
  State<PriceFlashBadge> createState() => _PriceFlashBadgeState();
}

class _PriceFlashBadgeState extends State<PriceFlashBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Color _flashColor = Colors.transparent;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
  }

  @override
  void didUpdateWidget(covariant PriceFlashBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldTick = oldWidget.tick;
    final newTick = widget.tick;

    if (oldTick.symbol == newTick.symbol &&
        newTick.ltpPaise != oldTick.ltpPaise &&
        newTick.ltpPaise != newTick.prevLtpPaise) {
      _flashColor = newTick.ltpPaise > newTick.prevLtpPaise
          ? AppTheme.profitGreen
          : AppTheme.lossRed;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tick = widget.tick;
    final changeColor = AppTheme.pnlColor(tick.changePaise);
    final bool isFlat = tick.changePaise == 0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double opacity =
            _controller.isAnimating ? (1.0 - _controller.value) * 0.22 : 0.0;
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 8 : 10,
            vertical: widget.compact ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: _flashColor.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(10),
          ),
          child: child,
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            MoneyUtils.formatPaise(tick.ltpPaise),
            style: AppTheme.tabularStyle(
              fontSize: widget.compact ? 14 : 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isFlat
                  ? AppTheme.elevatedSurface
                  : changeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isFlat) ...[
                  Icon(
                    tick.changePaise > 0
                        ? Icons.arrow_drop_up_rounded
                        : Icons.arrow_drop_down_rounded,
                    size: 15,
                    color: changeColor,
                  ),
                ],
                Text(
                  '${MoneyUtils.formatPaise(tick.changePaise, showSign: true)} '
                  '(${MoneyUtils.formatPercent(tick.changePercent)})',
                  style: AppTheme.tabularStyle(
                    fontSize: widget.compact ? 10.5 : 11,
                    fontWeight: FontWeight.w600,
                    color: changeColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
