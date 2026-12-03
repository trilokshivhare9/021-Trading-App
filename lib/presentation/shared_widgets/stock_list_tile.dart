import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/stocks_seed.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/stock_tick.dart';
import 'price_flash_badge.dart';

/// Granular stock row used across Markets and Watchlist screens.
///
/// Only the live price & change badge is wrapped inside
/// [ValueListenableBuilder<StockTick>], ensuring high-frequency ticks on one
/// symbol never trigger rebuilds on sibling rows or parent lists.
class StockListTile extends StatelessWidget {
  const StockListTile({
    super.key,
    required this.symbol,
    required this.tickListenable,
    required this.onTap,
    this.leading,
    this.trailingAction,
    this.showAvatar = false,
  });

  final String symbol;
  final ValueListenable<StockTick> tickListenable;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailingAction;
  final bool showAvatar;

  static const List<Color> _avatarPalette = [
    Color(0xFF3B82F6),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFF8B5CF6),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
  ];

  Color _avatarColorFor(String sym) {
    final hash = sym.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return _avatarPalette[hash % _avatarPalette.length];
  }

  @override
  Widget build(BuildContext context) {
    final seed = kStocksSeedBySymbol[symbol];
    final companyName = seed?.name ?? tickListenable.value.name;
    final avatarColor = _avatarColorFor(symbol);
    final initials = symbol.length >= 2 ? symbol.substring(0, 2) : symbol;

    return Material(
      color: AppTheme.cardBackground,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ] else if (showAvatar) ...[
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: avatarColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: avatarColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    initials,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: avatarColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            symbol,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.elevatedSurface,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: const Text(
                            'NSE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textMuted,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      companyName,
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
              const SizedBox(width: 6),
              ValueListenableBuilder<StockTick>(
                valueListenable: tickListenable,
                builder: (context, tick, _) {
                  return PriceFlashBadge(tick: tick);
                },
              ),
              if (trailingAction != null) ...[
                const SizedBox(width: 2),
                trailingAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
