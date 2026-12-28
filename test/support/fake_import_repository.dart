import 'dart:async';

import 'package:pratical/features/csv_import/model/import_repository.dart';
import 'package:pratical/features/transactions/model/transaction.dart';

import 'fake_category_repository.dart';
import 'fake_transaction_repository.dart';

/// Saves imports into the fake transactions and categories.
class FakeImportRepository implements ImportRepository {
  final FakeTransactionRepository transactions;
  final FakeCategoryRepository categories;
  FakeImportRepository(this.transactions, this.categories);
  final imports = <String, ({String fileName, List<ImportItem> items})>{};
  final saves = <String>[];
  Object? loadError, changeError;

  /// Saves the change but still fails, like a connection lost mid-reply.
  bool loseReply = false;
  Completer<void>? changeGate;

  Iterable<String> _rows(String id) =>
      transactions.stored.keys.where((key) => key.startsWith('$id/')).toList();

  @override
  Future<List<PastImport>> load() async {
    if (loadError != null) throw loadError!;
    return [
      for (final MapEntry(key: id, value: import)
          in imports.entries.toList().reversed)
        PastImport(
          id: id,
          fileName: import.fileName,
          importedAt: DateTime(2026, 12, 24),
          count: _rows(id).length,
        ),
    ];
  }

  Future<void> _change(void Function() apply) async {
    await changeGate?.future;
    if (loseReply) apply();
    if (changeError != null) throw changeError!;
    apply();
  }

  void _remove(String id) {
    imports.remove(id);
    _rows(id).forEach(transactions.stored.remove);
  }

  @override
  Future<void> save(String id, String fileName, List<ImportItem> items) {
    saves.add(id);
    return _change(() {
      _remove(id);
      imports[id] = (fileName: fileName, items: items);
      for (final (i, item) in items.indexed) {
        final name = item.newCategory;
        if (name != null && !categories.stored.any((c) => c.id == name)) {
          categories.stored = [
            ...categories.stored,
            testCategory(name, name, type: item.type),
          ];
        }
        transactions.put(
          Transaction(
            id: '$id/$i',
            type: item.type,
            categoryId: item.categoryId ?? name!,
            amount: item.amount,
            date: item.date,
            note: item.note,
            moneyAccountId: item.moneyAccountId,
          ),
        );
      }
    });
  }

  @override
  Future<void> undo(String id) => _change(() => _remove(id));
}
