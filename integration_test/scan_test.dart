import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/core/model/saved_copy.dart';
import 'package:pratical/data/device_picture_reader.dart';
import 'package:pratical/features/money_accounts/model/money_account.dart';

import '../test/support/fake_auth_repository.dart';
import '../test/support/fake_device.dart';
import '../test/support/fake_money_account_repository.dart';
import '../test/support/fake_transaction_repository.dart';
import '../test/support/test_app.dart';

/// Gives the app a made-up picture, in place of the camera and the gallery.
class _Pictures extends ImagePicker {
  late File file;
  final sources = <ImageSource>[];

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sources.add(source);
    return XFile(file.path);
  }

  /// Draws rows of text, where ` | ` separates a label from its value.
  Future<void> draw(List<String> rows, {double turn = 0}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(Colors.white, BlendMode.src)
      ..translate(540, 700)
      ..rotate(turn)
      ..translate(-540, -700);
    for (final (y, row) in rows.indexed) {
      for (final (x, text) in row.split(' | ').indexed) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: const TextStyle(color: Colors.black, fontSize: 40),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, Offset(150 + x * 480, 250 + y * 90));
        painter.dispose();
      }
    }
    final image = await recorder.endRecording().toImage(1080, 1400);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    file = File('${Directory.systemTemp.path}/made_up_${sources.length}.png');
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  }
}

/// The whole app on an Android device, with made-up pictures read by the real
/// ML Kit and no server. See docs/DEVICE_TESTS.md before running it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const receipt = [
    'KEDAI CONTOH',
    'Date | 23/12/2026',
    'Item | Amount',
    'Roti | 4.50',
    'Susu | 8.00',
    'Total | 12.50',
  ];
  const payment = [
    '-RM12.00',
    'Transaction Type | Payment',
    'Merchant | KEDAI CONTOH',
    'Payment Method | eWallet Balance',
    'Date/Time | 23/12/2026 14:30:05',
    'Wallet Ref | 202612230000000001',
  ];
  const remembered = [
    MoneyAccount(
      id: 'bank',
      name: 'Bank',
      kind: MoneyAccountKind.bank,
      opening: 0,
      balance: 0,
    ),
    MoneyAccount(
      id: 'tng',
      name: "Touch 'n Go",
      kind: MoneyAccountKind.ewallet,
      opening: 0,
      balance: 0,
    ),
  ];

  late FakeTransactionRepository server;
  late FakeMoneyAccountRepository accounts;
  late FakeWaitingTransactionRepository waiting;
  late _Pictures pictures;
  setUp(() {
    server = FakeTransactionRepository();
    accounts = FakeMoneyAccountRepository(server);
    waiting = FakeWaitingTransactionRepository();
    pictures = _Pictures();
  });

  String textOf(WidgetTester tester, String key) => tester
      .widget<EditableText>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(EditableText),
        ),
      )
      .controller
      .text;
  bool chosen(WidgetTester tester, String label) => tester
      .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
      .selected;

  Future<void> scan(
    WidgetTester tester,
    List<String> rows, {
    bool camera = false,
    double turn = 0,
  }) async {
    await pictures.draw(rows, turn: turn);
    await openTestApp(
      tester,
      size: const Size(360, 1200),
      transactions: server,
      moneyAccounts: accounts,
      waiting: waiting,
      pictures: DevicePictureReader(pictures),
      moneyAccountsCopy: FakeSavedCopy<Loaded<List<MoneyAccount>>>()
        ..owner = testAccount.id
        ..value = Loaded(remembered, DateTime(2026, 12, 23, 9, 5)),
    );
    await tapOn(tester, find.text('Transactions'));
    await tapOn(tester, find.text('Add transaction'));
    await tapOn(tester, find.text('Scan a receipt'));
    await tapOn(
      tester,
      find.text(camera ? 'Take a photo' : 'Choose a picture'),
    );
    // ML Kit works outside the app, so there is no frame to wait for.
    final limit = DateTime.now().add(const Duration(seconds: 20));
    while (find.text('Reading…').evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(limit)) fail('Reading took too long.');
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('reads a crooked receipt, and keeps no picture', (tester) async {
    await scan(tester, receipt, camera: true, turn: .1);
    expect(pictures.sources, [ImageSource.camera]);
    expect(textOf(tester, 'amount'), '12.50');
    expect(textOf(tester, 'note'), 'KEDAI CONTOH\nRoti 4.50\nSusu 8.00');
    expect(chosen(tester, 'Yesterday'), isTrue);
    expect(pictures.file.existsSync(), isFalse);
    expect(server.stored, isEmpty, reason: 'nothing is saved before Save');
  });

  testWidgets('reads a payment, and chooses its money account', (tester) async {
    for (final account in remembered) {
      await accounts.addAccount(
        account.id,
        MoneyAccountDraft(
          name: account.name,
          kind: account.kind,
          opening: 10000,
        ),
      );
    }
    await scan(tester, payment);
    expect(pictures.sources, [ImageSource.gallery]);
    expect(textOf(tester, 'amount'), '12.00');
    expect(textOf(tester, 'note'), 'KEDAI CONTOH');
    expect(chosen(tester, 'Yesterday'), isTrue);
    expect(chosen(tester, "Touch 'n Go"), isTrue);
  });

  testWidgets('scans offline, and sends it once the connection is back', (
    tester,
  ) async {
    accounts.loadError = const OfflineFailure();
    server.changeError = const OfflineFailure();
    await scan(tester, payment);
    expect(chosen(tester, "Touch 'n Go"), isTrue);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Food'));
    await tapOn(tester, find.text('Save'));
    expect(find.text('Waiting to send'), findsOneWidget);
    expect(server.stored, isEmpty);
    expect(waiting.stored[testAccount.id], hasLength(1));

    server.changeError = null;
    await tapOn(tester, find.text('Send now'));
    expect(find.text('Waiting to send'), findsNothing);
    expect(waiting.stored, isEmpty);
    final sent = server.stored.values.single;
    expect(sent.amount, 1200);
    expect(sent.date, DateTime(2026, 12, 23));
    expect(sent.moneyAccountId, 'tng');
  });
}
