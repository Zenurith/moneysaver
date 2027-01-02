import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../../../models/ids.dart';
import '../../categories/model/category.dart';
import '../../categories/model/category_repository.dart';
import '../../money_accounts/model/money_account.dart';
import '../../money_accounts/model/money_account_repository.dart';
import '../../transactions/model/transaction.dart';
import '../../transactions/model/transaction_repository.dart';
import '../model/csv_table.dart';
import '../model/csv_values.dart';
import '../model/file_opener.dart';
import '../model/import_file.dart';
import '../model/import_repository.dart';
import '../model/import_review.dart';

/// Without a [file] the user can choose one. With one they check its columns,
/// and with a [review] what will be imported.
class CsvImportState {
  /// Null until loaded.
  final List<PastImport>? past;
  final ImportFile? file;
  final ImportReview? review;

  /// How many transactions were just imported.
  final int? imported;

  /// [loading] can be left with [CsvImportPresenter.back], but not [saving].
  final bool loading, saving;

  /// [loadError] is about [past]; [error] is about the last step.
  final String? loadError, error;
  CsvImportState({
    List<PastImport>? past,
    this.file,
    this.review,
    this.imported,
    this.loading = false,
    this.saving = false,
    this.loadError,
    this.error,
  }) : past = past == null ? null : List.unmodifiable(past);

  bool get busy => loading || saving;
}

/// Sends [DataChanged] when an import is saved or undone.
class CsvImportPresenter extends Presenter<CsvImportState> {
  final ImportRepository _repository;
  final FileOpener _opener;
  final TransactionRepository _transactions;
  final CategoryRepository _categories;
  final MoneyAccountRepository _accounts;
  final DateTime Function() _now;
  String? _owner;

  /// [_generation] changes with the account, and [_step] whenever the user
  /// leaves what is loading.
  int _generation = 0, _step = 0, _pastRequest = 0;

  /// Shared by the retries of one import.
  String _newId = newUuid();

