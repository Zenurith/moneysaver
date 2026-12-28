import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/transactions/presenter/deleted_transaction_presenter.dart';

import '../../../support/fake_deleted_transaction_repository.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakeTransactionRepository transactions;
  late FakeDeletedTransactionRepository repository;
  late DeletedTransactionPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    transactions = FakeTransactionRepository();
    for (final id in ['a', 'b', 'c']) {
      transactions.put(testTransaction(id));
      await transactions.delete(id);
    }
    repository = FakeDeletedTransactionRepository(transactions);
    presenter = DeletedTransactionPresenter(repository);
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('user');
  });
  tearDown(() => presenter.dispose());
  List<String> ids() => [for (final item in presenter.state.items!) item.id];

  test('restores one, and deletes others for good', () async {
    expect(ids(), ['c', 'b', 'a']);
    expect(await presenter.restore('b'), isTrue);
    await pumpEventQueue();
    expect(ids(), ['c', 'a']);
    expect(transactions.stored.keys, ['b']);
    expect(effects.single, isA<DataChanged>());
    await presenter.erase('c');
    await pumpEventQueue();
    expect(ids(), ['a']);
    await presenter.eraseAll();
    await pumpEventQueue();
    expect(ids(), isEmpty);
    expect(effects, hasLength(1), reason: 'they already counted nowhere');
  });

  test('a failure keeps the list and says why', () async {
    repository.changeError = const AppFailure('offline');
    expect(await presenter.restore('a'), isFalse);
    expect(presenter.state.error, 'offline');
    expect(presenter.state.saving, isFalse);
    expect(effects, isEmpty);
    repository.loadError = const AppFailure('no list');
    await presenter.reload();
    expect(presenter.state.loadError, 'no list');
    expect(presenter.state.error, isNull);
    expect(ids(), hasLength(3));
  });

  test('a second tap while saving does nothing', () async {
    repository.changeGate = Completer();
    final first = presenter.restore('a');
    expect(await presenter.eraseAll(), isFalse);
    repository.changeGate!.complete();
    expect(await first, isTrue);
    expect(transactions.deleted, hasLength(2));
  });

  test("one user's list never reaches the next user", () async {
    final load = repository.loadGate = Completer();
    final change = repository.changeGate = Completer();
    final loading = presenter.reload();
    final restoring = presenter.restore('a');
    await presenter.setAccount(null);
    load.complete();
    change.complete();
    await loading;
    expect(await restoring, isFalse);
    expect(presenter.state.items, isNull);
    expect(effects, isEmpty);
  });
}
