import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:algoradex_member_mobile/data/interfaces/market_gateway.dart';
import 'package:algoradex_member_mobile/data/models/market_models.dart';

class BinanceMarketGateway implements MarketGateway {
  BinanceMarketGateway({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  static const _base = 'https://api.binance.com/api/v3';

  @override
  Future<LiveMarketData> fetchPair({
    required String binanceSymbol,
    required String interval,
    int limit = 70,
  }) async {
    final klinesUri = Uri.parse(
      '$_base/klines?symbol=$binanceSymbol&interval=$interval&limit=$limit',
    );
    final tickerUri = Uri.parse('$_base/ticker/24hr?symbol=$binanceSymbol');

    final responses = await Future.wait([
      _client.get(klinesUri).timeout(const Duration(seconds: 8)),
      _client.get(tickerUri).timeout(const Duration(seconds: 8)),
    ]);

    if (responses[0].statusCode != 200 || responses[1].statusCode != 200) {
      throw Exception('Binance market data request failed');
    }

    final rawKlines = jsonDecode(responses[0].body) as List<dynamic>;
    final rawTicker = jsonDecode(responses[1].body) as Map<String, dynamic>;

    final candles = rawKlines.map((row) {
      final arr = row as List<dynamic>;
      return Candle(
        openTimeMs: (arr[0] as num).toInt(),
        open: double.parse(arr[1].toString()),
        high: double.parse(arr[2].toString()),
        low: double.parse(arr[3].toString()),
        close: double.parse(arr[4].toString()),
      );
    }).toList();

    final price =
        double.tryParse(rawTicker['lastPrice']?.toString() ?? '') ?? 0;
    final changePct = double.tryParse(
      rawTicker['priceChangePercent']?.toString() ?? '',
    );

    if (candles.isEmpty ||
        price <= 0 ||
        changePct == null ||
        !changePct.isFinite ||
        candles.any(
          (c) =>
              !c.open.isFinite ||
              !c.high.isFinite ||
              !c.low.isFinite ||
              !c.close.isFinite,
        )) {
      throw Exception('No usable market data');
    }

    final high = candles.map((c) => c.high).reduce((a, b) => a > b ? a : b);
    final low = candles.map((c) => c.low).reduce((a, b) => a < b ? a : b);
    final utcNow = DateTime.now().toUtc();
    final hh = utcNow.hour.toString().padLeft(2, '0');
    final mm = utcNow.minute.toString().padLeft(2, '0');
    final ss = utcNow.second.toString().padLeft(2, '0');

    return LiveMarketData(
      candles: candles,
      price: price,
      changePct: changePct,
      high: high,
      low: low,
      receivedAtUtc: '$hh:$mm:$ss',
    );
  }
}
