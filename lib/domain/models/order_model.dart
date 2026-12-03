/// Trade direction for an executed market order.
enum OrderSide {
  buy,
  sell;

  String get label => this == OrderSide.buy ? 'BUY' : 'SELL';

  static OrderSide fromString(String value) {
    return value == 'sell' ? OrderSide.sell : OrderSide.buy;
  }
}

/// Persistent executed order entry stored in the local order ledger.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.execPricePaise,
    required this.totalPaise,
    required this.timestamp,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final int execPricePaise;
  final int totalPaise;
  final DateTime timestamp;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'symbol': symbol,
      'side': side.name,
      'quantity': quantity,
      'execPricePaise': execPricePaise,
      'totalPaise': totalPaise,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      side: OrderSide.fromString(json['side'] as String),
      quantity: (json['quantity'] as num).toInt(),
      execPricePaise: (json['execPricePaise'] as num).toInt(),
      totalPaise: (json['totalPaise'] as num).toInt(),
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }
}

