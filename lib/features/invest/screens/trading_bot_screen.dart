import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/core/widgets/amount_text.dart';
import 'package:algoradex_member_mobile/data/models/market_models.dart';
import 'package:algoradex_member_mobile/features/auth/providers/auth_providers.dart';
import 'package:algoradex_member_mobile/features/invest/widgets/candlestick_chart.dart';

class TradingBotView extends ConsumerStatefulWidget {
  const TradingBotView({super.key, this.isActive = true});

  /// Polling pauses automatically whenever [isActive] is false or app is backgrounded.
  final bool isActive;

  @override
  ConsumerState<TradingBotView> createState() => _TradingBotViewState();
}

class _TradingBotViewState extends ConsumerState<TradingBotView>
    with WidgetsBindingObserver {
  static const _timeframes = ['1m', '30m', '1h'];
  static const _fixedOrderBook = [
    (bid: 63003.39, bidQty: '0.58518817', ask: 63009.69, askQty: '0.63018523'),
    (bid: 63000.24, bidQty: '0.54496652', ask: 63012.84, askQty: '0.0541936'),
    (bid: 62997.09, bidQty: '0.91496001', ask: 63015.99, askQty: '0.56871800'),
    (bid: 62993.94, bidQty: '0.96749705', ask: 63019.14, askQty: '0.44521957'),
    (bid: 62990.79, bidQty: '0.89751037', ask: 63022.29, askQty: '0.15552179'),
  ];

  MarketCoin _coin = kMarketCoins.first;
  String _timeframe = '1m';
  final _feeCtrl = TextEditingController(text: '0.1');

  Timer? _timer;
  bool _appForeground = true;
  bool _loading = true;
  LiveMarketData? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncPolling();
  }

  @override
  void didUpdateWidget(covariant TradingBotView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncPolling();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nextFg = state == AppLifecycleState.resumed;
    if (nextFg != _appForeground) {
      _appForeground = nextFg;
      _syncPolling();
    }
  }

  void _syncPolling() {
    _timer?.cancel();
    _timer = null;
    if (widget.isActive && _appForeground) {
      _fetchMarketData();
      _timer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => _fetchMarketData(),
      );
    }
  }

  Future<void> _fetchMarketData() async {
    if (!mounted) return;
    final symbol = _coin.binanceSymbol;
    final tf = _timeframe;
    try {
      final result = await ref
          .read(marketGatewayProvider)
          .fetchPair(binanceSymbol: symbol, interval: tf, limit: 70);
      if (!mounted || symbol != _coin.binanceSymbol || tf != _timeframe) return;
      setState(() {
        _data = result;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted || symbol != _coin.binanceSymbol || tf != _timeframe) return;
      setState(() {
        _loading = false;
        _error = 'Binance market data unavailable';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _feeCtrl.dispose();
    super.dispose();
  }

  String _fmtPrice(double n) =>
      n < 10 ? n.toStringAsFixed(4) : n.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasData = _data != null && _data!.price > 0 && _error == null;
    final isUp = (_data?.changePct ?? 0) >= 0;

    final ask = _fixedOrderBook.first.ask;
    final bid = _fixedOrderBook.first.bid;
    const quantity = 0.1;
    final feePct = double.tryParse(_feeCtrl.text.trim());
    final validFee = feePct != null && feePct >= 0 && feePct <= 10;
    final feeRate = validFee ? feePct / 100.0 : 0.0;
    final exits = [
      (label: 'Immediate sale', price: bid),
      (label: 'Price rises by 50', price: ask + 50),
      (label: 'Price rises by 200', price: ask + 200),
    ];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        // Live Market Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.deepNavy,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.candlestick_chart_outlined,
                    color: AppColors.mintOnDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Market Data & Examples',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mintOnDark.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      hasData
                          ? 'UTC ${_data!.receivedAtUtc}'
                          : _loading
                          ? 'Loading…'
                          : 'Unavailable',
                      style: const TextStyle(
                        color: AppColors.mintOnDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${_coin.symbol}/USDT',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                  const Spacer(),
                  AmountText(
                    hasData ? _fmtPrice(_data!.price) : 'Unavailable',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (hasData) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${isUp ? '+' : ''}${_data!.changePct.toStringAsFixed(3)}% (24h)',
                    style: TextStyle(
                      color: isUp
                          ? AppColors.mintOnDark
                          : const Color(0xFFF87171),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kMarketCoins.map((c) {
                  final selected = c.symbol == _coin.symbol;
                  return ChoiceChip(
                    label: Text(c.symbol),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _coin = c;
                        _loading = true;
                        _error = null;
                      });
                      _fetchMarketData();
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final tf in _timeframes) ...[
                    ChoiceChip(
                      label: Text(tf),
                      selected: _timeframe == tf,
                      onSelected: (_) {
                        setState(() {
                          _timeframe = tf;
                          _loading = true;
                          _error = null;
                        });
                        _fetchMarketData();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  Text(
                    'Binance',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white54,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CandlestickChart(
                candles: _data?.candles ?? const [],
                currentPrice: _data?.price ?? 0,
                isUp: isUp,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Clearly labeled Fixed Educational Order Book Example
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Educational Example · Fixed BTC/USDT Order Book',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Static illustrative snapshot (no live orders or trade execution).',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bids',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: AppColors.successLight,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final r in _fixedOrderBook)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AmountText(
                                    _fmtPrice(r.bid),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.successLight,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    r.bidQty,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Asks',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final r in _fixedOrderBook)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AmountText(
                                    _fmtPrice(r.ask),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    r.askQty,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Educational Fee & Spread Exercise
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Educational Exercise · Crossing the Spread',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Buying 0.1 BTC at ask (${_fmtPrice(ask)} USDT) and selling at bid (${_fmtPrice(bid)} USDT) gives up ${((ask - bid) * quantity).toStringAsFixed(2)} USDT before fees. Hypothetical scenarios only — no orders are sent.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _feeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Illustrative fee per side (%)',
                    hintText: '0 to 10',
                    suffixText: '%',
                  ),
                ),
                const SizedBox(height: 12),
                if (!validFee)
                  Text(
                    'Enter a fee from 0% to 10%.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  )
                else
                  Column(
                    children: exits.map((ex) {
                      final gross = (ex.price - ask) * quantity;
                      final combinedFees =
                          (ask + ex.price) * quantity * feeRate;
                      final net = gross - combinedFees;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.colorScheme.outline),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ex.label,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Exit ${_fmtPrice(ex.price)} · Gross ${gross.toStringAsFixed(2)} · Fees ${combinedFees.toStringAsFixed(2)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            AmountText(
                              '${net.toStringAsFixed(2)} USDT',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: net < 0
                                    ? theme.colorScheme.error
                                    : AppColors.successLight,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
