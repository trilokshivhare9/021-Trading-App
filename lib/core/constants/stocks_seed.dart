/// Seed definition for an NSE equity tracked in the 021 Trading App.
class StockSeed {
  const StockSeed({
    required this.symbol,
    required this.name,
    required this.openPaise,
  });

  final String symbol;
  final String name;
  final int openPaise;
}

/// Hardcoded 10 NSE stocks acting as the single source of truth for symbols,
/// company names, and initial opening prices in integer paise (₹1 = 100 paise).
const List<StockSeed> kStocksSeed = [
  StockSeed(
    symbol: 'RELIANCE',
    name: 'Reliance Industries Ltd',
    openPaise: 128540, // ₹1,285.40
  ),
  StockSeed(
    symbol: 'TCS',
    name: 'Tata Consultancy Services',
    openPaise: 412075, // ₹4,120.75
  ),
  StockSeed(
    symbol: 'INFY',
    name: 'Infosys Ltd',
    openPaise: 186520, // ₹1,865.20
  ),
  StockSeed(
    symbol: 'HDFCBANK',
    name: 'HDFC Bank Ltd',
    openPaise: 174050, // ₹1,740.50
  ),
  StockSeed(
    symbol: 'ICICIBANK',
    name: 'ICICI Bank Ltd',
    openPaise: 129580, // ₹1,295.80
  ),
  StockSeed(
    symbol: 'SBIN',
    name: 'State Bank of India',
    openPaise: 83560, // ₹835.60
  ),
  StockSeed(
    symbol: 'ITC',
    name: 'ITC Ltd',
    openPaise: 47825, // ₹478.25
  ),
  StockSeed(
    symbol: 'LT',
    name: 'Larsen & Toubro Ltd',
    openPaise: 364000, // ₹3,640.00
  ),
  StockSeed(
    symbol: 'BHARTIARTL',
    name: 'Bharti Airtel Ltd',
    openPaise: 159040, // ₹1,590.40
  ),
  StockSeed(
    symbol: 'AXISBANK',
    name: 'Axis Bank Ltd',
    openPaise: 116090, // ₹1,160.90
  ),
];

/// Quick lookup map from stock symbol to its immutable [StockSeed].
final Map<String, StockSeed> kStocksSeedBySymbol = {
  for (final stock in kStocksSeed) stock.symbol: stock,
};

/// Default starting wallet balance: ₹1,00,000.00 (1,00,00,000 paise).
const int kDefaultWalletBalancePaise = 10000000;

/// Default watchlist ID created on first launch.
const String kDefaultWatchlistId = 'default_watchlist';

/// Default watchlist name created on first launch.
const String kDefaultWatchlistName = 'My Watchlist';

/// Default watchlist symbols populated on first launch.
const List<String> kDefaultWatchlistSymbols = [
  'RELIANCE',
  'TCS',
  'INFY',
  'HDFCBANK',
];

