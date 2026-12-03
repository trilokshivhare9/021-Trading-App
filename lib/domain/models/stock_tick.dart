/// Immutable snapshot of a stock's live market tick.
///
/// Prices are stored exclusively as integer paise (`₹1 = 100 paise`).
class StockTick {
  const StockTick({
    required this.symbol,
    required this.name,
    required this.openPaise,
    required this.ltpPaise,
    required this.prevLtpPaise,
    required this.timestamp,
  });

  final String symbol;
  final String name;
  final int openPaise;
  final int ltpPaise;
  final int prevLtpPaise;
  final DateTime timestamp;

  /// Price change relative to the session open in paise.
  int get changePaise => ltpPaise - openPaise;

  /// Percentage change relative to the session open.
  double get changePercent =>
      openPaise == 0 ? 0.0 : (changePaise / openPaise) * 100.0;

  /// Tick delta compared to the immediately preceding LTP.
  int get lastTickDeltaPaise => ltpPaise - prevLtpPaise;

  bool get tickedUp => ltpPaise > prevLtpPaise;
  bool get tickedDown => ltpPaise < prevLtpPaise;

  StockTick copyWith({
    String? symbol,
    String? name,
    int? openPaise,
    int? ltpPaise,
    int? prevLtpPaise,
    DateTime? timestamp,
  }) {
    return StockTick(
      symbol: symbol ?? this.symbol,
      name: name ?? this.name,
      openPaise: openPaise ?? this.openPaise,
      ltpPaise: ltpPaise ?? this.ltpPaise,
      prevLtpPaise: prevLtpPaise ?? this.prevLtpPaise,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

