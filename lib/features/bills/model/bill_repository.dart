import 'bill.dart';

abstract interface class BillRepository {
  /// The most payments [loadPayments] returns.
  static const maxPayments = 100;

  /// Every bill, the earliest due date first and paid ones last.
  Future<List<Bill>> loadBills();

  /// The bill's latest payments, newest first.
  Future<List<BillPayment>> loadPayments(String billId);

  /// What was paid through bills from [from] until the day [before]. Payments
  /// whose transaction was deleted are not counted.
  Future<int> loadPaidTotal({required DateTime from, required DateTime before});

  /// Saves a new bill under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe.
  Future<void> add(String id, BillDraft draft);
  Future<void> update(String id, BillDraft draft);

  /// Takes the due date away, so nothing is due any more. Keeps the bill and its
  /// payments.
  Future<void> end(String id);

  /// Keeps the transactions of past payments.
  Future<void> delete(String id);

  /// Adds a transaction and moves [bill] to its next due date. Repeating it
  /// with the same [paymentId] never pays twice. Fails when the bill has been
  /// paid or moved since it was loaded.
  Future<void> pay(
    String paymentId,
    Bill bill, {
    required int amount,
    required DateTime paidOn,
    String? moneyAccountId,
  });

  /// Removes the bill's latest payment with its transaction, and brings its
  /// due date back.
  Future<void> undoPayment(String paymentId);
}
