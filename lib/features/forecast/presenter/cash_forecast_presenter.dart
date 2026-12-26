import '../../../core/presentation/presenter.dart';
import '../../bills/model/bill_repository.dart';
import '../../money_accounts/model/money_account_repository.dart';
import '../../reports/model/report.dart';
import '../../reports/model/report_repository.dart';
import '../model/cash_forecast.dart';

/// What the user has to add before there can be a forecast.
enum ForecastNeeds { accounts, history }

class CashForecastState {
  /// Null until loaded, and while [needs] says what is missing.
  final CashForecast? forecast;
  final ForecastNeeds? needs;
  final String? error;
  const CashForecastState({this.forecast, this.needs, this.error});
}

/// Loads only when asked, because only its own screen needs it.
class CashForecastPresenter extends Presenter<CashForecastState> {
  static const _fullMonths = 3;
  final MoneyAccountRepository _accounts;
  final BillRepository _bills;
  final ReportRepository _reports;
  final DateTime Function() _now;
  String? _owner;
  int _request = 0;

  CashForecastPresenter(
    this._accounts,
    this._bills,
    this._reports, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const CashForecastState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(const CashForecastState());
  }

  /// Keeps showing the current forecast while a newer one loads.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final today = _now();
    final months = [
      for (var ago = _fullMonths; ago >= 0; ago--)
        DateTime(today.year, today.month - ago),
    ];
    emit(CashForecastState(forecast: state.forecast, needs: state.needs));
    try {
      final accounts = _accounts.loadAccounts();
      final bills = _bills.loadBills();
      final paid = _bills.loadPaidTotal(
        from: months.first,
        before: months.last,
      );
      final totals = _reports.load(months);
      // Waits for all of them, so no failure goes unhandled.
      await Future.wait([accounts, bills, paid, totals]);
      final loadedAccounts = await accounts, loadedTotals = await totals;
      final forecast = CashForecast.from(
        balance: loadedAccounts.fold(0, (sum, a) => sum + a.balance),
        bills: await bills,
        report: Report([
          for (final (i, month) in months.indexed) (month, loadedTotals[i]),
        ]),
        billsPaid: await paid,
        today: today,
      );
      if (request != _request) return;
      emit(
        loadedAccounts.isEmpty
            ? const CashForecastState(needs: ForecastNeeds.accounts)
            : forecast == null
            ? const CashForecastState(needs: ForecastNeeds.history)
            : CashForecastState(forecast: forecast),
      );
    } catch (error) {
      // Old figures could mislead, so they are dropped.
      if (request == _request) emit(CashForecastState(error: error.toString()));
    }
  }
}
