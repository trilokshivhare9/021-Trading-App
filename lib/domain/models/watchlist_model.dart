/// Persistent user watchlist containing an ordered list of stock symbols.
class WatchlistModel {
  WatchlistModel({
    required this.id,
    required this.name,
    required List<String> symbols,
  }) : symbols = List<String>.unmodifiable(symbols);

  final String id;
  final String name;
  final List<String> symbols;

  WatchlistModel copyWith({
    String? id,
    String? name,
    List<String>? symbols,
  }) {
    return WatchlistModel(
      id: id ?? this.id,
      name: name ?? this.name,
      symbols: symbols ?? this.symbols,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'symbols': symbols,
    };
  }

  factory WatchlistModel.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'] as List<dynamic>? ?? const [];
    return WatchlistModel(
      id: json['id'] as String,
      name: json['name'] as String,
      symbols: rawSymbols.map((e) => e.toString()).toList(),
    );
  }
}

