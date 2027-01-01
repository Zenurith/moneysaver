import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/presentation/presenter.dart';
import 'package:pratical/features/auth/model/account.dart';
import 'package:pratical/features/auth/presenter/auth_presenter.dart';

import '../../../support/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repository;
  late AuthPresenter presenter;
  setUp(() {
    repository = FakeAuthRepository();
    presenter = AuthPresenter(repository);
  });
  tearDown(() => presenter.dispose());

  SignUpDraft draft({
    String name = ' Aina ',
    String email = ' aina@example.com ',
    String password = ' secret12 ',
    String? currency = 'MYR',
  }) => SignUpDraft(
    name: name,
    email: email,
    password: password,
    currency: currency,
  );

  test('restores a saved session', () async {
    repository.saved = testAccount;
    await presenter.restore();
    expect(presenter.state.account, testAccount);
    expect(presenter.state.starting, isFalse);
  });

  test('a failed restore can be retried without losing the session', () async {
    repository
      ..saved = testAccount
      ..error = const AppFailure('offline');
    await presenter.restore();
    expect(presenter.state.starting, isTrue);
    expect(presenter.state.error, 'offline');
    repository.error = null;
    await presenter.restore();
    expect(presenter.state.account, testAccount);
  });

  test('a failed restore can be abandoned by signing out', () async {
    repository.error = const AppFailure('offline');
    await presenter.restore();
    repository.error = null;
    await presenter.signOut();
    expect(presenter.state.starting, isFalse);
    expect(presenter.state.account, isNull);
  });

  group('an account known on this device', () {
    setUp(() {
      repository
        ..onDevice = testAccount
        ..saved = testAccount;
    });

    test('opens before the server answers', () async {
      repository.gate = Completer();
      await presenter.restore();
      expect(presenter.state.account, testAccount);
      expect(presenter.state.offline, isFalse);
      repository.gate!.complete();
      await pumpEventQueue();
      expect(presenter.state.offline, isFalse);
    });

    test('opens without a connection, and is checked again later', () async {
      repository.error = const OfflineFailure();
      await presenter.restore();
      await pumpEventQueue();
      expect(presenter.state.account, testAccount);
      expect(presenter.state.offline, isTrue);
      expect(presenter.state.error, isNull);
      presenter.clearMessages();
      expect(presenter.state.offline, isTrue);
      repository.error = null;
      await presenter.check();
      expect(presenter.state.offline, isFalse);
    });

    test('stays offline when deleting the account fails', () async {
      repository.error = const OfflineFailure();
      await presenter.restore();
      await pumpEventQueue();
      final states = <bool>[];
      final listener = presenter.states.listen((s) => states.add(s.offline));
      await presenter.deleteAccount('');
      await presenter.deleteAccount('secret12');
      await pumpEventQueue();
      expect(presenter.state.account, testAccount);
      expect(presenter.state.error, isNotNull);
      expect(states, [true, true, true]);
      await listener.cancel();
      repository.error = null;
      await presenter.check();
      expect(presenter.state.offline, isFalse);
    });

    test('a late check does not undo signing out', () async {
      final gate = repository.gate = Completer();
      await presenter.restore();
      repository.gate = null;
      await presenter.signOut();
      gate.complete();
      await pumpEventQueue();
      expect(presenter.state.account, isNull);
    });
  });

  test('only leaving an account on purpose is announced', () async {
    final left = <String>[];
    presenter.effects.listen((effect) => left.add((effect as AccountLeft).id));
    repository.saved = testAccount;
    await presenter.restore();
    repository.ended.add(null);
    expect(presenter.state.account, isNull);
    expect(left, isEmpty);
    await presenter.signIn('a@b.co', 'secret12');
    await presenter.signOut();
    await presenter.signIn('a@b.co', 'secret12');
    await presenter.deleteAccount('secret12');
    expect(left, ['user-1', 'user-1']);
  });

  group('signed out', () {
    setUp(() => presenter.restore());

    test('signs in with a trimmed email', () async {
      expect(await presenter.signIn(' aina@example.com ', 'secret12'), isTrue);
      expect(repository.calls.last, 'signIn aina@example.com');
      expect(presenter.state.account, testAccount);
    });

    test('a failed sign-in shows the reason', () async {
      repository.error = const AppFailure('wrong password');
      expect(await presenter.signIn('a@b.co', 'x'), isFalse);
      expect(presenter.state.error, 'wrong password');
      expect(presenter.state.busy, isFalse);
    });

    test('invalid input never reaches the repository', () async {
      await presenter.signIn('nope', 'x');
      await presenter.signIn('a@b.co', '');
      await presenter.signUp(draft(name: ' '));
      await presenter.signUp(draft(email: 'nope'));
      await presenter.signUp(draft(password: '1234567'));
      await presenter.signUp(draft(currency: null));
      expect(repository.calls, ['restore']);
      expect(presenter.state.error, 'Choose your currency');
    });

    test('sign-up trims name and email but not the password', () async {
      expect(await presenter.signUp(draft()), isTrue);
      expect(repository.draft!.name, 'Aina');
      expect(repository.draft!.email, 'aina@example.com');
      expect(repository.draft!.password, ' secret12 ');
    });

    test('sign-up asks for email confirmation when needed', () async {
      repository.confirmEmail = true;
      expect(await presenter.signUp(draft()), isFalse);
      expect(presenter.state.account, isNull);
      expect(presenter.state.error, isNull);
      expect(presenter.state.notice, contains('Check your email'));
    });

    test('a second submission is ignored while busy', () async {
      repository.gate = Completer();
      final first = presenter.signIn('a@b.co', 'x');
      expect(await presenter.signIn('a@b.co', 'x'), isFalse);
      repository.gate!.complete();
      expect(await first, isTrue);
      expect(repository.calls, ['restore', 'signIn a@b.co']);
    });

    test('sends a reset code without revealing who has an account', () async {
      expect(await presenter.sendResetCode(' a@b.co '), isTrue);
      expect(repository.calls.last, 'sendResetCode a@b.co');
      expect(presenter.state.notice, startsWith('If this email has'));
    });

    test('a failed reset code request can be repeated', () async {
      repository.error = const AppFailure('offline');
      expect(await presenter.sendResetCode('a@b.co'), isFalse);
      expect(presenter.state.error, 'offline');
      expect(await presenter.sendResetCode('nope'), isFalse);
      expect(repository.calls, hasLength(2));
    });

    test('resets the password and signs in', () async {
      expect(
        await presenter.resetPassword(
          email: ' a@b.co ',
          code: ' 123456 ',
          password: ' secret12 ',
        ),
        isTrue,
      );
      expect(repository.calls.last, 'resetPassword a@b.co 123456  secret12 ');
      expect(presenter.state.account, testAccount);
    });

    test('an invalid code or password never reaches the repository', () async {
      for (final (code, password) in [
        ('', 'secret12'),
        ('12345', 'secret12'),
        ('12a456', 'secret12'),
        ('123456', 'short'),
      ]) {
        await presenter.resetPassword(
          email: 'a@b.co',
          code: code,
          password: password,
        );
        expect(presenter.state.error, isNotNull);
      }
      expect(repository.calls, ['restore']);
    });

    test('leaving a reset ends any session quietly', () async {
      await presenter.sendResetCode('a@b.co');
      await presenter.cancelReset();
      expect(repository.calls.last, 'signOut');
      expect(presenter.state.notice, isNull);
      expect(presenter.state.error, isNull);
    });

    test('cancelling never signs out a signed-in user', () async {
      await presenter.signIn('a@b.co', 'x');
      await presenter.cancelReset();
      expect(repository.calls, isNot(contains('signOut')));
      expect(presenter.state.account, testAccount);
    });

    test('signing out clears the account without a warning', () async {
      await presenter.signIn('a@b.co', 'x');
      await presenter.signOut();
      expect(presenter.state.account, isNull);
      expect(presenter.state.notice, isNull);
    });

    test('deleting the account signs out with a confirmation', () async {
      await presenter.signIn('a@b.co', 'x');
      await presenter.deleteAccount('secret');
      expect(repository.calls.last, 'deleteAccount secret');
      expect(presenter.state.account, isNull);
      expect(presenter.state.notice, 'Your account was deleted.');
    });

    test('a failed deletion keeps the user signed in', () async {
      await presenter.signIn('a@b.co', 'x');
      repository.error = const AppFailure('offline');
      await presenter.deleteAccount('secret');
      expect(presenter.state.account, testAccount);
      expect(presenter.state.busy, isFalse);
      expect(presenter.state.error, 'offline');
    });

    test('deletion needs an account and a password', () async {
      await presenter.deleteAccount('secret');
      await presenter.signIn('a@b.co', 'x');
      await presenter.deleteAccount('');
      expect(repository.calls, ['restore', 'signIn a@b.co']);
      expect(presenter.state.account, testAccount);
      expect(presenter.state.error, isNotNull);
    });

    test('a session ended by the server signs the user out', () async {
      await presenter.signIn('a@b.co', 'x');
      repository.ended.add(null);
      expect(presenter.state.account, isNull);
      expect(presenter.state.notice, contains('session ended'));
    });
  });
}
