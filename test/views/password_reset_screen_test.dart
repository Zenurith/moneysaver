import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_auth_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeAuthRepository repository;
  setUp(() => repository = FakeAuthRepository());

  Finder field(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester) async {
    await openTestApp(tester, auth: repository);
    await tester.enterText(field('email'), 'aina@example.com');
    await tapOn(tester, find.text('Forgot password?'));
  }

  Future<void> sendCode(WidgetTester tester) async {
    await open(tester);
    await tapOn(tester, find.text('Send code'));
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(field('reset code'), '123456');
    await tester.enterText(field('new password'), 'newpass12');
  }

  testWidgets('resets the password and opens the app', (tester) async {
    await sendCode(tester);
    expect(find.textContaining('If this email has an account'), findsOneWidget);
    expect(find.textContaining('aina@example.com'), findsOneWidget);
    await fill(tester);
    await tapOn(tester, find.text('Change password'));
    expect(
      repository.calls.last,
      'resetPassword aina@example.com 123456 newpass12',
    );
    expect(find.text('Password changed'), findsOneWidget);
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });

  testWidgets('checks the code and password first', (tester) async {
    await sendCode(tester);
    await tapOn(tester, find.text('Change password'));
    expect(find.text('Enter the code from the email'), findsOneWidget);
    expect(find.text('Use at least 8 characters'), findsOneWidget);
  });

  testWidgets('a wrong code can be corrected or replaced', (tester) async {
    await sendCode(tester);
    await fill(tester);
    repository.error = const AppFailure('This code is wrong');
    await tapOn(tester, find.text('Change password'));
    expect(find.text('This code is wrong'), findsOneWidget);
    repository.error = null;
    await tapOn(tester, find.text('Send a new code'));
    expect(repository.calls.last, 'sendResetCode aina@example.com');
    expect(find.text('This code is wrong'), findsNothing);
    expect(find.text('123456'), findsNothing);
  });

  testWidgets('going back leaves a clean sign-in screen', (tester) async {
    await sendCode(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repository.calls.last, 'signOut');
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(find.textContaining('If this email'), findsNothing);
  });

  testWidgets('cannot leave while the password is changing', (tester) async {
    await sendCode(tester);
    await fill(tester);
    final gate = repository.gate = Completer();
    await tapOn(tester, find.text('Change password'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Reset password'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });
}
