import 'dart:async';

import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/budgets/model/budget_repository.dart';
import 'package:pratical/models/category_total.dart';
import 'package:pratical/models/finance.dart';

import 'fake_transaction_repository.dart';

/// Keeps budgets in memory and measures them against the fake transactions.
class FakeBudgetRepository implements BudgetRepository {
  final FakeTransactionRepository transactions;
  FakeBudgetRepository(this.transactions);
  final stored = <String, BudgetDraft>{};
  final changes = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? loadGate, changeGate;

  void put(
    String id, {
    String? categoryId,
    int limit = 10000,
    int alertThreshold = 80,
    DateTime? month,
  }) => stored[id] = BudgetDraft(
    month: month ?? DateTime(2026, 12),
    categoryId: categoryId,
    limit: limit,
    alertThreshold: alertThreshold,
  );

  @override
  Future<List<BudgetProgress>> load(DateTime month) async {
    final result = budgetProgress(
      [
        for (final MapEntry(key: id, value: draft) in stored.entries)
          if (draft.month == month)
            Budget(
              id: id,
              categoryId: draft.categoryId,
              limit: draft.limit,
              alertThreshold: draft.alertThreshold,
            ),
      ],
      [
        for (final t in transactions.stored.values)
          if (periodOf(t.date) == periodOf(month))
            CategoryTotal(
              type: t.type,
              categoryId: t.categoryId,
              amount: t.amount,
            ),
      ],
    );
    final error = loadError;
    await loadGate?.future;
    if (error != null) throw error;
    return result;
  }

  Future<T> _change<T>(String name, T Function() apply) async {
    changes.add(name);
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    return apply();
  }

  @override
  Future<void> add(String id, BudgetDraft draft) =>
      _change('add', () => stored[id] = draft);
  @override
  Future<void> update(String id, BudgetDraft draft) =>
      _change('update $id', () => stored[id] = draft);
  @override
  Future<void> delete(String id) =>
      _change('delete $id', () => stored.remove(id));

  @override
  Future<int> copy({required DateTime from, required DateTime to}) =>
      _change('copy', () {
        final source = [
          for (final draft in stored.values)
            if (draft.month == from) draft,
        ];
        for (final draft in source) {
          put(
            'copy ${draft.categoryId}',
            categoryId: draft.categoryId,
            limit: draft.limit,
            alertThreshold: draft.alertThreshold,
            month: to,
          );
        }
        return source.length;
      });
}