  CsvImportPresenter(
    this._repository,
    this._opener,
    this._transactions,
    this._categories,
    this._accounts, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(CsvImportState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _step++;
    _pastRequest++;
    emit(CsvImportState());
  }

  /// Starts again without a file, and loads the past imports.
  Future<void> open() async {
    if (_owner == null || state.saving || disposed) return;
    _step++;
    emit(CsvImportState(past: state.past));
    await loadPast();
  }

  Future<void> loadPast() async {
    if (_owner == null || disposed) return;
    final request = ++_pastRequest;
    if (state.loadError != null) _emitPast(state.past, null);
    try {
      final past = await _repository.load();
      if (request == _pastRequest) _emitPast(past, null);
    } catch (error) {
      if (request == _pastRequest) _emitPast(state.past, error.toString());
    }
  }

  void _emitPast(List<PastImport>? past, String? loadError) => emit(
    CsvImportState(
      past: past,
      file: state.file,
      review: state.review,
      imported: state.imported,
      loading: state.loading,
      saving: state.saving,
      loadError: loadError,
      error: state.error,
    ),
  );

  /// Shows a step: all that is not given is cleared.
  void _show({
    ImportFile? file,
    ImportReview? review,
    int? imported,
    bool loading = false,
    bool saving = false,
    String? error,
  }) => emit(
    CsvImportState(
      past: state.past,
      file: file,
      review: review,
      imported: imported,
      loading: loading,
      saving: saving,
      loadError: state.loadError,
      error: error,
    ),
  );

  /// Lets the user choose a file. The [currency] is that of their amounts.
  Future<void> chooseFile(String currency) async {
    if (_owner == null || state.busy || disposed) return;
    final step = ++_step;
    _show(loading: true);
    try {
      final chosen = await _opener.open();
      if (step != _step || disposed) return;
      if (chosen == null) return _show();
      final now = _now();
      final file = ImportFile(
        chosen.name,
        readCsvFile(chosen.bytes),
        today: DateTime(now.year, now.month, now.day),
        currency: currency,
      );
      final other = file.exportCurrency;
      if (other != null && other != currency) {
        throw AppFailure(
          'The amounts in this file are in $other, but yours are in $currency. '
          'Money Saver cannot convert them.',
        );
      }
      _newId = newUuid();
      _show(file: file);
      // The app knows its own files, unless a spreadsheet changed the dates.
      if (other != null && file.unclearDate == null) await review();
    } on AppFailure catch (error) {
      if (step == _step) _show(error: error.message);
    } catch (_) {
      if (step == _step) {
        _show(error: 'This file could not be read. Please try another one.');
      }
    }
  }

  void _changeFile(ImportFile Function(ImportFile file) change) {
    final file = state.file;
    if (file == null || state.review != null || state.busy) return;
    _show(file: change(file));
  }

  void setColumn(CsvColumn column, int? position) =>
      _changeFile((file) => file.withColumn(column, position));

  /// Whether money in and money out have a column each.
  void setSplit(bool split) =>
      _changeFile((file) => file.copyWith(split: split));
  void setDateOrder(DateOrder order) =>
      _changeFile((file) => file.copyWith(chosenOrder: order));
  void setOnlyType(EntryType type) =>
      _changeFile((file) => file.copyWith(onlyType: type));
  void setSwapped(bool swapped) =>
      _changeFile((file) => file.copyWith(swapped: swapped));

  /// Reads all rows and compares them with what is in the app.
  Future<void> review() async {
    final file = state.file;
    if (file == null || state.busy || disposed) return;
    if (file.missing case final missing?) {
      return _show(file: file, error: missing);
    }
    final step = ++_step;
    _show(file: file, loading: true);
    try {
      final (existing, categories, accounts) = await _loadAll(step);
      if (step != _step || disposed) return;
      _show(
        file: file,
        review: ImportReview(
          file.rows,
          existing: existing,
          categories: categories,
          accounts: accounts,
        ),
      );
    } catch (error) {
      if (step == _step) _show(file: file, error: error.toString());
    }
  }

  Future<(List<Transaction>, List<Category>, List<MoneyAccount>)> _loadAll(
    int step,
  ) async {
    final categories = await _categories.load();
    final accounts = await _accounts.loadAccounts();
    final transactions = await _transactions.loadAll(
      const TransactionFilter(),
      stopped: () => step != _step,
    );
    return (transactions, categories, accounts);
  }

  /// Goes back one step, and forgets what was chosen in this one. Does nothing
  /// while saving.
  void back() {
    if (state.saving) return;
    _step++;
    final file = state.file;
    // The columns of the app's own files are only shown for an unclear date.
    final skipped = file?.exportCurrency != null && file?.unclearDate == null;
    _show(file: state.review == null || skipped ? null : file);
  }

  void _changeReview(ImportReview Function(ImportReview review) change) {
    final review = state.review;
    if (review == null || state.busy) return;
    _show(file: state.file, review: change(review));
  }

  /// Switches the row at [index] on or off.
  void toggle(int index) => _changeReview((review) {
    if (review.rows[index].problem != null) return review;
    final included = {...review.included};
    if (!included.remove(index)) included.add(index);
    return review.copyWith(included: included);
  });

  /// Chooses what a category name in the file means.
  void setNamed(FileCategory name, CategoryChoice choice) => _changeReview(
    (review) => review.copyWith(named: {...review.named, name: choice}),
  );

  /// Chooses the category for rows of this type without one.
  void setFallback(EntryType type, String categoryId) => _changeReview(
    (review) =>
        review.copyWith(fallback: {...review.fallback, type: categoryId}),
  );

  /// Chooses the category of one row, and of others [withSameNote].
  void setRowCategory(
    int index,
    String categoryId, {
    bool withSameNote = false,
  }) => _changeReview(
    (review) => review.copyWith(
      byRow: {
        ...review.byRow,
        for (final i in withSameNote ? review.sameNote(index) : [index])
          i: (id: categoryId, newName: null),
      },
    ),
  );

  /// Null for no money account.
  void setMoneyAccount(String? id) =>
      _changeReview((review) => review.copyWith(accountId: () => id));
  void setFileAccounts(bool use) =>
      _changeReview((review) => review.copyWith(fileAccounts: use));

  /// Saves everything that is switched on.
  Future<bool> import() async {
    final file = state.file, review = state.review;
    if (file == null || review == null) return false;
    if (state.busy || disposed) return false;
    if (review.invalid case final invalid?) {
      _show(file: file, review: review, error: invalid);
      return false;
    }
    final generation = _generation;
    _show(file: file, review: review, saving: true);
    try {
      final items = review.items;
      await _repository.save(_newId, file.name, items);
      if (generation != _generation || disposed) return false;
      _show(imported: items.length);
      effect(const DataChanged());
      unawaited(loadPast());
      return true;
    } catch (error) {
      if (generation == _generation) {
        _show(file: file, review: review, error: error.toString());
      }
      return false;
    }
  }

  /// Deletes a past import with its transactions.
  Future<bool> undo(String id) async {
    if (_owner == null || state.busy || disposed) return false;
    final generation = _generation;
    _show(saving: true);
    try {
      await _repository.undo(id);
      if (generation != _generation || disposed) return false;
      _show();
      effect(const DataChanged());
      unawaited(loadPast());
      return true;
    } catch (error) {
      if (generation == _generation) _show(error: error.toString());
      return false;
    }
  }
}
