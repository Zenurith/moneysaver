import '../../../models/finance.dart';

/// A transaction to import. It has either a category or the name of a new one.
class ImportItem {
  final EntryType type;
  final int amount;
  final DateTime date;
  final String note;
  final String? categoryId, newCategory, moneyAccountId;
  const ImportItem({
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    this.categoryId,
    this.newCategory,
    this.moneyAccountId,
  });
}

/// An import made earlier.
class PastImport {
  final String id, fileName;
  final DateTime importedAt;

  /// Its transactions that are still there.
  final int count;
  const PastImport({
    required this.id,
    required this.fileName,
    required this.importedAt,
    required this.count,
  });
}

abstract interface class ImportRepository {
  /// The most imports [load] returns.
  static const maxImports = 50;

  /// The latest imports, newest first.
  Future<List<PastImport>> load();

  /// Saves every item and new category, or nothing. Repeating it with the same
  /// [id] replaces the first attempt, so a retry is safe.
  Future<void> save(String id, String fileName, List<ImportItem> items);

  /// Deletes an import with all its transactions.
  Future<void> undo(String id);
}
