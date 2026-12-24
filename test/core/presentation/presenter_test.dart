import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/presentation/presenter.dart';

class _Actions extends ActionPresenter {}

void main() {
  late _Actions presenter;
  late List<PresentationEffect> effects;
  setUp(() {
    presenter = _Actions();
    effects = [];
    presenter.effects.listen(effects.add);
  });
  tearDown(() => presenter.dispose());

  test('success goes busy then idle and reports the changed month', () async {
    final busy = <bool>[];
    presenter.states.listen((s) => busy.add(s.busy));
    final month = DateTime(2026, 12);
    expect(await presenter.perform(() async {}, month: month), isTrue);
    expect(busy, [true, false]);
    expect((effects.single as DataChanged).month, month);
  });

  test('failure keeps the error and sends no effect', () async {
    expect(
      await presenter.perform(() async => throw StateError('no')),
      isFalse,
    );
    expect(presenter.state.busy, isFalse);
    expect(presenter.state.error, contains('no'));
    expect(effects, isEmpty);
  });

  test('a second action is ignored while busy', () async {
    final gate = Completer<void>();
    var calls = 0;
    Future<void> save() {
      calls++;
      return gate.future;
    }

    final first = presenter.perform(save);
    expect(await presenter.perform(save), isFalse);
    gate.complete();
    expect(await first, isTrue);
    expect(calls, 1);
  });

  test('finishing after disposal changes nothing', () async {
    final gate = Completer<void>();
    final result = presenter.perform(() => gate.future);
    presenter.dispose();
    gate.complete();
    expect(await result, isFalse);
    expect(effects, isEmpty);
  });
}
