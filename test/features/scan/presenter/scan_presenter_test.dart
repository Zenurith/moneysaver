import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/scan/presenter/scan_presenter.dart';
import 'package:pratical/models/finance.dart';

import '../../../support/fake_picture_reader.dart';
import '../../../support/fake_transaction_repository.dart';

void main() {
  late FakePictureReader reader;
  late FakeTransactionRepository transactions;
  late ScanPresenter presenter;
  setUp(() async {
    reader = FakePictureReader()..rows = ['Total | 12.50'];
    transactions = FakeTransactionRepository();
    presenter = ScanPresenter(
      reader,
      transactions,
      now: () => DateTime(2026, 12, 24, 15, 30),
    );
    await presenter.setAccount('ana');
  });
  tearDown(() => presenter.dispose());

  test('reads a photo, and is busy meanwhile', () async {
    reader.gate = Completer();
    final scan = presenter.scan(camera: true);
    expect(presenter.state.busy, isTrue);
    expect(await presenter.scan(camera: true), isNull);
    reader.gate!.complete();
    expect((await scan)!.amount, 1250);
    expect(presenter.state.busy, isFalse);
    expect(reader.cameras, [true]);
  });

  test('going back without a picture changes nothing', () async {
    reader.rows = null;
    expect(await presenter.scan(camera: false), isNull);
    expect(presenter.state.error, isNull);
    expect(presenter.state.busy, isFalse);
  });

  test('shows why a picture failed, until the form opens again', () async {
    reader.error = const AppFailure('No camera');
    expect(await presenter.scan(camera: true), isNull);
    expect(presenter.state.error, 'No camera');
    presenter.begin();
    expect(presenter.state.error, isNull);
  });

  test('drops a picture of a closed form or another account', () async {
    reader.gate = Completer();
    final closed = presenter.scan(camera: true);
    presenter.begin();
    final other = presenter.scan(camera: true);
    unawaited(presenter.setAccount('ben'));
    reader.gate!.complete();
    expect(await closed, isNull);
    expect(await other, isNull);
    expect(presenter.state.busy, isFalse);
  });

  test(
    'deletes leftover photos at sign-in, and reads none signed out',
    () async {
      expect(reader.cleanups, 1);
      await presenter.setAccount(null);
      expect(reader.cleanups, 1);
      expect(await presenter.scan(camera: true), isNull);
      expect(reader.cameras, isEmpty);
    },
  );

  test('finds the same spending on that day', () async {
    transactions
      ..put(testTransaction('a', amount: 1250))
      ..put(testTransaction('b', amount: 900, type: EntryType.income));
    final day = DateTime(2026, 12, 24);
    expect(await presenter.isRecorded(1250, day), isTrue);
    expect(await presenter.isRecorded(1251, day), isFalse);
    expect(await presenter.isRecorded(900, day), isFalse);
    expect(await presenter.isRecorded(1250, DateTime(2026, 12, 23)), isFalse);
    // The month is loaded once for each form.
    expect(transactions.loads, hasLength(1));
    presenter.begin();
    await presenter.isRecorded(1250, day);
    expect(transactions.loads, hasLength(2));
  });

  test('does not know without a connection, and tries again', () async {
    transactions
      ..put(testTransaction('a', amount: 1250))
      ..loadError = const AppFailure('No connection');
    final day = DateTime(2026, 12, 24);
    expect(await presenter.isRecorded(1250, day), isNull);
    transactions.loadError = null;
    expect(await presenter.isRecorded(1250, day), isTrue);
  });
}
