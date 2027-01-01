import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/model/saved_copy.dart';
import '../features/auth/model/account.dart';
import '../features/bills/model/bill.dart';
import '../features/budgets/model/budget.dart';
import '../features/categories/model/category.dart';
import '../features/debts/model/debt.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/overview/model/month_summary.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/transactions/model/transaction.dart';
import '../features/wishlist/model/wish.dart';
import '../models/category_total.dart';
import '../models/finance.dart';
import 'transaction_json.dart';

/// Keeps a copy in secure storage, so it is encrypted.
class DeviceSavedCopy<T> implements SavedCopy<T> {
  final FlutterSecureStorage _storage;
  final String _key;
  final Object? Function(T value) _encode;
  final T Function(dynamic json) _decode;

  /// One at a time, so a copy written late never outlives [clear].
  Future<void> _last = Future.value();
  DeviceSavedCopy(this._storage, this._key, this._encode, this._decode);

  @override
  Future<T?> read(String owner) async {
    try {
      final text = await _storage.read(key: _key);
      if (text == null) return null;
      final json = jsonDecode(text) as Map<String, dynamic>;
      return json['owner'] == owner ? _decode(json['value']) : null;
    } catch (_) {
      // Unreadable, or written by another version of the app.
      return null;
    }
  }

  @override
  Future<void> write(String owner, T value) => _next(
    () => _storage.write(
      key: _key,
      value: jsonEncode({'owner': owner, 'value': _encode(value)}),
    ),
  );

  @override
  Future<void> clear() => _next(() => _storage.delete(key: _key));

  Future<void> _next(Future<void> Function() action) =>
      _last = _last.then((_) => action()).catchError((_) {});
}

DeviceSavedCopy<Account> savedAccountCopy(FlutterSecureStorage storage) =>
    DeviceSavedCopy(
      storage,
      'copy_account',
      (account) => {
        'id': account.id,
        'name': account.name,
        'email': account.email,
        'currency': account.currency,
      },
      (json) => Account(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        currency: json['currency'] as String,
      ),
    );

DeviceSavedCopy<List<Category>> savedCategoriesCopy(
  FlutterSecureStorage storage,
) => DeviceSavedCopy(
  storage,
  'copy_categories',
  (categories) => [
    for (final category in categories)
      {
        'id': category.id,
        'name': category.name,
        'type': category.type.name,
        'icon': category.icon,
        'color': category.color,
      },
  ],
  (json) => [
    for (final row in json as List)
      Category(
        id: row['id'] as String,
        name: row['name'] as String,
        type: EntryType.values.byName(row['type'] as String),
        icon: row['icon'] as String,
        color: row['color'] as String,
      ),
  ],
);

/// Also keeps when the value was loaded.
DeviceSavedCopy<Loaded<T>> _loadedCopy<T>(
  FlutterSecureStorage storage,
  String key,
  Object? Function(T value) encode,
  T Function(dynamic json) decode,
) => DeviceSavedCopy(
  storage,
  key,
  (loaded) => {
    'at': loaded.at.toUtc().toIso8601String(),
    'value': encode(loaded.value),
  },
  (json) => Loaded(
    decode(json['value']),
    DateTime.parse(json['at'] as String).toLocal(),
  ),
);

DeviceSavedCopy<Loaded<List<MoneyAccount>>> savedMoneyAccountsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_money_accounts',
  (accounts) => [
    for (final account in accounts)
      {
        'id': account.id,
        'name': account.name,
        'kind': account.kind.name,
        'opening': account.opening,
        'balance': account.balance,
      },
  ],
  (json) => [
    for (final row in json as List)
      MoneyAccount(
        id: row['id'] as String,
        name: row['name'] as String,
        kind: MoneyAccountKind.values.byName(row['kind'] as String),
        opening: row['opening'] as int,
        balance: row['balance'] as int,
      ),
  ],
);

DeviceSavedCopy<Loaded<SavedMonth>> savedOverviewCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_overview',
  (saved) => {
    'month': dateOf(saved.month),
    'totals': [
      for (final total in saved.summary.totals)
        {
          'type': total.type.name,
          'category_id': total.categoryId,
          'amount': total.amount,
        },
    ],
    'recent': _transactionsToJson(saved.summary.recent),
  },
  (json) => (
    month: DateTime.parse(json['month'] as String),
    summary: MonthSummary(
      totals: [
        for (final row in json['totals'] as List)
          CategoryTotal(
            type: EntryType.values.byName(row['type'] as String),
            categoryId: row['category_id'] as String,
            amount: row['amount'] as int,
          ),
      ],
      recent: _transactionsFromJson(json['recent']),
    ),
  ),
);

DeviceSavedCopy<Loaded<SavedTransactions>> savedTransactionsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_transactions',
  (saved) => {
    'month': dateOf(saved.month),
    'items': _transactionsToJson(saved.items),
    'has_more': saved.hasMore,
  },
  (json) => (
    month: DateTime.parse(json['month'] as String),
    items: _transactionsFromJson(json['items']),
    hasMore: json['has_more'] as bool,
  ),
);

DeviceSavedCopy<Loaded<SavedBudgets>> savedBudgetsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_budgets',
  (saved) => {
    'month': dateOf(saved.month),
    'budgets': [
      for (final BudgetProgress(:budget, :spent) in saved.budgets)
        {
          'id': budget.id,
          'category_id': budget.categoryId,
          'limit': budget.limit,
          'alert_threshold': budget.alertThreshold,
          'spent': spent,
        },
    ],
  },
  (json) => (
    month: DateTime.parse(json['month'] as String),
    budgets: [
      for (final row in json['budgets'] as List)
        BudgetProgress(
          Budget(
            id: row['id'] as String,
            categoryId: row['category_id'] as String?,
            limit: row['limit'] as int,
            alertThreshold: row['alert_threshold'] as int,
          ),
          row['spent'] as int,
        ),
    ],
  ),
);

