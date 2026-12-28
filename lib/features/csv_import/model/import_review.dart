import '../../../models/finance.dart';
import '../../categories/model/category.dart';
import '../../money_accounts/model/money_account.dart';
import '../../transactions/model/transaction.dart';
import 'import_file.dart';
import 'import_repository.dart';

/// One of the user's categories, or a new one with this name.
typedef CategoryChoice = ({String? id, String? newName});

/// A category name in the file, in small letters, with the type of its rows.
typedef FileCategory = ({EntryType type, String key});

/// What will be imported: the rows of a file with everything the user chose.
class ImportReview {
  static const _maxCategoryName = 40;
  final List<ImportRow> rows;
  final List<Category> categories;
  final List<MoneyAccount> accounts;

  /// Positions in [rows]. A duplicate starts switched off.
  final Set<int> duplicates, included;

  /// The choice for each name that matches none of the user's categories.
  final Map<FileCategory, CategoryChoice> named;

  /// The category for rows without one, by type.
  final Map<EntryType, String> fallback;

  /// Chosen for single rows, by position.
  final Map<int, CategoryChoice> byRow;
  final String? accountId;

  /// Uses the account names in the file where they match.
  final bool fileAccounts;
  ImportReview._({
    required this.rows,
    required this.categories,
    required this.accounts,
    required this.duplicates,
    required Set<int> included,
    required Map<FileCategory, CategoryChoice> named,
    Map<EntryType, String> fallback = const {},
    Map<int, CategoryChoice> byRow = const {},
    this.accountId,
    this.fileAccounts = false,
  }) : included = Set.unmodifiable(included),
       named = Map.unmodifiable(named),
       fallback = Map.unmodifiable(fallback),
       byRow = Map.unmodifiable(byRow);

  /// Compares [rows] with the transactions there are already. One of those
  /// makes only one equal row a duplicate.
  factory ImportReview(
    List<ImportRow> rows, {
    required Iterable<Transaction> existing,
    required List<Category> categories,
    required List<MoneyAccount> accounts,
  }) {
    final known = <(String, EntryType, int, String), int>{};
    for (final t in existing) {
      final key = (dateOf(t.date), t.type, t.amount, t.note.trim());
      known[key] = (known[key] ?? 0) + 1;
    }
    final duplicates = <int>{}, included = <int>{};
    for (final (i, row) in rows.indexed) {
      if (row.problem != null) continue;
      final key = (dateOf(row.date), row.type, row.amount, row.note);
      final left = known[key] ?? 0;
      if (left > 0) known[key] = left - 1;
      (left > 0 ? duplicates : included).add(i);
    }
    final sorted = [...categories]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final mine = {for (final c in sorted) (type: c.type, key: _key(c.name))};
    // The first spelling in the file is the one for a new category.
    final named = <FileCategory, CategoryChoice>{};
    for (final row in rows) {
      if (row.problem != null || row.category.isEmpty) continue;
      final name = _nameOf(row);
      if (mine.contains(name)) continue;
      named[name] ??= (id: null, newName: newCategoryName(row.category));
    }
    return ImportReview._(
      rows: List.unmodifiable(rows),
      categories: List.unmodifiable(sorted),
      accounts: List.unmodifiable(accounts),
      duplicates: Set.unmodifiable(duplicates),
      included: included,
      named: named,
    );
  }

  static String _key(String name) => name.trim().toLowerCase();
  static FileCategory _nameOf(ImportRow row) =>
      (type: row.type, key: _key(row.category));

  /// The name in the file, cut to what a category name can hold.
  static String newCategoryName(String name) =>
      String.fromCharCodes(name.trim().runes.take(_maxCategoryName)).trim();

  ImportReview copyWith({
    Set<int>? included,
    Map<FileCategory, CategoryChoice>? named,
    Map<EntryType, String>? fallback,
    Map<int, CategoryChoice>? byRow,
    String? Function()? accountId,
    bool? fileAccounts,
  }) => ImportReview._(
    rows: rows,
    categories: categories,
    accounts: accounts,
    duplicates: duplicates,
    included: included ?? this.included,
    named: named ?? this.named,
    fallback: fallback ?? this.fallback,
    byRow: byRow ?? this.byRow,
    accountId: accountId == null ? this.accountId : accountId(),
    fileAccounts: fileAccounts ?? this.fileAccounts,
  );

