import 'dart:async';

import '../../../core/model/saved_copy.dart';
import '../../../core/presentation/presenter.dart';
import '../model/transaction.dart';
import '../model/transaction_repository.dart';

class RecentChoices {
  /// Ids, the most used first.
  final List<String> categoryIds;

  /// The money account of the latest transaction that has one.
  final String? moneyAccountId;

  /// The newest first. Their notes show which category goes with a word.
  final List<Transaction> transactions;
  const RecentChoices({
    this.categoryIds = const [],
    this.moneyAccountId,
    this.transactions = const [],
  });
}

/// What the latest transactions used. Only decides the order of choices and
/// what is preselected, so a failed load is not shown.
class RecentChoicesPresenter extends Presenter<RecentChoices> {
  static const _sample = 100;
  final TransactionRepository _repository;
  final SavedCopy<List<Transaction>>? _copy;
  String? _owner;
  int _request = 0;
  bool _loaded = false;
  RecentChoicesPresenter(this._repository, {this._copy})
    : super(const RecentChoices());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    _loaded = false;
    emit(const RecentChoices());
    if (owner == null) return _copy?.clear();
    unawaited(_showCopy(owner));
    await reload();
  }

  /// Until they are loaded, or instead when there is no connection.
  Future<void> _showCopy(String owner) async {
    final items = await _copy?.read(owner);
    if (items == null || _loaded || owner != _owner) return;
    emit(_choices(items));
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    try {
      final page = await _repository.load(
        const TransactionFilter(),
        offset: 0,
        limit: _sample,
      );
      if (request != _request) return;
      _loaded = true;
      emit(_choices(page.items));
      unawaited(_copy?.write(_owner!, page.items));
    } catch (_) {
      // Keeps what it had.
    }
  }

  static RecentChoices _choices(List<Transaction> recent) => RecentChoices(
    categoryIds: rank(recent),
    moneyAccountId: recent
        .map((item) => item.moneyAccountId)
        .nonNulls
        .firstOrNull,
    transactions: List.unmodifiable(recent),
  );

  /// [recent] has the newest first, which decides between equal counts.
  static List<String> rank(List<Transaction> recent) {
    final counts = <String, int>{};
    for (final item in recent) {
      counts.update(item.categoryId, (n) => n + 1, ifAbsent: () => 1);
    }
    final order = [...counts.keys];
    final position = {for (final (i, id) in order.indexed) id: i};
    return List.unmodifiable(
      order..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : position[a]!.compareTo(position[b]!);
      }),
    );
  }
}
