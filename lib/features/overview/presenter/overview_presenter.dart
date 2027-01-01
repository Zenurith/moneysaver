import 'dart:async';

import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../model/month_summary.dart';
import '../model/overview_repository.dart';

class OverviewState {
  final DateTime month;

  /// Null until a month has loaded. While another month loads, these are
  /// still the figures of [summaryMonth].
  final MonthSummary? summary;
  final DateTime? summaryMonth;

  /// When [summary] was loaded.
  final DateTime? updatedAt;

  /// Whether [summary] is the copy kept on this device, which can be old.
  final bool fromCopy;
  final bool loading;
  final String? error;
  const OverviewState({
    required this.month,
    this.summary,
    this.summaryMonth,
    this.updatedAt,
    this.fromCopy = false,
    this.loading = false,
    this.error,
  });

  /// Whether the figures belong to a month other than the chosen one.
  bool get outdated => summary != null && summaryMonth != month;

  /// Whether to say when the figures were loaded, because newer ones did not
  /// load.
  bool get stale => summary != null && (fromCopy || error != null);

  /// The same figures, for [month].
  OverviewState _keep({DateTime? month, bool loading = false, String? error}) =>
      OverviewState(
        month: month ?? this.month,
        summary: summary,
        summaryMonth: summaryMonth,
        updatedAt: updatedAt,
        fromCopy: fromCopy,
        loading: loading,
        error: error,
      );
}

class OverviewPresenter extends Presenter<OverviewState> {
  final OverviewRepository _repository;
  final DateTime Function() _now;
  final SavedCopy<Loaded<SavedMonth>>? _copy;
  String? _owner;
  int _request = 0;

  OverviewPresenter(this._repository, {DateTime Function()? now, this._copy})
    : _now = now ?? DateTime.now,
      super(OverviewState(month: _monthOf((now ?? DateTime.now)())));

  DateTime get today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(OverviewState(month: _monthOf(_now())));
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Only for the month it is about, and never in place of loaded figures.
  Future<void> _showCopy(String owner) async {
    final copy = await _copy?.read(owner);
    if (copy == null ||
        owner != _owner ||
        copy.value.month != state.month ||
        (state.summary != null && !state.outdated)) {
      return;
    }
    emit(
      OverviewState(
        month: state.month,
        summary: copy.value.summary,
        summaryMonth: copy.value.month,
        updatedAt: copy.at,
        fromCopy: true,
        loading: state.loading,
        error: state.error,
      ),
    );
  }

  Future<void> showMonth(DateTime month) async {
    if (_owner == null || disposed) return;
    emit(state._keep(month: _monthOf(month)));
    await reload();
  }

  /// Keeps showing the current figures while newer ones load.
  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    final month = state.month;
    emit(state._keep(loading: true));
    try {
      final summary = await _repository.load(month);
      if (request == _request) {
        final now = _now();
        emit(
          OverviewState(
            month: month,
            summary: summary,
            summaryMonth: month,
            updatedAt: now,
          ),
        );
        if (month == _monthOf(now)) {
          final saved = (month: month, summary: summary);
          unawaited(_copy?.write(_owner!, Loaded(saved, now)));
        }
      }
    } catch (error) {
      if (request != _request) return;
      emit(
        // Figures of another month would be wrong here for good.
        state.outdated
            ? OverviewState(month: month, error: error.toString())
            : state._keep(error: error.toString()),
      );
      if (state.summary == null) await _showCopy(_owner!);
    }
  }
}
