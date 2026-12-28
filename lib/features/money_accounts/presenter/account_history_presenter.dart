import 'dart:math';

import '../../../core/presentation/presenter.dart';
import '../model/account_record.dart';
import '../model/money_account_repository.dart';

class AccountHistoryState {
  /// Newest first, and null until loaded.
  final List<AccountRecord>? records;
  final bool loading, loadingMore, hasMore;
  final String? loadError;
  AccountHistoryState({
    List<AccountRecord>? records,
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.loadError,
  }) : records = records == null ? null : List.unmodifiable(records);
}

/// The records of the money account that is on show.
class AccountHistoryPresenter extends Presenter<AccountHistoryState> {
  static const pageSize = 50;

  /// Supabase returns at most 1,000 rows per request by default.
  static const _maxReload = 500;
  final MoneyAccountRepository _repository;
  String? _owner, _accountId;

  /// Changes with every new list.
  int _request = 0;
  AccountHistoryPresenter(this._repository) : super(AccountHistoryState());

  /// [owner] is the signed-in user, as in every presenter.
  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _accountId = null;
    _request++;
    emit(AccountHistoryState());
  }

  /// Call when the money account with this id is shown.
  Future<void> open(String accountId) async {
    if (_owner == null || disposed) return;
    _accountId = accountId;
    emit(AccountHistoryState());
    await reload();
  }

  /// Call when it is no longer shown, so changes do not load it again.
  void close() => _accountId = null;

  /// Does nothing while no account is shown.
  Future<void> reload() async {
    final accountId = _accountId;
    if (accountId == null || disposed) return;
    final request = ++_request;
    final records = state.records;
    emit(
      AccountHistoryState(
        records: records,
        hasMore: state.hasMore,
        loading: true,
      ),
    );
    try {
      final page = await _repository.loadHistory(
        accountId,
        offset: 0,
        limit: max(pageSize, min(records?.length ?? 0, _maxReload)),
      );
      if (request != _request) return;
      emit(AccountHistoryState(records: page.items, hasMore: page.hasMore));
    } catch (error) {
      if (request != _request) return;
      emit(
        AccountHistoryState(
          records: records,
          hasMore: state.hasMore,
          loadError: error.toString(),
        ),
      );
    }
  }

  Future<void> loadMore() async {
    final accountId = _accountId, records = state.records;
    if (accountId == null || records == null || disposed) return;
    if (state.loading || state.loadingMore || !state.hasMore) return;
    final request = _request;
    emit(
      AccountHistoryState(records: records, hasMore: true, loadingMore: true),
    );
    try {
      final page = await _repository.loadHistory(
        accountId,
        offset: records.length,
        limit: pageSize,
      );
      if (request != _request) return;
      final known = {for (final record in records) record.id};
      emit(
        AccountHistoryState(
          records: [
            ...records,
            // Rows shift between pages when another device adds one.
            for (final record in page.items)
              if (!known.contains(record.id)) record,
          ],
          hasMore: page.hasMore,
        ),
      );
    } catch (error) {
      if (request != _request) return;
      emit(
        AccountHistoryState(
          records: records,
          hasMore: true,
          loadError: error.toString(),
        ),
      );
    }
  }
}
