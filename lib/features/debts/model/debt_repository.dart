import 'debt.dart';

abstract interface class DebtRepository {
  /// The most payments [loadPayments] returns.
  static const maxPayments = 100;

  /// Every debt, oldest first, with what is still owed after its payments and
  /// the estimated interest.
  Future<List<Debt>> loadDebts();

  /// The payments of the debt [id], newest first.
  Future<List<DebtPayment>> loadPayments(String id);

  /// Saves a new debt under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe. [today] is the user's day.
  Future<void> add(String id, DebtDraft draft, {required DateTime today});

  /// Changes everything but what is owed.
  Future<void> update(String id, DebtDraft draft);

  /// Saves a debt with a new monthly bill called [billId] that pays it, both or
  /// neither. With [today] the debt is added, like [add]. Without it an existing
  /// one is changed, like [update].
  Future<void> saveWithBill(
    String id,
    DebtDraft draft,
    NewDebtBill bill, {
    required String billId,
    DateTime? today,
  });

  /// Replaces what is owed with an amount that includes every payment so far.
  Future<void> setOwed(String id, int owed, {required DateTime today});

  /// Deletes the debt and keeps the transactions of its payments.
  Future<void> delete(String id);

  /// Also deletes the bill that pays it.
  Future<void> deleteWithBill(String id);

  /// Pays a debt outside its bill, which adds a transaction. Repeating it with
  /// the same [paymentId] replaces the first attempt.
  Future<void> pay(
    String paymentId,
    String id, {
    required int amount,
    required DateTime paidOn,
    required String categoryId,
    String? moneyAccountId,
  });

  /// Deletes the payment and its transaction. If it paid a bill, that is due
  /// again.
  Future<void> undoPayment(String paymentId);
}
