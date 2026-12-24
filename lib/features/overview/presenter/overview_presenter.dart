import '../../../core/presentation/presenter.dart';
import '../model/month_summary.dart';
import '../model/overview_repository.dart';

class OverviewState {
  final DateTime month;

  /// Null until a month has loaded. While another month loads, these are
  /// still the figures of [summaryMonth].
  final MonthSummary? summary;
  final DateTime? summaryMonth;
  final bool loading;
  final String? error;
  const OverviewState({
    required this.month,
    this.summary,
    this.summaryMonth,
    this.loading = false,
    this.error,
  });

  /// Whether the figures belong to a month other than the chosen one.
  bool get outdated => summary != null && summaryMonth != month;
}

class OverviewPresenter extends Presenter<OverviewState> {
  final OverviewRepository _repository;
  final DateTime Function() _now;
  String? _owner;
  int _request = 0;

  OverviewPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(OverviewState(month: _monthOf((now ?? DateTime.now)())));

  static DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(OverviewState(month: _monthOf(_now())));
    if (owner != null) await reload();
  }

  Future<void> showMonth(DateTime month) async {
    if (_owner == null || disposed) return;
    emit(
      OverviewState(
        month: _monthOf(month),
        summary: state.summary,
        summaryMonth: state.summaryMonth,
      ),
    );
    await reload();
  }

  /// Keeps showing the current figures while newer ones load.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final month = state.month;
    final previous = state;
    emit(
      OverviewState(
        month: month,
        summary: previous.summary,
        summaryMonth: previous.summaryMonth,
        loading: true,
      ),
    );
    try {
      final summary = await _repository.load(month);
      if (request == _request) {
        emit(
          OverviewState(month: month, summary: summary, summaryMonth: month),
        );
      }
    } catch (error) {
      if (request == _request) {
        emit(
          OverviewState(
            month: month,
            // Figures of another month would be wrong here for good.
            summary: previous.outdated ? null : previous.summary,
            summaryMonth: previous.outdated ? null : previous.summaryMonth,
            error: error.toString(),
          ),
        );
      }
    }
  }
}
