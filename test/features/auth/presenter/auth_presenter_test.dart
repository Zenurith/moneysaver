import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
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

    test('signing out clears the account without a warning', () async {
      await presenter.signIn('a@b.co', 'x');
      await presenter.signOut();
      expect(presenter.state.account, isNull);
      expect(presenter.state.notice, isNull);
    });

    test('a session ended by the server signs the user out', () async {
      await presenter.signIn('a@b.co', 'x');
      repository.ended.add(null);
      expect(presenter.state.account, isNull);
      expect(presenter.state.notice, contains('session ended'));
    });
  });
}
