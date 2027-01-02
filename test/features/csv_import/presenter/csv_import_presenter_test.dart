import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/csv_import/presenter/csv_import_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_category_repository.dart';
import '../../../support/fake_file_opener.dart';
import '../../../support/fake_import_repository.dart';
import '../../../support/fake_money_account_repository.dart';
import '../../../support/fake_transaction_repository.dart';

const _export =
    'Date,Type,Category,Account,Amount (MYR),Note\n'
    '2026-12-01,Expense,Food,,5.00,Kopi\n'
    '2026-12-02,Expense,Pets,,7.00,Cat\n';

void main() {
  late FakeTransactionRepository transactions;
  late FakeImportRepository repository;
  late FakeFileOpener opener;
  late CsvImportPresenter presenter;
  late int changes;
  setUp(() {
    transactions = FakeTransactionRepository();
    final categories = FakeCategoryRepository();
    repository = FakeImportRepository(transactions, categories);
    opener = FakeFileOpener()..text = _export;
    changes = 0;
    presenter =
        CsvImportPresenter(
            repository,
            opener,
            transactions,
            categories,
            FakeMoneyAccountRepository(transactions),
            now: () => DateTime(2026, 12, 24),
          )
          ..setAccount('a')
          ..effects.listen((effect) {
            if (effect is DataChanged) changes++;
          });
  });
  tearDown(() => presenter.dispose());

  test('imports its own export once, and undoes it', () async {
    await presenter.open();
    await presenter.chooseFile('MYR');
    expect(presenter.state.review, isNotNull, reason: 'no columns to check');
    repository
      ..loseReply = true
      ..changeError = const AppFailure('offline');
    expect(await presenter.import(), isFalse);
    expect(presenter.state.error, 'offline');
    expect(presenter.state.review, isNotNull, reason: 'the choices stay');
    repository.changeError = null;
    expect(await presenter.import(), isTrue);
    await pumpEventQueue();
    expect(repository.saves.toSet(), hasLength(1), reason: 'the same id');
    expect(transactions.stored, hasLength(2));
    expect((presenter.state.imported, presenter.state.file), (2, null));
    expect(presenter.state.past!.single.count, 2);

    // The same file again has nothing new.
    await presenter.chooseFile('MYR');
    expect(presenter.state.review!.duplicates, {0, 1});
    expect(await presenter.import(), isFalse);
    presenter.back();
    expect(presenter.state.file, isNull);
    expect(await presenter.undo(presenter.state.past!.single.id), isTrue);
    expect(transactions.stored, isEmpty);
    expect(changes, 2);
  });

  test('compares with every page of transactions', () async {
    for (var i = 0; i < 700; i++) {
      transactions.put(testTransaction('$i', date: DateTime(2026, 12, 20)));
    }
    transactions.put(
      testTransaction(
        'old',
        amount: 500,
        date: DateTime(2026, 12),
        note: 'Kopi',
      ),
    );
    await presenter.chooseFile('MYR');
    expect(presenter.state.review!.duplicates, {0});
  });

  test('a bank file goes through its columns, and back', () async {
    opener.text = 'Date,Amount,Description\n03/04/2026,5,A\n';
    await presenter.chooseFile('MYR');
    expect(presenter.state.review, isNull);
    await presenter.review();
    expect(presenter.state.error, contains('spending or income'));
    presenter.setOnlyType(EntryType.expense);
    await presenter.review();
    presenter.setFallback(EntryType.expense, 'food');
    presenter.toggle(0);
    expect(presenter.state.review!.included, isEmpty);
    presenter.back();
    expect(presenter.state.file!.onlyType, EntryType.expense);
    presenter.back();
    expect(presenter.state.file, isNull);
    expect(repository.saves, isEmpty);
  });

  test('asks about dates that a spreadsheet changed in an export', () async {
    opener.text = _export
        .replaceAll('2026-12-01', '01/12/2026')
        .replaceAll('2026-12-02', '02/12/2026');
    await presenter.chooseFile('MYR');
    expect(presenter.state.review, isNull);
    expect(presenter.state.file!.unclearDate, isNotNull);
  });

  test('refuses another currency and unreadable files', () async {
    await presenter.chooseFile('SGD');
    expect(presenter.state.error, contains('are in MYR'));
    opener.error = Exception('x');
    await presenter.chooseFile('MYR');
    expect(presenter.state.error, contains('could not be read'));
    opener
      ..error = null
      ..text = null;
    await presenter.chooseFile('MYR');
    expect((presenter.state.error, presenter.state.busy), (null, false));
  });

  group('an amount in another currency', () {
    /// The amount of each row by its note, null for a row with a problem.
    Future<Map<String, int?>> amounts(String currency, String text) async {
      opener.text = text;
      await presenter.chooseFile(currency);
      await presenter.review();
      expect(presenter.state.error, isNull);
      return {
        for (final row in presenter.state.review!.rows)
          row.note: row.problem == null ? row.amount : null,
      };
    }

    const marked = [
      '-5', '-MYR 5', '-RM 5', '-SGD 5', '-S\$5', '-USD 5', '-US\$5', //
      '-\$5', '-EUR 5', '-€5', '-GBP 5', '-£5', '-¥5', '-AUD 5', '-A\$5',
      '-5 USD', '-5 MYR',
    ];
    for (final (currency, own) in [
      ('MYR', {'-5', '-MYR 5', '-RM 5', '-5 MYR'}),
      ('SGD', {'-5', '-SGD 5', '-S\$5', '-\$5'}),
      ('USD', {'-5', '-USD 5', '-US\$5', '-\$5', '-5 USD'}),
      ('EUR', {'-5', '-EUR 5', '-€5'}),
      ('GBP', {'-5', '-GBP 5', '-£5'}),
    ]) {
      test('is a problem in a file for $currency', () async {
        final rows = [for (final text in marked) '2026-12-01,$text,$text\n'];
        expect(await amounts(currency, 'Date,Amount,Note\n${rows.join()}'), {
          for (final text in marked) text: own.contains(text) ? 500 : null,
        });
      });
    }

    test('is a problem in the columns for money in and out', () async {
      expect(
        await amounts(
          'MYR',
          'Date,Debit,Credit,Note\n'
              '2026-12-01,RM 5.00,,own out\n'
              '2026-12-01,USD 6.00,,foreign out\n'
              '2026-12-01,,7.00,own in\n'
              '2026-12-01,,\$8.00,foreign in\n',
        ),
        {
          'own out': 500,
          'foreign out': null,
          'own in': 700,
          'foreign in': null,
        },
      );
    });

    test('is not imported', () async {
      await amounts(
        'MYR',
        'Date,Amount,Note\n2026-12-01,-RM 5,Kopi\n2026-12-01,-USD 6,Hotel\n',
      );
      presenter.setFallback(EntryType.expense, 'food');
      expect(await presenter.import(), isTrue);
      expect(transactions.stored.values.map((t) => (t.note, t.amount)), [
        ('Kopi', 500),
      ]);
    });
  });

  test('a failed check keeps the columns', () async {
    opener.text = 'Date,Amount\n2026-12-01,-5\n';
    await presenter.chooseFile('MYR');
    transactions.loadError = const AppFailure('offline');
    await presenter.review();
    expect(presenter.state.error, 'offline');
    expect(presenter.state.file, isNotNull);
    expect(presenter.state.busy, isFalse);
  });

  test('leaving while it loads, or signing out, drops the result', () async {
    opener.text = 'Date,Amount\n2026-12-01,-5\n';
    await presenter.chooseFile('MYR');
    transactions.loadGate = Completer();
    final checking = presenter.review();
    await pumpEventQueue();
    presenter.back();
    transactions.loadGate!.complete();
    await checking;
    expect(presenter.state.review, isNull);

    opener.gate = Completer();
    final choosing = presenter.chooseFile('MYR');
    presenter.setAccount('b');
    opener.gate!.complete();
    await choosing;
    expect((presenter.state.file, presenter.state.past), (null, null));
  });

  test('cannot be left while saving, and is not told to others', () async {
    await presenter.chooseFile('MYR');
    repository.changeGate = Completer();
    final saving = presenter.import();
    presenter.back();
    expect(presenter.state.saving, isTrue);
    expect(await presenter.import(), isFalse, reason: 'one at a time');
    presenter.setAccount('b');
    repository.changeGate!.complete();
    expect(await saving, isFalse);
    expect((presenter.state.imported, changes), (null, 0));
  });
}
