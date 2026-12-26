import 'dart:convert';

import '../../../core/model/app_failure.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../categories/model/category_repository.dart';
import '../../money_accounts/model/money_account_repository.dart';
import '../../transactions/model/transaction.dart';
import '../../transactions/model/transaction_repository.dart';
import '../model/file_sharer.dart';
import '../model/transaction_csv.dart';

class ExportState {
  /// Null exports every transaction.
  final DateTime? month;
  final bool busy;
  final String? error;
  const ExportState({this.month, this.busy = false, this.error});
}

class ExportPresenter extends Presenter<ExportState> {
  static const _pageSize = 500;
  final TransactionRepository _transactions;
  final CategoryRepository _categories;
  final MoneyAccountRepository _accounts;
  final FileSharer _sharer;
  final DateTime Function() _now;
  String? _owner;
  int _generation = 0;

  ExportPresenter(
    this._transactions,
    this._categories,
    this._accounts,
    this._sharer, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const ExportState());

  DateTime get thisMonth {
    final now = _now();
    return DateTime(now.year, now.month);
  }

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    emit(const ExportState());
  }

  void setMonth(DateTime? month) {
    if (state.busy) return;
    emit(
      ExportState(
        month: month == null ? null : DateTime(month.year, month.month),
      ),
    );
  }

  /// Collects the transactions and opens the share menu.
  Future<void> export(String currency) async {
    if (_owner == null || state.busy || disposed) return;
    final generation = _generation, month = state.month;
    emit(ExportState(month: month, busy: true));
    String? failure;
    try {
      final categories = await _categories.load();
      final accounts = await _accounts.loadAccounts();
      final transactions = await _loadAll(month, generation);
      // Never offers one user's data after another has signed in.
      if (generation != _generation || disposed) return;
      if (transactions.isEmpty) {
        throw AppFailure(
          month == null
              ? 'There are no transactions to export.'
              : 'There are no transactions in ${monthLabel(month)}.',
        );
      }
      final csv = transactionCsv(
        transactions,
        categoryNames: {for (final c in categories) c.id: c.name},
        accountNames: {for (final a in accounts) a.id: a.name},
        currency: currency,
      );
      await _sharer.share(
        month == null
            ? 'money-saver-all-${dateOf(_now())}.csv'
            : 'money-saver-${periodOf(month)}.csv',
        // The mark tells Excel that the text is UTF-8.
        utf8.encode('\uFEFF$csv'),
        mimeType: 'text/csv',
      );
    } on AppFailure catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'The file could not be shared. Please try again.';
    }
    if (generation == _generation) {
      emit(ExportState(month: month, error: failure));
    }
  }

  Future<List<Transaction>> _loadAll(DateTime? month, int generation) async {
    // By id, in case one added meanwhile shifts the pages.
    final all = <String, Transaction>{};
    for (var offset = 0; generation == _generation; offset += _pageSize) {
      final page = await _transactions.load(
        TransactionFilter(month: month),
        offset: offset,
        limit: _pageSize,
      );
      for (final transaction in page.items) {
        all[transaction.id] = transaction;
      }
      if (!page.hasMore) break;
    }
    return [...all.values];
  }
}
