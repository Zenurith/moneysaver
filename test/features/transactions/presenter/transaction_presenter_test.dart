import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/presenter/transaction_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository repository;
  late TransactionPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() {
    repository = FakeTransactionRepository();
    presenter = TransactionPresenter(
      repository,
      now: () => DateTime(2026, 12, 24, 23, 59),
    );
    effects = [];
    presenter.effects.listen(effects.add);
  });
  tearDown(() => presenter.dispose());

  List<String> ids() => [for (final t in presenter.state.items) t.id];
  TransactionDraft draft({
    int amount = 1550,
    String categoryId = 'food',
    DateTime? date,
    String note = '',
  }) => TransactionDraft(
    type: EntryType.expense,
    categoryId: categoryId,
    amount: amount,
    date: date ?? DateTime(2026, 12, 24),
    note: note,
  );
  Future<void> settle() => pumpEventQueue();

  test('starts on the current month', () async {
    repository
      ..put(testTransaction('dec'))
      ..put(testTransaction('nov', date: DateTime(2026, 11, 30)));
    await presenter.setAccount('a');
    expect(ids(), ['dec']);
    expect(presenter.today, DateTime(2026, 12, 24));
  });

  test('adds, trims the note and refreshes the list', () async {
    await presenter.setAccount('a');
    expect(await presenter.save(draft(note: ' Lunch ')), isTrue);
    await settle();
    expect(presenter.state.items.single.note, 'Lunch');
    expect((effects.single as DataChanged).month, DateTime(2026, 12, 24));
  });

  test('retrying after a lost reply does not create a duplicate', () async {
    await presenter.setAccount('a');
    presenter.beginEditing();
    repository
      ..changeError = const AppFailure('offline')
      ..loseReply = true;
    expect(await presenter.save(draft()), isFalse);
    expect(repository.stored, hasLength(1));
    repository
      ..changeError = null
      ..loseReply = false;
    expect(await presenter.save(draft(amount: 2000)), isTrue);
    await settle();
    expect(presenter.state.items.single.amount, 2000);
  });

  test('two separate additions are both kept', () async {
    await presenter.setAccount('a');
    await presenter.save(draft());
    await presenter.save(draft());
    await settle();
    expect(ids(), hasLength(2));
  });

  test('follows a transaction saved in another month', () async {
    await presenter.setAccount('a');
    await presenter.save(draft(date: DateTime(2026, 10, 5)));
    await settle();
    expect(presenter.state.filter.month, DateTime(2026, 10));
    expect(ids(), hasLength(1));
  });

  test('edits and deletes', () async {
    repository.put(testTransaction('t'));
    await presenter.setAccount('a');
    await presenter.save(draft(amount: 99), id: 't');
    await settle();
    expect(presenter.state.items.single.amount, 99);
    expect(await presenter.delete('t'), isTrue);
    await settle();
    expect(ids(), isEmpty);
    expect(repository.changes, ['update t', 'delete t']);
  });

  test('invalid drafts never reach the repository', () async {
    await presenter.setAccount('a');
    for (final bad in [
      draft(amount: 0),
      draft(amount: 100000000001),
      draft(categoryId: ''),
      draft(note: 'x' * 501),
    ]) {
      expect(await presenter.save(bad), isFalse);
      expect(presenter.state.error, isNotNull);
    }
    expect(repository.changes, isEmpty);
  });

  test('a failed delete keeps the transaction', () async {
    repository
      ..put(testTransaction('t'))
      ..changeError = const AppFailure('offline');
    await presenter.setAccount('a');
    expect(await presenter.delete('t'), isFalse);
    expect(ids(), ['t']);
    expect(presenter.state.error, 'offline');
    expect(effects, isEmpty);
  });

  test('a save counts even when the refresh fails', () async {
    await presenter.setAccount('a');
    repository.loadError = const AppFailure('offline');
    expect(await presenter.save(draft()), isTrue);
    await settle();
    expect(presenter.state.error, isNull);
    expect(presenter.state.loadError, 'offline');
  });

  test('a second save is ignored while saving', () async {
    await presenter.setAccount('a');
    repository.changeGate = Completer();
    final first = presenter.save(draft());
    expect(await presenter.save(draft()), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(repository.changes, ['add']);
  });

  test('pages through long lists', () async {
    for (var i = 0; i < 120; i++) {
      repository.put(testTransaction('$i'));
    }
    await presenter.setAccount('a');
    expect(ids(), hasLength(50));
    await presenter.loadMore();
    await presenter.loadMore();
    expect(ids().toSet(), hasLength(120));
    expect(presenter.state.hasMore, isFalse);
    await presenter.loadMore();
    expect(repository.loads, hasLength(3));
    await presenter.reload();
    expect(ids(), hasLength(120), reason: 'a refresh keeps loaded pages');
  });

  test('a slow result for an old filter is ignored', () async {
    repository
      ..put(testTransaction('dec'))
      ..put(testTransaction('nov', date: DateTime(2026, 11, 1)));
    await presenter.setAccount('a');
    final slow = repository.loadGate = Completer();
    final reload = presenter.reload();
    repository.loadGate = null;
    await presenter.setFilter(TransactionFilter(month: DateTime(2026, 11)));
    slow.complete();
    await reload;
    expect(ids(), ['nov']);
  });

  test("one user's data never reaches the next user", () async {
    repository.put(testTransaction('private'));
    await presenter.setAccount('a');
    final slow = repository.loadGate = Completer();
    final reload = presenter.reload();
    final save = presenter.save(draft());
    await presenter.setAccount(null);
    slow.complete();
    await reload;
    expect(await save, isFalse);
    await settle();
    expect(ids(), isEmpty);
    expect(effects, isEmpty);
  });
}