  List<Category> ofType(EntryType type) => [
    for (final category in categories)
      if (category.type == type) category,
  ];

  late final Map<FileCategory, String> _ids = {
    for (final c in categories) (type: c.type, key: _key(c.name)): c.id,
  };
  late final Map<String, String> _names = {
    for (final c in categories) c.id: c.name,
  };

  /// The positions with a problem, which are never imported.
  late final List<int> problems = [
    for (final (i, row) in rows.indexed)
      if (row.problem != null) i,
  ];

  /// The positions that are neither a problem nor a duplicate.
  late final List<int> fresh = [
    for (final (i, row) in rows.indexed)
      if (row.problem == null && !duplicates.contains(i)) i,
  ];

  /// The category of the row at [index], or null while there is none.
  CategoryChoice? choiceOf(int index) {
    if (byRow[index] case final choice?) return choice;
    final row = rows[index];
    final id = row.category.isEmpty ? fallback[row.type] : _ids[_nameOf(row)];
    return id == null ? named[_nameOf(row)] : (id: id, newName: null);
  }

  /// What to call the category of the row at [index].
  String? categoryLabel(int index) => switch (choiceOf(index)) {
    null => null,
    (:final id?, newName: _) => _names[id],
    (id: _, :final newName) => '$newName (new)',
  };

  /// The types that have rows to import without a category in the file.
  late final Set<EntryType> withoutCategory = {
    for (final i in included)
      if (rows[i].category.isEmpty && !byRow.containsKey(i)) rows[i].type,
  };

  /// The rows with the same note as the one at [index], itself included.
  List<int> sameNote(int index) => [
    for (final (i, row) in rows.indexed)
      if (i == index ||
          row.problem == null &&
              row.note.isNotEmpty &&
              row.note == rows[index].note &&
              row.type == rows[index].type)
        i,
  ];

  late final Map<String, String> _accountIds = {
    for (final account in accounts) _key(account.name): account.id,
  };

  /// Whether the file names at least one of the user's accounts.
  late final bool namesAccounts = rows.any(
    (row) => row.problem == null && _accountIds.containsKey(_key(row.account)),
  );

  /// The names in the file that match none of the user's accounts.
  late final Set<String> unknownAccounts = {
    for (final row in rows)
      if (row.problem == null &&
          row.account.isNotEmpty &&
          !_accountIds.containsKey(_key(row.account)))
        row.account,
  };

  String? _accountOf(ImportRow row) =>
      (fileAccounts ? _accountIds[_key(row.account)] : null) ?? accountId;

  /// The accounts whose balance changes, with the new balance.
  late final List<(MoneyAccount, int)> balances = () {
    final change = <String, int>{};
    for (final i in included) {
      final row = rows[i];
      final id = _accountOf(row);
      if (id == null) continue;
      final amount = row.type == EntryType.income ? row.amount : -row.amount;
      change[id] = (change[id] ?? 0) + amount;
    }
    return [
      for (final account in accounts)
        if (change[account.id] case final amount?)
          (account, account.balance + amount),
    ];
  }();

  int total(EntryType type) => included.fold(
    0,
    (sum, i) => rows[i].type == type ? sum + rows[i].amount : sum,
  );

  /// Why it cannot be imported yet, or null.
  String? get invalid => included.isEmpty
      ? 'Choose at least one transaction'
      : included.any((i) => choiceOf(i) == null)
      ? 'Choose a category for the transactions without one'
      : null;

  /// Everything to import, in the order of the file.
  List<ImportItem> get items => [
    for (final (i, row) in rows.indexed)
      if (included.contains(i))
        ImportItem(
          type: row.type,
          amount: row.amount,
          date: row.date,
          note: row.note,
          categoryId: choiceOf(i)!.id,
          newCategory: choiceOf(i)!.newName,
          moneyAccountId: _accountOf(row),
        ),
  ];
}
