import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/presentation/presenter.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import 'budgets_tab.dart';
import 'debt_paid_off.dart';
import 'overview_tab.dart';
import 'reports_tab.dart';
import 'settings_tab.dart';
import 'transactions_tab.dart';

const _tabs = [
  (title: 'Overview', icon: AppIcons.squaresFourFill),
  (title: 'Transactions', icon: AppIcons.arrowsLeftRight),
  (title: 'Budgets', icon: AppIcons.chartDonutFill),
  (title: 'Reports', icon: AppIcons.chartBarFill),
  (title: 'Settings', icon: AppIcons.gearSixFill),
];

/// Position of the Reports tab, which loads only when opened.
const _reports = 3;

/// Five-tab layout: bottom bar on narrow screens, sidebar on wide ones.
class HomeScreen extends StatefulWidget {
  static const wideBreakpoint = 1000.0;
  final AppPresenters presenters;
  const HomeScreen({super.key, required this.presenters});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _page = 0;
  late final StreamSubscription<PresentationEffect> _debtEffects;

  @override
  void initState() {
    super.initState();
    // Here, because the last payment can come from the debt or from its bill.
    _debtEffects = widget.presenters.debts.effects.listen((effect) {
      if (effect is DebtPaidOff) unawaited(_celebrate(effect.debtId));
    });
  }

  @override
  void dispose() {
    _debtEffects.cancel();
    super.dispose();
  }

  Future<void> _celebrate(String debtId) async {
    // The sheet for paying closes first.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final debt = widget.presenters.debts.state.debts
        ?.where((debt) => debt.id == debtId)
        .firstOrNull;
    if (debt == null) return;
    await showDebtPaidOff(context, widget.presenters, debt);
  }

  void _select(int page) {
    setState(() => _page = page);
    widget.presenters.reports.setVisible(page == _reports);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= HomeScreen.wideBreakpoint;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide) _Sidebar(page: _page, onSelect: _select),
            Expanded(
              // Keyed so tab state survives crossing the breakpoint.
              key: const ValueKey('content'),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: _content(context),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.colors.outline)),
              ),
              child: NavigationBar(
                selectedIndex: _page,
                onDestinationSelected: _select,
                destinations: [
                  for (final tab in _tabs)
                    NavigationDestination(
                      icon: Icon(tab.icon),
                      label: tab.title,
                    ),
                ],
              ),
            ),
    );
  }

  Widget _content(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        child: Text(
          _tabs[_page].title,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
      Expanded(
        child: IndexedStack(
          index: _page,
          sizing: StackFit.expand,
          children: [
            OverviewTab(
              presenters: widget.presenters,
              onShowTransactions: () => _select(1),
            ),
            TransactionsTab(presenters: widget.presenters),
            BudgetsTab(presenters: widget.presenters),
            ReportsTab(presenters: widget.presenters),
            SettingsTab(presenters: widget.presenters),
          ],
        ),
      ),
    ],
  );
}

class _Sidebar extends StatelessWidget {
  final int page;
  final ValueChanged<int> onSelect;
  const _Sidebar({required this.page, required this.onSelect});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 240,
    child: Material(
      color: context.colors.surface,
      shape: Border(right: BorderSide(color: context.colors.outline)),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 28),
        children: [
          Padding(
            padding: EdgeInsets.only(left: 12, bottom: 24),
            child: Row(
              children: [
                Icon(
                  AppIcons.piggyBankFill,
                  color: context.colors.ink,
                  size: 24,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    appName,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          for (final (i, tab) in _tabs.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: ListTile(
                minTileHeight: 48,
                horizontalTitleGap: 12,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                selected: page == i,
                selectedTileColor: lime,
                selectedColor: onLime,
                textColor: context.colors.mutedInk,
                iconColor: context.colors.mutedInk,
                shape: const StadiumBorder(),
                leading: Icon(tab.icon, size: 20),
                title: Text(tab.title),
                onTap: () => onSelect(i),
              ),
            ),
        ],
      ),
    ),
  );
}
