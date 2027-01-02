import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/presenter/transaction_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_device.dart';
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

  group('the copy on this device', () {
    final at = DateTime(2026, 12, 20, 9, 5), december = DateTime(2026, 12);
    late FakeSavedCopy<Loaded<SavedTransactions>> copy;
    late TransactionPresenter presenter;
    setUp(() {
      copy = FakeSavedCopy();
      presenter = TransactionPresenter(
        repository,
        now: () => DateTime(2026, 12, 24),
        copy: copy,
      );
      addTearDown(presenter.dispose);
    });
    void keep() => copy
      ..owner = 'a'
      ..value = Loaded((
        month: december,
        items: [testTransaction('old')],
        hasMore: false,
      ), at);

    test('keeps the newest of the whole current month', () async {
      for (var i = 0; i < 70; i++) {
        repository.put(testTransaction('$i'));
      }
      await presenter.setAccount('a');
      await presenter.loadMore();
      await presenter.reload();
      expect(presenter.state.items, hasLength(70));
      expect(copy.value!.value.items, hasLength(50));
      expect(copy.value!.value.hasMore, isTrue);
      final kept = copy.value;
      await presenter.setFilter(TransactionFilter(month: december, query: 'x'));
      await presenter.setFilter(TransactionFilter(month: DateTime(2026, 11)));
      await presenter.setFilter(const TransactionFilter());
      expect(copy.value, same(kept));
      await presenter.setAccount(null);
      expect(copy.value, isNull);
    });

    test('shows when nothing loads, but never for a search', () async {
      keep();
      repository.loadError = const OfflineFailure();
      await presenter.setAccount('a');
      await settle();
      TransactionState state() => presenter.state;
      expect(state().items.single.id, 'old');
      expect((state().stale, state().updatedAt), (true, at));
      await presenter.setFilter(TransactionFilter(month: december, query: 'x'));
      expect((state().items.length, state().stale), (0, false));
      await presenter.setFilter(TransactionFilter(month: DateTime(2026, 11)));
      expect(state().items, isEmpty);
      await presenter.setFilter(TransactionFilter(month: december));
      expect((state().items.length, state().fromCopy), (1, true));
      repository.loadError = null;
      await presenter.reload();
      expect((state().items.length, state().stale), (0, false));
    });

    test('can be added to, but not changed', () async {
      keep();
      repository.loadError = const OfflineFailure();
      await presenter.setAccount('a');
      await settle();
      expect(await presenter.save(draft(), id: 'old'), isFalse);
      expect(presenter.state.error, viewOnlyMessage);
      expect(await presenter.delete('old'), isFalse);
      expect(repository.changes, isEmpty);
      expect(await presenter.save(draft()), isTrue);
      expect(repository.changes, ['add']);
    });

    test('never reaches another user or replaces what loaded', () async {
      keep();
      repository.loadError = const OfflineFailure();
      await presenter.setAccount('b');
      await settle();
      expect(presenter.state.items, isEmpty);
      repository.loadError = null;
      keep();
      final slow = copy.gate = Completer();
      await presenter.setAccount('a');
      slow.complete();
      await settle();
      expect(presenter.state.items, isEmpty);
      expect(presenter.state.fromCopy, isFalse);
    });
  });

  test('a late page of an old filter is not added to the new list', () async {
    for (var i = 0; i < 60; i++) {
      repository.put(testTransaction('dec $i'));
    }
    repository.put(testTransaction('nov', date: DateTime(2026, 11, 1)));
    await presenter.setAccount('a');
    final slow = repository.loadGate = Completer();
    final more = presenter.loadMore();
    repository.loadGate = null;
    await presenter.setFilter(TransactionFilter(month: DateTime(2026, 11)));
    slow.complete();
    await more;
    expect(ids(), ['nov']);
    expect(presenter.state.loadingMore, isFalse);
  });

  test('a page that fails keeps the list and can be tried again', () async {
    for (var i = 0; i < 60; i++) {
      repository.put(testTransaction('$i'));
    }
    await presenter.setAccount('a');
    repository.loadError = const AppFailure('offline');
    await presenter.loadMore();
    expect(ids(), hasLength(50));
    expect(presenter.state.loadError, 'offline');
    expect(presenter.state.loadingMore, isFalse);
    repository.loadError = null;
    await presenter.loadMore();
    expect(ids(), hasLength(60));
    expect(presenter.state.loadError, isNull);
  });
}
