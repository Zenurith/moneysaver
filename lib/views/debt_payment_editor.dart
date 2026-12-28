import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/debts/model/debt.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/date_choice.dart';
import '../widgets/status_line.dart';
import 'category_field.dart';
import 'debt_screen.dart';
import 'money_account_field.dart';

/// Records a payment of [debt], through its bill or as an extra.
Future<void> showDebtPaymentEditor(
  BuildContext context,
  AppPresenters presenters,
  Debt debt,
) async {
  presenters.debts.beginEditing();
  presenters.bills.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DebtPaymentEditor(presenters: presenters, debt: debt),
  );
}

class DebtPaymentEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Debt debt;
  const DebtPaymentEditor({
    super.key,
    required this.presenters,
    required this.debt,
  });

  @override
  State<DebtPaymentEditor> createState() => _DebtPaymentEditorState();
}

class _DebtPaymentEditorState extends State<DebtPaymentEditor> {
  final _form = GlobalKey<FormState>();

  /// Kept as it was when the sheet opened, so a retry is still for the same
  /// due date.
  late final _bill = activeBillOf(
    widget.debt,
    widget.presenters.bills.state.bills,
  );

  /// A bill that is due much later was probably paid already.
  late var _payBill = switch (_bill?.status(_today)) {
    BillStatus.overdue || BillStatus.dueSoon => true,
    _ => false,
  };
  late final _amount = TextEditingController(text: _suggestedAmount);
  late var _date = _today;
  late var _categoryId = _suggestedCategory;
  late var _moneyAccountId = suggestedAccount(widget.presenters);

  DateTime get _today => widget.presenters.debts.today;
  String get _currency => widget.presenters.auth.state.account?.currency ?? '';

  /// Extra payments vary, so nothing is suggested next to a bill.
  String get _suggestedAmount {
    final amount = switch (_bill) {
      final bill? => _payBill ? bill.amount : null,
      null => widget.debt.monthlyPayment,
    };
    return amount == null ? '' : amountInput(amount);
  }

  /// The category of the linked bill, or the one used last for this debt.
  String? get _suggestedCategory {
    final AppPresenters(:bills, :debts) = widget.presenters;
    return bills.state.bills
            ?.where((bill) => bill.id == widget.debt.billId)
            .firstOrNull
            ?.categoryId ??
        debts.state.payments?.firstOrNull?.categoryId;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _choose({required bool payBill}) {
    if (payBill == _payBill) return;
    final untouched = _amount.text == _suggestedAmount;
    setState(() {
      _payBill = payBill;
      if (untouched) _amount.text = _suggestedAmount;
    });
  }

  Future<void> _pickDate() async {
    final entered = widget.debt.enteredOn;
    final first = _payBill ? DateTime(2000) : entered;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(first) ? _date : first,
      lastDate: _today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pay() async {
    if (!_form.currentState!.validate()) return;
    final amount = minorUnits(_amount.text)!;
    final AppPresenters(:bills, :debts) = widget.presenters;
    final paid = _payBill
        ? await bills.pay(
            _bill!,
            amount: amount,
            paidOn: _date,
            moneyAccountId: _moneyAccountId,
          )
        : await debts.pay(
            widget.debt,
            amount: amount,
            paidOn: _date,
            // Empty when there are no categories, which the presenter refuses.
            categoryId: _categoryId ?? '',
            moneyAccountId: _moneyAccountId,
          );
    if (paid && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.bills,
    builder: (context, bills) => PresenterBuilder(
      presenter: widget.presenters.debts,
      builder: (context, debts) {
        final saving = bills.saving || debts.saving;
        final tooEarly = _payBill
            ? null
            : DebtInputRules.extraPaidOn(widget.debt, _date);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pay ${widget.debt.name}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                const Text('This adds an expense to your transactions.'),
                const SizedBox(height: 20),
                if (_bill case final bill?) ..._billChoice(bill),
                TextFormField(
                  key: const ValueKey('paid amount'),
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Amount paid',
                    suffixText: _currency,
                  ),
                  // The note below depends on the amount.
                  onChanged: (_) => setState(() {}),
                  validator: DebtInputRules.payment,
                ),
                ..._note(context),
                if (!_payBill) ...[
                  const SizedBox(height: 16),
                  CategoryField(
                    presenters: widget.presenters,
                    type: EntryType.expense,
                    selected: _categoryId,
                    onChanged: (value) => _categoryId = value,
                    validator: DebtInputRules.categoryId,
                  ),
                ],
                MoneyAccountField(
                  presenters: widget.presenters,
                  selected: _moneyAccountId,
                  onChanged: (id) => setState(() => _moneyAccountId = id),
                ),
                const SizedBox(height: 16),
                DateChoice(
                  date: _date,
                  today: _today,
                  onChanged: (date) => setState(() => _date = date),
                  onPickOther: _pickDate,
                ),
                if (tooEarly ?? (_payBill ? bills.error : debts.error)
                    case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: saving || tooEarly != null ? null : _pay,
                  child: Text(saving ? 'One moment…' : 'Confirm payment'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _billChoice(Bill bill) => [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoicePill(
          label: 'This month’s bill',
          selected: _payBill,
          onTap: () => _choose(payBill: true),
        ),
        ChoicePill(
          label: 'Extra payment',
          selected: !_payBill,
          onTap: () => _choose(payBill: false),
        ),
      ],
    ),
    const SizedBox(height: 8),
    Text(
      _payBill
          ? 'Marks ${bill.name}, due ${dayLabel(bill.dueDate!)}, as paid.'
          : 'On top of ${bill.name}, which stays due ${dayLabel(bill.dueDate!)}.',
      style: TextStyle(color: context.colors.mutedInk),
    ),
    const SizedBox(height: 16),
  ];

  /// What the payment does to the debt, when that may surprise.
  List<Widget> _note(BuildContext context) {
    final debt = widget.debt, amount = minorUnits(_amount.text);
    final String text;
    if (_payBill && _date.isBefore(debt.enteredOn)) {
      text =
          'You entered the balance on ${dayLabel(debt.enteredOn)}, so it '
          'already includes this payment. The bill is marked as paid, and what '
          'you owe stays the same.';
    } else if (amount != null && amount > debt.owed) {
      text =
          'This is more than the ${money(debt.owed, _currency)} left in the '
          'app. The debt will show as paid off.';
    } else {
      return const [];
    }
    return [
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: StatusLine(
          icon: AppIcons.info,
          color: context.colors.mutedInk,
          text: text,
        ),
      ),
    ];
  }
}
