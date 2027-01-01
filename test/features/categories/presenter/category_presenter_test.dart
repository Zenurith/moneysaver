import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/categories/model/category.dart';
import 'package:pratical/features/categories/presenter/category_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_category_repository.dart';
import '../../../support/fake_device.dart';

void main() {
  late FakeCategoryRepository repository;
  late CategoryPresenter presenter;
  late List<PresentationEffect> effects;
  setUp(() async {
    repository = FakeCategoryRepository();
    presenter = CategoryPresenter(repository);
    effects = [];
    presenter.effects.listen(effects.add);
    await presenter.setAccount('a');
    repository.calls.clear();
  });
  tearDown(() => presenter.dispose());

  List<String> names([EntryType type = EntryType.expense]) => [
    for (final c in presenter.state.ofType(type)) c.name,
  ];
  CategoryDraft draft(String name, [EntryType type = EntryType.expense]) =>
      CategoryDraft(name: name, type: type);

  test('loads for the account, sorted without regard to case', () {
    expect(names(), ['bills', 'Food']);
    expect(names(EntryType.income), ['Salary']);
  });

  test('the same account does not reload', () async {
    await presenter.setAccount('a');
    expect(repository.calls, isEmpty);
  });

  test('a failed reload keeps the list and can be retried', () async {
    repository.error = const AppFailure('offline');
    await presenter.reload();
    expect(names(), ['bills', 'Food']);
    expect(presenter.state.loadError, 'offline');
    repository.error = null;
    await presenter.reload();
    expect(presenter.state.loadError, isNull);
  });

  test('adds a trimmed category in order', () async {
    expect(await presenter.save(draft(' Coffee ')), isTrue);
    expect(repository.calls, ['add Coffee']);
    expect(names(), ['bills', 'Coffee', 'Food']);
    expect(effects.single, isA<DataChanged>());
  });

  test('edits in place', () async {
    expect(await presenter.save(draft('Zoo'), id: 'food'), isTrue);
    expect(names(), ['bills', 'Zoo']);
  });

  test('rejects empty, long and duplicate names', () async {
    for (final name in ['  ', 'x' * 41, 'FOOD ']) {
      expect(await presenter.save(draft(name)), isFalse);
      expect(presenter.state.error, isNotNull);
    }
    expect(repository.calls, isEmpty);
  });

  test('allows the same name for another type or for itself', () async {
    expect(await presenter.save(draft('Food', EntryType.income)), isTrue);
    expect(await presenter.save(draft('food'), id: 'food'), isTrue);
  });

  test('deletes', () async {
    expect(await presenter.delete('food'), isTrue);
    expect(names(), ['bills']);
  });

  test('a failed delete keeps the category and explains why', () async {
    repository.error = const AppFailure('in use');
    expect(await presenter.delete('food'), isFalse);
    expect(names(), ['bills', 'Food']);
    expect(presenter.state.error, 'in use');
    expect(effects, isEmpty);
    presenter.clearError();
    expect(presenter.state.error, isNull);
  });

  test('a second save is ignored while saving', () async {
    repository.gate = Completer();
    final first = presenter.save(draft('Coffee'));
    expect(await presenter.save(draft('Coffee')), isFalse);
    repository.gate!.complete();
    expect(await first, isTrue);
    expect(repository.calls, ['add Coffee']);
  });

  test('a save finishing after sign-out changes nothing', () async {
    repository.gate = Completer();
    final save = presenter.save(draft('Coffee'));
    await presenter.setAccount(null);
    repository.gate!.complete();
    expect(await save, isFalse);
    expect(presenter.state.categories, isEmpty);
    expect(effects, isEmpty);
  });

  test("a late load never shows one user's list to another", () async {
    final slow = repository.gate = Completer();
    final reload = presenter.reload();
    repository
      ..gate = null
      ..stored = [testCategory('b', 'Private to B')];
    await presenter.setAccount('b');
    slow.complete();
    await reload;
    expect(names(), ['Private to B']);
  });

  group('a copy', () {
    late FakeSavedCopy<List<Category>> copy;
    late CategoryPresenter offline;
    setUp(() {
      copy = FakeSavedCopy()
        ..owner = 'a'
        ..value = [testCategory('old', 'Old')];
      repository.error = const OfflineFailure();
      offline = CategoryPresenter(repository, copy: copy);
    });
    tearDown(() => offline.dispose());
    List<String> shown() => [for (final c in offline.state.categories) c.name];

    test('can be seen, but not changed, until they load', () async {
      await offline.setAccount('a');
      expect(shown(), ['Old']);
      expect(offline.state.fromCopy, isTrue);
      repository.calls.clear();
      expect(await offline.save(draft('New')), isFalse);
      expect(await offline.delete('old'), isFalse);
      expect(offline.state.error, viewOnlyMessage);
      expect(repository.calls, isEmpty);
      offline.clearError();
      expect(offline.state.fromCopy, isTrue);

      repository.error = null;
      await offline.reload();
      expect(offline.state.fromCopy, isFalse);
      expect(shown(), ['bills', 'Food', 'Salary']);
      expect(copy.value, offline.state.categories);
      expect(await offline.save(draft('New')), isTrue);
      expect(copy.value!.map((c) => c.name), contains('New'));
    });

    test('read late does not replace what loaded', () async {
      repository.error = null;
      copy.gate = Completer();
      await offline.setAccount('a');
      copy.gate!.complete();
      await pumpEventQueue();
      expect(shown(), ['bills', 'Food', 'Salary']);
      expect(offline.state.fromCopy, isFalse);
    });

    test('is never shown to another user, and erased at sign-out', () async {
      final slow = copy.gate = Completer();
      final first = offline.setAccount('a');
      await offline.setAccount('b');
      slow.complete();
      await first;
      await pumpEventQueue();
      expect(shown(), isEmpty);
      await offline.setAccount(null);
      expect(copy.value, isNull);
    });
  });
}
