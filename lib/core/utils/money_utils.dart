import 'package:intl/intl.dart';

/// Exact integer-paise financial math and Indian Rupee (`₹`) formatting.
///
/// All monetary values in the app are stored and computed in integer paise
/// (`1 Rupee = 100 Paise`) to eliminate IEEE-754 floating-point drift.
class MoneyUtils {
  MoneyUtils._();

  static final NumberFormat _indianIntFormat = NumberFormat('#,##,##0', 'en_IN');

  /// Formats an integer paise value into an Indian Rupee string such as
  /// `₹1,285.40`, `+₹42.50`, or `-₹12.10`.
  ///
  /// Uses exact integer division (`~/ 100`) and modulo (`% 100`) so there is
  /// zero double conversion during currency formatting.
  static String formatPaise(
    int paise, {
    bool showSign = false,
  }) {
    final bool isNegative = paise < 0;
    final int absPaise = paise.abs();
    final int rupees = absPaise ~/ 100;
    final int remPaise = absPaise % 100;

    final String formattedRupees = _indianIntFormat.format(rupees);
    final String formattedPaise = remPaise.toString().padLeft(2, '0');

    String prefix = '';
    if (isNegative) {
      prefix = '-';
    } else if (showSign && paise > 0) {
      prefix = '+';
    }

    return '$prefix\u20B9$formattedRupees.$formattedPaise';
  }

  /// Formats a percentage value with fixed 2 decimal places (e.g. `+1.45%`,
  /// `-0.82%`, `0.00%`).
  static String formatPercent(
    double percent, {
    bool showSign = true,
  }) {
    if (percent.isNaN || percent.isInfinite) {
      return '0.00%';
    }
    final String sign = showSign && percent > 0 ? '+' : '';
    return '$sign${percent.toStringAsFixed(2)}%';
  }

  /// Computes exact order total in paise: `quantity * pricePaise`.
  static int calculateOrderTotalPaise({
    required int quantity,
    required int pricePaise,
  }) {
    return quantity * pricePaise;
  }

  /// Computes updated weighted average cost in paise on a buy fill using
  /// integer floor division (`~/`).
  static int calculateWeightedAvgCostPaise({
    required int oldQty,
    required int oldAvgCostPaise,
    required int buyQty,
    required int execPricePaise,
  }) {
    final int totalQty = oldQty + buyQty;
    if (totalQty <= 0) {
      return 0;
    }
    final int numerator = (oldQty * oldAvgCostPaise) + (buyQty * execPricePaise);
    return numerator ~/ totalQty;
  }

  /// Computes holding invested capital in paise (`quantity * avgCostPaise`).
  static int calculateInvestedPaise({
    required int quantity,
    required int avgCostPaise,
  }) {
    return quantity * avgCostPaise;
  }

  /// Computes holding current value in paise (`quantity * liveLtpPaise`).
  static int calculateCurrentValuePaise({
    required int quantity,
    required int liveLtpPaise,
  }) {
    return quantity * liveLtpPaise;
  }

  /// Computes holding unrealized P&L in paise (`currentValuePaise - investedPaise`).
  static int calculatePnlPaise({
    required int currentValuePaise,
    required int investedPaise,
  }) {
    return currentValuePaise - investedPaise;
  }

  /// Computes holding P&L percentage. Guards against division by zero.
  static double calculatePnlPercent({
    required int pnlPaise,
    required int investedPaise,
  }) {
    if (investedPaise == 0) {
      return 0.0;
    }
    return (pnlPaise / investedPaise) * 100.0;
  }
}

