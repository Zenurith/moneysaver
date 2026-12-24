import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_auth_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeAuthRepository repository;
  setUp(() => repository = FakeAuthRepository()..saved = testAccount);

  final button = find.text('Delete my account');

  Future<void> open(WidgetTester tester) async {
    // Tall enough to show the button at the end of Settings.
    await openTestApp(tester, size: const Size(360, 900), auth: repository);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Delete account'));
  }

  Future<void> enterPassword(WidgetTester tester) =>
      tester.enterText(find.byKey(const ValueKey('delete password')), 'secret');

  testWidgets('deletes the account and returns to sign-in', (tester) async {
    await open(tester);
    expect(find.textContaining('aina@example.com'), findsOneWidget);
    await enterPassword(tester);
    await tapOn(tester, button);
    expect(repository.calls.last, 'deleteAccount secret');
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(find.text('Your account was deleted.'), findsOneWidget);
  });

  testWidgets('needs a password', (tester) async {
    await open(tester);
    await tapOn(tester, button);
    expect(repository.calls, ['restore']);
  });

  testWidgets('a wrong password keeps the account', (tester) async {
    await open(tester);
    await enterPassword(tester);
    repository.error = const AppFailure('The password is incorrect.');
    await tapOn(tester, button);
    expect(find.text('The password is incorrect.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('The password is incorrect.'), findsNothing);
  });

  testWidgets('cannot leave while deleting', (tester) async {
    await open(tester);
    await enterPassword(tester);
    final gate = repository.gate = Completer();
    await tapOn(tester, button);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('One moment…'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
  });
}
