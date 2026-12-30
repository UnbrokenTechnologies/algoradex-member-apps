import 'package:flutter/material.dart';
import 'package:algoradex_member_mobile/app/theme.dart';
import 'package:algoradex_member_mobile/features/invest/screens/investment_screen.dart';
import 'package:algoradex_member_mobile/features/invest/screens/trading_bot_screen.dart';

class InvestHubScreen extends StatefulWidget {
  const InvestHubScreen({super.key, this.initialSection = 0});

  final int initialSection;

  @override
  State<InvestHubScreen> createState() => _InvestHubScreenState();
}

class _InvestHubScreenState extends State<InvestHubScreen> {
  late int _section;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
  }

  @override
  void didUpdateWidget(covariant InvestHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _section = widget.initialSection;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invest')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                12,
                AppSpacing.page,
                4,
              ),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.trending_up_outlined),
                      label: Text('Plans & My Investments'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.smart_toy_outlined),
                      label: Text('Trading Bot'),
                    ),
                  ],
                  selected: {_section},
                  onSelectionChanged: (s) => setState(() => _section = s.first),
                ),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _section,
                children: [
                  const InvestmentPlansView(),
                  TradingBotView(isActive: _section == 1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
