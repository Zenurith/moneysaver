import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pratical/data/device_advice_consent_repository.dart';
import 'package:pratical/data/device_appearance_repository.dart';
import 'package:pratical/data/device_reminder_repository.dart';
import 'package:pratical/data/device_saved_copy.dart';
import 'package:pratical/data/device_waiting_transaction_repository.dart';
import 'package:pratical/data/secure_session_storage.dart';
import 'package:pratical/features/appearance/model/appearance_repository.dart';
import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/transactions/model/transaction.dart';
import 'package:pratical/features/transactions/model/waiting_transaction.dart';
import 'package:pratical/models/finance.dart';

/// What the app keeps and schedules on the phone, with the real secure storage
/// and notifications. See docs/ARCHITECTURE.md before running it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();
  const owner = 'user-1';

  setUp(storage.deleteAll);
  tearDownAll(storage.deleteAll);

  testWidgets('keeps waiting transactions per user', (tester) async {
    final item = WaitingTransaction(
      'a',
      TransactionDraft(
        type: EntryType.expense,
        categoryId: 'food',
        amount: 1250,
        date: DateTime(2026, 12, 24),
        note: 'Kedai “Ñasi” 茶\nRoti 4.50',
        moneyAccountId: 'tng',
      ),
      problem: 'Refused',
    );
    await const DeviceWaitingTransactionRepository(storage).save(owner, [item]);

    const again = DeviceWaitingTransactionRepository(FlutterSecureStorage());
    final loaded = (await again.load(owner)).single;
    expect(loaded.id, 'a');
    expect(loaded.draft.amount, 1250);
    expect(loaded.draft.date, DateTime(2026, 12, 24));
    expect(loaded.draft.note, item.draft.note);
    expect(loaded.draft.moneyAccountId, 'tng');
    expect(loaded.problem, 'Refused');
    expect(await again.load('user-2'), isEmpty);
    await again.save(owner, const []);
    expect(await again.load(owner), isEmpty);
  });

  testWidgets('keeps copies for one user until they are cleared', (
    tester,
  ) async {
    await savedRecentTransactionsCopy(storage).write(owner, [
      Transaction(
        id: 't',
        type: EntryType.income,
        categoryId: 'salary',
        amount: 300000,
        date: DateTime(2026, 12, 1),
        note: 'Pay',
      ),
    ]);
    final copy = savedRecentTransactionsCopy(storage);
    expect((await copy.read(owner))!.single.amount, 300000);
    expect(await copy.read('user-2'), isNull);
    await copy.clear();
    expect(await copy.read(owner), isNull);
  });

  testWidgets('keeps the session, and removes it', (tester) async {
    const session = SecureSessionStorage(storage);
    await session.persistSession('made-up session');
    expect(await session.hasAccessToken(), isTrue);
    expect(await session.accessToken(), 'made-up session');
    await session.removePersistedSession();
    expect(await session.hasAccessToken(), isFalse);
  });

  testWidgets('keeps the settings', (tester) async {
    const appearance = DeviceAppearanceRepository(storage);
    expect(await appearance.load(), Appearance.system);
    await appearance.save(Appearance.dark);
    expect(await appearance.load(), Appearance.dark);

    const consent = DeviceAdviceConsentRepository(storage);
    await consent.agree(owner);
    expect(await consent.hasAgreed(owner), isTrue);
    expect(await consent.hasAgreed('user-2'), isFalse);
    expect(
      await const DeviceAdviceConsentRepository.forChat(storage)
          .hasAgreed(owner),
      isFalse,
    );

    DeviceReminderRepository reminders() =>
        DeviceReminderRepository(storage, FlutterLocalNotificationsPlugin());
    await reminders().saveSettings(
      const ReminderSettings(enabled: true, minuteOfDay: 8 * 60),
    );
    final settings = await reminders().loadSettings();
    expect(settings.enabled, isTrue);
    expect(settings.minuteOfDay, 8 * 60);
    await reminders().saveLevels(owner, {'b': BudgetStatus.over});
    expect(await reminders().loadLevels(owner), {'b': BudgetStatus.over});
    expect(await reminders().loadLevels('user-2'), isEmpty);
  });

  testWidgets('schedules reminders, replaces them and clears them', (
    tester,
  ) async {
    final plugin = FlutterLocalNotificationsPlugin();
    Future<List<String?>> waiting() async => [
      for (final request in await plugin.pendingNotificationRequests())
        request.title,
    ]..sort();
    Reminder bill(int days, String title) =>
        Reminder.bill(DateTime.now().add(Duration(days: days)), title);

    final rent = bill(1, 'Rent is due'), phone = bill(2, 'Phone is due');
    await DeviceReminderRepository(storage, plugin).replaceAll([rent, phone]);
    expect(await waiting(), ['Phone is due', 'Rent is due']);

    final later = DeviceReminderRepository(storage, plugin);
    await later.replaceAll([phone, bill(3, 'Water is due')]);
    expect(await waiting(), ['Phone is due', 'Water is due']);
    await later.replaceAll(const []);
    expect(await waiting(), isEmpty);
  });
}
