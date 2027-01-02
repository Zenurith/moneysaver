import 'dart:async';

import 'package:pratical/features/budgets/model/budget.dart';
import 'package:pratical/features/budgets/model/budget_alert.dart';
import 'package:pratical/features/budgets/model/budget_alert_repository.dart';
import 'package:pratical/features/reminders/model/reminder.dart';
import 'package:pratical/features/reminders/model/reminder_repository.dart';

class FakeReminderRepository
    implements ReminderRepository, BudgetAlertRepository {
  @override
  bool supported = true;
  ReminderSettings settings = const ReminderSettings();
  bool permission = true;
  Object? error, settingsError;
  Completer<void>? gate;

  /// Every schedule sent to the device, the latest last.
  final schedules = <List<Reminder>>[];

  /// The reminders to leave alone if still on their way, for each schedule.
  final due = <List<Reminder>>[];

  /// Every budget alert shown, and those still on the phone by budget id.
  final alerts = <String>[];
  final visibleAlerts = <String, String>{};
  final levels = <String, Map<String, BudgetStatus>>{};

  /// Holds back [show] until completed.
  Completer<void>? alertGate;

  /// The latest titles without repeats.
  List<String> get titles => [
    ...{for (final r in schedules.last) r.title},
  ];

  @override
  Future<ReminderSettings> loadSettings() async {
    if (settingsError != null) throw settingsError!;
    return settings;
  }

  @override
  Future<void> saveSettings(ReminderSettings settings) async =>
      this.settings = settings;
  @override
  Future<bool> allowed() async => permission;
  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<void> replaceAll(
    List<Reminder> reminders, {
    List<Reminder> due = const [],
  }) async {
    await gate?.future;
    if (error != null) throw error!;
    schedules.add(reminders);
    this.due.add(due);
  }

  @override
  Future<Map<String, BudgetStatus>> loadLevels(String accountId) async =>
      levels[accountId] ?? const {};
  @override
  Future<void> saveLevels(
    String accountId,
    Map<String, BudgetStatus> levels,
  ) async => this.levels[accountId] = levels;
  @override
  Future<void> show(BudgetAlert alert) async {
    await alertGate?.future;
    if (error != null) throw error!;
    alerts.add(alert.title);
    visibleAlerts[alert.budgetId] = alert.title;
  }

  @override
  Future<void> hide(String budgetId) async => visibleAlerts.remove(budgetId);
  @override
  Future<void> hideAll() async => visibleAlerts.clear();
}
