import '../../core/utils/money_utils.dart';

/// Persistent equity position held in the user's portfolio.
class HoldingModel {
  const HoldingModel({
    required this.symbol,
    required this.quantity,
    required this.avgCostPaise,
  });

  final String symbol;
  final int quantity;
  final int avgCostPaise;

  /// Total invested capital in paise (`quantity * avgCostPaise`).
  int get investedPaise => MoneyUtils.calculateInvestedPaise(
        quantity: quantity,
        avgCostPaise: avgCostPaise,
      );

  /// Current market value in paise at [liveLtpPaise].
  int currentValuePaise(int liveLtpPaise) =>
      MoneyUtils.calculateCurrentValuePaise(
        quantity: quantity,
        liveLtpPaise: liveLtpPaise,
      );

  /// Unrealized P&L in paise at [liveLtpPaise].
  int pnlPaise(int liveLtpPaise) => MoneyUtils.calculatePnlPaise(
        currentValuePaise: currentValuePaise(liveLtpPaise),
        investedPaise: investedPaise,
      );

  /// Unrealized P&L percentage at [liveLtpPaise].
  double pnlPercent(int liveLtpPaise) => MoneyUtils.calculatePnlPercent(
        pnlPaise: pnlPaise(liveLtpPaise),
        investedPaise: investedPaise,
      );

  HoldingModel copyWith({
    String? symbol,
    int? quantity,
    int? avgCostPaise,
  }) {
    return HoldingModel(
      symbol: symbol ?? this.symbol,
      quantity: quantity ?? this.quantity,
      avgCostPaise: avgCostPaise ?? this.avgCostPaise,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'symbol': symbol,
      'quantity': quantity,
      'avgCostPaise': avgCostPaise,
    };
  }

  factory HoldingModel.fromJson(Map<String, dynamic> json) {
    return HoldingModel(
      symbol: json['symbol'] as String,
      quantity: (json['quantity'] as num).toInt(),
      avgCostPaise: (json['avgCostPaise'] as num).toInt(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HoldingModel &&
            other.symbol == symbol &&
            other.quantity == quantity &&
            other.avgCostPaise == avgCostPaise);
  }

  @override
  int get hashCode => Object.hash(symbol, quantity, avgCostPaise);
}

