import 'dart:async';

import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/features/transactions/model/waiting_transaction.dart';

class FakeSavedCopy<T> implements SavedCopy<T> {
  String? owner;
  T? value;

  /// Makes reading wait.
  Completer<void>? gate;

  @override
  Future<T?> read(String owner) async {
    final found = owner == this.owner ? value : null;
    await gate?.future;
    return found;
  }

  @override
  Future<void> write(String owner, T value) async {
    this.owner = owner;
    this.value = value;
  }

  @override
  Future<void> clear() async => owner = value = null;
}

class FakeWaitingTransactionRepository implements WaitingTransactionRepository {
  final stored = <String, List<WaitingTransaction>>{};
  Object? error;

  /// Makes writing wait.
  Completer<void>? saveGate;

  @override
  Future<List<WaitingTransaction>> load(String owner) async {
    if (error != null) throw error!;
    return stored[owner] ?? const [];
  }

  @override
  Future<void> save(String owner, List<WaitingTransaction> items) async {
    await saveGate?.future;
    if (error != null) throw error!;
    items.isEmpty ? stored.remove(owner) : stored[owner] = items;
  }
}
