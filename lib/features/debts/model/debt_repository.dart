import 'debt.dart';

abstract interface class DebtRepository {
  /// The most payments [loadPayments] returns.
  static const maxPayments = 100;

  /// Every debt, oldest first, with what is still owed after the payments of
  /// its bill and the estimated interest.
  Future<List<Debt>> loadDebts();

  /// The payments that lowered [debt] since its amount was entered, newest
  /// first.
  Future<List<DebtPayment>> loadPayments(Debt debt);

  /// Saves a new debt under [id]. Repeating it with the same id replaces the
  /// first attempt, so a retry is safe.
  Future<void> add(String id, DebtDraft draft);

  /// With [setOwed], the draft's amount replaces what is owed now. Without it
  /// the amount is left alone, so payments made meanwhile are not lost.
  Future<void> update(String id, DebtDraft draft, {required bool setOwed});
  Future<void> delete(String id);
}
