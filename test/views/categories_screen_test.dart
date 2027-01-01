import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/categories/model/category.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_category_repository.dart';
import '../support/fake_device.dart';
import '../support/test_app.dart';

void main() {
  late FakeAuthRepository auth;
  late FakeCategoryRepository repository;
  setUp(() {
    auth = FakeAuthRepository()..saved = testAccount;
    repository = FakeCategoryRepository();
  });

  Future<void> open(WidgetTester tester) async {
    await openTestApp(tester, auth: auth, categories: repository);
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Categories'));
  }

  testWidgets('adds a category', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Add category'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Enter a category name'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Coffee');
    await tapOn(tester, find.byTooltip('Blue'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('New category'), findsNothing);
    expect(find.text('Coffee'), findsOneWidget);
  });

  testWidgets('deletes only after confirmation', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Food'));
    await tapOn(tester, find.text('Delete category'));
    await tapOn(tester, find.text('Cancel'));
    expect(repository.calls, ['load']);
    await tapOn(tester, find.text('Delete category'));
    await tapOn(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(repository.calls, ['load', 'delete food']);
    expect(find.text('Food'), findsNothing);
  });

  testWidgets('a failed save keeps the editor open', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Food'));
    expect(find.text('Income'), findsOneWidget, reason: 'type is fixed');
    repository.error = const AppFailure('No connection');
    await tapOn(tester, find.text('Save'));
    expect(find.text('Edit category'), findsOneWidget);
    expect(find.text('No connection'), findsOneWidget);
  });

  testWidgets('a load failure offers a retry', (tester) async {
    repository.error = const AppFailure('No connection');
    await open(tester);
    expect(find.text('No connection'), findsOneWidget);
    repository.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Food'), findsOneWidget);
  });

  testWidgets('a session ending closes screens above home', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Food'));
    auth.ended.add(null);
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(find.text('Edit category'), findsNothing);
    expect(find.text('Categories'), findsNothing);
  });

  testWidgets('a saved copy can be seen but not changed', (tester) async {
    final copy = FakeSavedCopy<List<Category>>()
      ..owner = testAccount.id
      ..value = repository.stored;
    repository.error = const OfflineFailure();
    await openTestApp(
      tester,
      auth: auth,
      categories: repository,
      categoriesCopy: copy,
    );
    await tapOn(tester, find.text('Settings'));
    await tapOn(tester, find.text('Categories'));
    expect(find.text('Add category'), findsNothing);
    await tapOn(tester, find.text('Food'));
    expect(find.text('Edit category'), findsNothing);
    repository.error = null;
    await tapOn(tester, find.text('Try again'));
    expect(find.text('Add category'), findsOneWidget);
    await tapOn(tester, find.text('Food'));
    expect(find.text('Edit category'), findsOneWidget);
  });
}
