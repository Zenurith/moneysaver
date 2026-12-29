import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/advice/model/wish_chat.dart';
import 'package:pratical/features/advice/presenter/wish_chat_presenter.dart';
import 'package:pratical/features/wishlist/model/wish.dart';

import '../../../support/fake_advice_repository.dart';

void main() {
  const item = WishChatItem(
    name: 'Chair',
    kind: WishKind.want,
    daysWaited: 1,
    waitDays: 7,
  );
  late FakeWishChatRepository repository;
  late FakeAdviceConsentRepository consent;
  late WishChatPresenter presenter;
  setUp(() async {
    repository = FakeWishChatRepository();
    consent = FakeAdviceConsentRepository();
    presenter = WishChatPresenter(repository, consent)..setAccount('a');
  });
  tearDown(() => presenter.dispose());
  WishChat chat([String id = 'w']) => presenter.state.of(id);
  Future<void> send(String text, [String id = 'w']) =>
      presenter.send(id, item, text);

  test('sends nothing before the user agrees', () async {
    await send('Hi');
    expect(repository.sent, isEmpty);
    expect(await presenter.hasAgreed(), isFalse);
    await presenter.agree();
    await send('Hi');
    expect(chat().messages, ['Hi', 'Answer to Hi']);
    // The next user agrees for themselves.
    presenter.setAccount('b');
    await send('Hi');
    expect(repository.sent, hasLength(1));
  });

  test('sends the whole chat of that item only', () async {
    await presenter.agree();
    await send(' Hi ');
    await send('Other', 'x');
    await send('More');
    expect(repository.sent.last.messages, ['Hi', 'Answer to Hi', 'More']);
    expect(chat('x').messages, hasLength(2));
  });

  test('a failure gives the message back, and it can be sent again', () async {
    await presenter.agree();
    await send('Hi');
    repository.error = const AppFailure('busy');
    await send('More');
    expect(chat().error, 'busy');
    expect(chat().unsent, 'More');
    expect(chat().messages, hasLength(2));
    repository.error = null;
    await send('More');
    expect(chat().error, isNull);
    expect(chat().messages, hasLength(4));
  });

  test('refuses empty and long messages, and more than ten', () async {
    await presenter.agree();
    await send('  ');
    await send('a' * 301);
    expect(repository.sent, isEmpty);
    expect(chat().error, contains('300'));
    for (var i = 0; i < 11; i++) {
      expect(chat().full, i >= 10);
      await send('$i');
    }
    expect(repository.sent, hasLength(10));
  });

  test('sends one message at a time', () async {
    await presenter.agree();
    final gate = repository.gate = Completer();
    final first = send('One');
    expect(chat().sending, 'One');
    await send('Two');
    gate.complete();
    await first;
    expect(chat().messages, ['One', 'Answer to One']);
  });

  test('a late answer never reaches a new chat or the next user', () async {
    await presenter.agree();
    for (final change in [
      () => presenter.startOver('w'),
      () => presenter.setAccount('b'),
    ]) {
      final gate = repository.gate = Completer();
      final sending = send('Hi');
      expect(chat().sending, 'Hi');
      change();
      expect(chat().empty, isTrue);
      gate.complete();
      await sending;
      expect(chat().empty, isTrue);
    }
  });
}
