import 'package:algoradex_member_mobile/data/models/market_models.dart';

abstract class MarketGateway {
  Future<LiveMarketData> fetchPair({
    required String binanceSymbol,
    required String interval,
    int limit = 70,
  });
}
