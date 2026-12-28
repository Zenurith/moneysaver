import '../../../core/presentation/presenter.dart';
import '../../bills/model/bill.dart';
import '../../bills/model/bill_repository.dart';
import '../../budgets/model/budget_repository.dart';
import '../../overview/model/overview_repository.dart';
import '../../savings/model/savings_repository.dart';
import '../model/month_money.dart';

class MonthMoneyState {
  /// Null until loaded.
  final MonthMoney? money;
  final String? error;
  const MonthMoneyState({this.money, this.error});
}

/// The current month's money, whichever month the other tabs show. Loads only
/// when asked, because only the wishlist needs it.
class MonthMoneyPresenter extends Presenter<MonthMoneyState> {
  final OverviewRepository _overview;
  final BudgetRepository _budgets;
  final BillRepository _bills;
  final SavingsRepository _savings;
  final DateTime Function() _now;
  String? _owner;
  int _request = 0;

  MonthMoneyPresenter(
    this._overview,
    this._budgets,
    this._bills,
    this._savings, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const MonthMoneyState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(const MonthMoneyState());
  }

  /// Keeps showing the current figures while newer ones load.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final now = _now();
    final month = DateTime(now.year, now.month);
    emit(MonthMoneyState(money: state.money));
    try {
      final summary = _overview.load(month);
      final budgets = _budgets.load(month);
      final bills = _bills.loadBills();
      final saved = _savings.savedForWishes(before: month);
      // Waits for all of them, so no failure goes unhandled.
      await Future.wait([summary, budgets, bills, saved]);
      final money = MonthMoney(
        income: (await summary).income,
        spending: (await summary).spending,
        billsDue: billsDueBefore(
          await bills,
          DateTime(now.year, now.month + 1),
        ),
        budgets: await budgets,
        savedForWishes: await saved,
      );
      if (request == _request) emit(MonthMoneyState(money: money));
    } catch (error) {
      // Old figures could give wrong advice, so they are dropped.
      if (request == _request) emit(MonthMoneyState(error: error.toString()));
    }
  }
}
