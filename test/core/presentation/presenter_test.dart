import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/presentation/presenter.dart';

class _Counter extends Presenter<int> {
  _Counter() : super(0);
}

void main() {
  test('publishes changes until it is disposed', () {
    final presenter = _Counter();
    final states = <int>[], effects = <PresentationEffect>[];
    presenter.states.listen(states.add);
    presenter.effects.listen(effects.add);
    presenter
      ..emit(1)
      ..effect(const DataChanged())
      ..dispose()
      ..emit(2)
      ..effect(const DataChanged())
      ..dispose();
    expect(states, [1]);
    expect(presenter.state, 1);
    expect(effects, hasLength(1));
  });
}