DeviceSavedCopy<Loaded<List<Bill>>> savedBillsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_bills',
  (bills) => [
    for (final bill in bills)
      {
        'id': bill.id,
        'name': bill.name,
        'category_id': bill.categoryId,
        'amount': bill.amount,
        'repeat': bill.repeat.name,
        'due_date': _dayToJson(bill.dueDate),
        'added_at': bill.addedAt?.toIso8601String(),
      },
  ],
  (json) => [
    for (final row in json as List)
      Bill(
        id: row['id'] as String,
        name: row['name'] as String,
        categoryId: row['category_id'] as String,
        amount: row['amount'] as int,
        repeat: BillRepeat.values.byName(row['repeat'] as String),
        dueDate: _dateFromJson(row['due_date']),
        addedAt: _dateFromJson(row['added_at']),
      ),
  ],
);

DeviceSavedCopy<Loaded<List<SavingsGoal>>> savedGoalsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_goals',
  (goals) => [
    for (final goal in goals)
      {
        'id': goal.id,
        'name': goal.name,
        'target': goal.target,
        'saved': goal.saved,
        'target_date': _dayToJson(goal.targetDate),
        'wish_id': goal.wishId,
      },
  ],
  (json) => [
    for (final row in json as List)
      SavingsGoal(
        id: row['id'] as String,
        name: row['name'] as String,
        target: row['target'] as int,
        saved: row['saved'] as int,
        targetDate: _dateFromJson(row['target_date']),
        wishId: row['wish_id'] as String?,
      ),
  ],
);

DeviceSavedCopy<Loaded<List<Debt>>> savedDebtsCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_debts',
  (debts) => [
    for (final debt in debts)
      {
        'id': debt.id,
        'name': debt.name,
        'kind': debt.kind.name,
        'owed': debt.owed,
        'interest': debt.interest,
        'entered_owed': debt.enteredOwed,
        'entered_at': debt.enteredAt.toIso8601String(),
        'entered_on': _dayToJson(debt.enteredOn),
        'started_owed': debt.startedOwed,
        'paid': debt.paid,
        'rate': debt.rate,
        'monthly_payment': debt.monthlyPayment,
        'bill_id': debt.billId,
      },
  ],
  (json) => [
    for (final row in json as List)
      Debt(
        id: row['id'] as String,
        name: row['name'] as String,
        kind: DebtKind.values.byName(row['kind'] as String),
        owed: row['owed'] as int,
        interest: row['interest'] as int,
        enteredOwed: row['entered_owed'] as int,
        enteredAt: DateTime.parse(row['entered_at'] as String),
        enteredOn: DateTime.parse(row['entered_on'] as String),
        startedOwed: row['started_owed'] as int,
        paid: row['paid'] as int,
        rate: row['rate'] as int,
        monthlyPayment: row['monthly_payment'] as int?,
        billId: row['bill_id'] as String?,
      ),
  ],
);

DeviceSavedCopy<Loaded<List<Wish>>> savedWishesCopy(
  FlutterSecureStorage storage,
) => _loadedCopy(
  storage,
  'copy_wishes',
  (wishes) => [
    for (final wish in wishes)
      {
        'id': wish.id,
        'name': wish.name,
        'reason': wish.reason,
        'price': wish.price,
        'kind': wish.kind.name,
        'added_on': _dayToJson(wish.addedOn),
        'wait_days': wish.waitDays,
        'status': wish.status.name,
        'mood': wish.mood?.name,
        'bought_on': _dayToJson(wish.boughtOn),
        'paid': wish.paid,
        'worth': wish.worth?.name,
      },
  ],
  (json) => [
    for (final row in json as List)
      Wish(
        id: row['id'] as String,
        name: row['name'] as String,
        reason: row['reason'] as String,
        price: row['price'] as int,
        kind: WishKind.values.byName(row['kind'] as String),
        addedOn: DateTime.parse(row['added_on'] as String),
        waitDays: row['wait_days'] as int,
        status: WishStatus.values.byName(row['status'] as String),
        mood: switch (row['mood']) {
          final String name => WishMood.values.byName(name),
          _ => null,
        },
        boughtOn: _dateFromJson(row['bought_on']),
        paid: row['paid'] as int?,
        worth: switch (row['worth']) {
          final String name => WishWorth.values.byName(name),
          _ => null,
        },
      ),
  ],
);

String? _dayToJson(DateTime? day) => day == null ? null : dateOf(day);

DateTime? _dateFromJson(dynamic json) =>
    json == null ? null : DateTime.parse(json as String);

DeviceSavedCopy<List<Transaction>> savedRecentTransactionsCopy(
  FlutterSecureStorage storage,
) => DeviceSavedCopy(
  storage,
  'copy_recent_transactions',
  _transactionsToJson,
  _transactionsFromJson,
);

List<Object?> _transactionsToJson(List<Transaction> transactions) => [
  for (final item in transactions)
    {
      'id': item.id,
      ...draftToJson(
        TransactionDraft(
          type: item.type,
          categoryId: item.categoryId,
          amount: item.amount,
          date: item.date,
          note: item.note,
          moneyAccountId: item.moneyAccountId,
        ),
      ),
    },
];

List<Transaction> _transactionsFromJson(dynamic json) => [
  for (final row in json as List)
    draftFromJson(row as Map<String, dynamic>).withId(row['id'] as String),
];
