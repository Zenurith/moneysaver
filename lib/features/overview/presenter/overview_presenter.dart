import '../../../core/presentation/presenter.dart';
import '../model/month_summary.dart';
import '../model/overview_repository.dart';

class OverviewState {
  final DateTime month;

  /// Null until the month has loaded.
  final MonthSummary? summary;
  final bool loading;
  final String? error;
  const OverviewState({
    required this.month,
    this.summary,
    this.loading = false,
    this.error,
  });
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
    emit(OverviewState(month: _monthOf(month)));
    await reload();
  }

  /// Keeps showing the current figures while newer ones load.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final month = state.month;
    final previous = state.summary;
    emit(OverviewState(month: month, summary: previous, loading: true));
    try {
      final summary = await _repository.load(month);
      if (request == _request) {
        emit(OverviewState(month: month, summary: summary));
      }
    } catch (error) {
      if (request == _request) {
        emit(
          OverviewState(
            month: month,
            summary: previous,
            error: error.toString(),
          ),
        );
      }
    }
  }
}
