import '../../../core/presentation/presenter.dart';
import '../../reports/model/report.dart';
import '../../reports/model/report_repository.dart';
import '../model/affordability.dart';

class AffordabilityState {
  final bool loading;

  /// Averages to start the form with, in minor units. Null when there is no
  /// full month recorded yet.
  final int? averageIncome, averageSpending;

  /// Why the averages could not be loaded. The form works without them.
  final String? loadError;

  /// Null until the form has been checked.
  final Affordability? result;
  final String? error;
  const AffordabilityState({
    this.loading = false,
    this.averageIncome,
    this.averageSpending,
    this.loadError,
    this.result,
    this.error,
  });
}

/// Works out whether a new instalment is affordable. What the user enters is
/// never saved or sent.
class AffordabilityPresenter extends Presenter<AffordabilityState> {
  /// The same period as Reports starts with, so the averages match.
  static const _monthCount = 6;
  final ReportRepository _repository;
  final DateTime Function() _now;
  String? _owner;
  int _request = 0;

  AffordabilityPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(const AffordabilityState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(const AffordabilityState());
  }

  /// Starts a new check and loads the averages for it.
  Future<void> open() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final now = _now();
    final months = [
      for (var ago = _monthCount - 1; ago >= 0; ago--)
        DateTime(now.year, now.month - ago),
    ];
    emit(const AffordabilityState(loading: true));
    try {
      final totals = await _repository.load(months);
      if (request != _request) return;
      final report = Report([
        for (final (i, month) in months.indexed) (month, totals[i]),
      ]);
      emit(
        AffordabilityState(
          averageIncome: report.averageIncome,
          averageSpending: report.averageSpending,
        ),
      );
    } catch (error) {
      if (request != _request) return;
      emit(AffordabilityState(loadError: error.toString()));
    }
  }

  /// Returns whether there is a result to show.
  bool check(AffordabilityDraft draft) {
    if (_owner == null || disposed || state.loading) return false;
    final error = AffordabilityRules.draft(draft);
    emit(
      AffordabilityState(
        averageIncome: state.averageIncome,
        averageSpending: state.averageSpending,
        loadError: state.loadError,
        result: error == null ? Affordability(draft) : null,
        error: error,
      ),
    );
    return error == null;
  }
}
