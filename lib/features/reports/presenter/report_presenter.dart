import '../../../core/presentation/presenter.dart';
import '../model/report.dart';
import '../model/report_repository.dart';

class ReportState {
  final int monthCount;

  /// Null until the period has loaded.
  final Report? report;
  final bool loading;
  final String? error;
  const ReportState({
    this.monthCount = 6,
    this.report,
    this.loading = false,
    this.error,
  });
}

/// Loads only while the Reports tab is open, because a report takes one
/// request per month.
class ReportPresenter extends Presenter<ReportState> {
  static const periods = [6, 12];
  final ReportRepository _repository;
  final DateTime Function() _now;
  String? _owner;
  int _request = 0;
  bool _visible = false, _stale = true;
  DateTime? _loadedOn;

  ReportPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(const ReportState());

  DateTime get _thisMonth {
    final now = _now();
    return DateTime(now.year, now.month);
  }

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    _visible = false;
    _stale = true;
    emit(const ReportState());
  }

  Future<void> setVisible(bool visible) async {
    _visible = visible;
    if (visible && (_stale || _loadedOn != _thisMonth)) await reload();
  }

  /// Call when transactions change.
  Future<void> invalidate() async {
    _stale = true;
    if (_visible) await reload();
  }

  Future<void> showMonths(int count) async {
    if (_owner == null || count == state.monthCount || disposed) return;
    emit(ReportState(monthCount: count));
    await reload();
  }

  /// Keeps showing the current report while a newer one loads.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final count = state.monthCount;
    final previous = state.report;
    final current = _thisMonth;
    final months = [
      for (var ago = count - 1; ago >= 0; ago--)
        DateTime(current.year, current.month - ago),
    ];
    // Cleared first, so a change made during loading marks it stale again.
    _stale = false;
    _loadedOn = current;
    emit(ReportState(monthCount: count, report: previous, loading: true));
    try {
      final totals = await _repository.load(months);
      if (request != _request) return;
      emit(
        ReportState(
          monthCount: count,
          report: Report([for (final (i, m) in months.indexed) (m, totals[i])]),
        ),
      );
    } catch (error) {
      if (request != _request) return;
      _stale = true;
      emit(
        ReportState(
          monthCount: count,
          report: previous,
          error: error.toString(),
        ),
      );
    }
  }
}
