class MarketCoin {
  const MarketCoin({
    required this.symbol,
    required this.name,
    required this.binanceSymbol,
  });

  final String symbol;
  final String name;
  final String binanceSymbol;
}

const List<MarketCoin> kMarketCoins = [
  MarketCoin(symbol: 'BTC', name: 'Bitcoin', binanceSymbol: 'BTCUSDT'),
  MarketCoin(symbol: 'ETH', name: 'Ethereum', binanceSymbol: 'ETHUSDT'),
  MarketCoin(symbol: 'SOL', name: 'Solana', binanceSymbol: 'SOLUSDT'),
  MarketCoin(symbol: 'BNB', name: 'BNB', binanceSymbol: 'BNBUSDT'),
];

class Candle {
  const Candle({
    required this.openTimeMs,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  final int openTimeMs;
  final double open;
  final double high;
  final double low;
  final double close;

  bool get isBullish => close >= open;
}

class LiveMarketData {
  const LiveMarketData({
    required this.candles,
    required this.price,
    required this.changePct,
    required this.high,
    required this.low,
    required this.receivedAtUtc,
  });

  final List<Candle> candles;
  final double price;
  final double changePct;
  final double high;
  final double low;
  final String receivedAtUtc;
}
