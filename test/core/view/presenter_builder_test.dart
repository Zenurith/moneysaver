import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/core/view/presenter_builder.dart';

class _Counter extends Presenter<int> {
  _Counter() : super(0);
}

void main() {
  testWidgets('rebuilds when state changes', (tester) async {
    final presenter = _Counter();
    addTearDown(presenter.dispose);
    await tester.pumpWidget(
      PresenterBuilder(
        presenter: presenter,
        builder: (_, state) => Text('$state', textDirection: TextDirection.ltr),
      ),
    );
    expect(find.text('0'), findsOneWidget);
    presenter.emit(1);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
