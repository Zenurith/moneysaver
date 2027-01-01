import 'dart:async';

import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../transactions/model/transaction.dart';
import '../../transactions/model/transaction_repository.dart';
import '../../transactions/model/waiting_transaction.dart';
import '../model/picture_text.dart';
import '../model/scan.dart';

class ScanState {
  final bool busy;
  final String? error;
  const ScanState({this.busy = false, this.error});
}

/// Reads a picture for the form of a new transaction. It never saves anything.
class ScanPresenter extends Presenter<ScanState> {
  final PictureReader _reader;
  final TransactionRepository _transactions;
  final DateTime Function() _now;
  final TransactionKeeper? _keeper;
  String? _owner;

  /// Changes with the account and with every new form.
  int _generation = 0;

  /// The spending of a month, by its period, while the form is open.
  final _months = <String, Future<List<Transaction>>>{};

  ScanPresenter(
    this._reader,
    this._transactions, {
    DateTime Function()? now,
    this._keeper,
  }) : _now = now ?? DateTime.now,
       super(const ScanState());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    begin();
    if (owner != null) await _reader.deleteLeftovers();
  }

  /// Call when the form opens.
  void begin() {
    _generation++;
    _months.clear();
    emit(const ScanState());
  }

  /// Null when there is nothing to fill in, because the user went back or it
  /// failed.
  Future<Scan?> scan({required bool camera}) async {
    if (_owner == null || state.busy || disposed) return null;
    final generation = _generation;
    emit(const ScanState(busy: true));
    try {
      final found = await _reader.read(camera: camera);
      if (generation != _generation || disposed) return null;
      emit(const ScanState());
      if (found == null) return null;
      final now = _now();
      return readScan(
        found,
        photo: camera,
        today: DateTime(now.year, now.month, now.day),
      );
    } catch (error) {
      if (generation == _generation) emit(ScanState(error: error.toString()));
      return null;
    }
  }

  /// Whether there is already spending of [amount] on [date], also when it still
  /// waits to be sent. Null when that is not known, such as without a
  /// connection.
  Future<bool?> isRecorded(int amount, DateTime date) async {
    if (_owner == null || disposed) return null;
    if (_keeper?.keepsSpending(amount, date) ?? false) return true;
    final generation = _generation;
    final period = periodOf(date);
    try {
      final month = await (_months[period] ??= _transactions.loadAll(
        TransactionFilter(
          month: DateTime(date.year, date.month),
          type: EntryType.expense,
        ),
        stopped: () => generation != _generation || disposed,
      ));
      if (generation != _generation || disposed) return null;
      return month.any(
        (t) => t.amount == amount && dateOf(t.date) == dateOf(date),
      );
    } catch (_) {
      if (generation == _generation) _months.remove(period);
      return null;
    }
  }
}
