import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/export/presenter/export_presenter.dart';

import '../../../support/fake_category_repository.dart';
import '../../../support/fake_file_sharer.dart';
import '../../../support/fake_money_account_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeFileSharer sharer;
  late ExportPresenter presenter;
  setUp(() {
    transactions = FakeTransactionRepository()
      ..put(testTransaction('dec', note: 'Kopi ☕', moneyAccountId: 'Cash'))
      ..put(testTransaction('nov', date: DateTime(2026, 11, 3)));
    sharer = FakeFileSharer();
    presenter = ExportPresenter(
      transactions,
      FakeCategoryRepository(),
      FakeMoneyAccountRepository(transactions)..put('Cash'),
      sharer,
      now: () => DateTime(2026, 12, 24),
    )..setAccount('a');
  });
  tearDown(() => presenter.dispose());

  int rows(String name) => '\r\n'.allMatches(sharer.files[name]!).length - 1;

  test('exports everything, marked as UTF-8', () async {
    await presenter.export('MYR');
    final file = sharer.files['money-saver-all-2026-12-24.csv']!;
    expect(sharer.lastBytes.take(3), [0xEF, 0xBB, 0xBF]);
    expect(file, startsWith('Date,'));
    expect(file, contains('2026-12-24,Expense,Food,Cash,15.50,Kopi ☕'));
    expect(rows('money-saver-all-2026-12-24.csv'), 2);
    expect(presenter.state.busy, isFalse);
    expect(presenter.state.error, isNull);
  });

  test('exports one month', () async {
    presenter.setMonth(DateTime(2026, 11, 20));
    await presenter.export('MYR');
    expect(rows('money-saver-2026-11.csv'), 1);
  });

  test('goes through every page', () async {
    for (var i = 0; i < 1200; i++) {
      transactions.put(testTransaction('$i'));
    }
    await presenter.export('MYR');
    expect(rows(sharer.files.keys.single), 1202);
    expect(transactions.loads, hasLength(3));
  });

  test('says when there is nothing to export', () async {
    presenter.setMonth(DateTime(2027));
    await presenter.export('MYR');
    expect(sharer.files, isEmpty);
    expect(presenter.state.error, contains('January 2027'));
  });

  test('explains failures and can be repeated', () async {
    transactions.loadError = const AppFailure('offline');
    await presenter.export('MYR');
    expect(presenter.state.error, 'offline');
    transactions.loadError = null;
    sharer.error = Exception('raw');
    await presenter.export('MYR');
    expect(presenter.state.error, contains('could not be shared'));
    sharer.error = null;
    await presenter.export('MYR');
    expect(sharer.files, hasLength(1));
  });

  test("one user's data is never shared after signing out", () async {
    final slow = transactions.loadGate = Completer();
    final export = presenter.export('MYR');
    await pumpEventQueue();
    presenter.setAccount(null);
    slow.complete();
    await export;
    expect(sharer.files, isEmpty);
    expect(presenter.state.busy, isFalse);
  });
}
