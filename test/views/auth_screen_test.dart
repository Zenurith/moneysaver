import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';

import '../support/fake_auth_repository.dart';
import '../support/test_app.dart';

void main() {
  late FakeAuthRepository repository;
  setUp(() => repository = FakeAuthRepository());

  Future<void> open(WidgetTester tester) =>
      openTestApp(tester, size: const Size(360, 900), auth: repository);

  Finder field(String key) => find.byKey(ValueKey(key));

  testWidgets('signs in, shows the account and signs out', (tester) async {
    await open(tester);
    await tester.enterText(field('email'), 'aina@example.com');
    await tester.enterText(field('password'), 'secret12');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('aina@example.com'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
  });

  testWidgets('empty fields show what is missing', (tester) async {
    await open(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(repository.calls, ['restore']);
  });

  testWidgets('sign-up returns to sign-in to await confirmation', (
    tester,
  ) async {
    repository.confirmEmail = true;
    await open(tester);
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    await tester.enterText(field('name'), 'Aina');
    await tester.enterText(field('email'), 'aina@example.com');
    await tester.enterText(field('password'), 'secret12');
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Check your email'), findsOneWidget);
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(repository.draft!.currency, 'MYR');
  });

  testWidgets('a failed start offers a retry', (tester) async {
    repository
      ..saved = testAccount
      ..error = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    repository.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing to show yet'), findsOneWidget);
  });
}
