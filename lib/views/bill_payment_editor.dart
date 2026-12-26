import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../models/finance.dart';
import '../widgets/date_choice.dart';
import 'money_account_field.dart';

/// Asks how much was paid and when, then marks [bill] as paid.
Future<void> showBillPaymentEditor(
  BuildContext context,
  AppPresenters presenters,
  Bill bill,
) async {
  presenters.bills.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => BillPaymentEditor(presenters: presenters, bill: bill),
  );
}

class BillPaymentEditor extends StatefulWidget {
  final AppPresenters presenters;

  /// Kept as it was when the sheet opened, so a retry is still for the same
  /// due date.
  final Bill bill;
  const BillPaymentEditor({
    super.key,
    required this.presenters,
    required this.bill,
  });

  @override
  State<BillPaymentEditor> createState() => _BillPaymentEditorState();
}

class _BillPaymentEditorState extends State<BillPaymentEditor> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: amountInput(widget.bill.amount),
  );
  late var _date = widget.presenters.bills.today;
  late var _moneyAccountId = suggestedAccount(widget.presenters);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: widget.presenters.bills.today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pay() async {
    if (!_form.currentState!.validate()) return;
    final paid = await widget.presenters.bills.pay(
      widget.bill,
      amount: minorUnits(_amount.text)!,
      paidOn: _date,
      moneyAccountId: _moneyAccountId,
    );
    if (paid && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.bills,
    builder: (context, state) => SingleChildScrollView(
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
              'Pay ${widget.bill.name}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text('This adds an expense to your transactions.'),
            const SizedBox(height: 20),
            TextFormField(
              key: const ValueKey('paid amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount paid',
                suffixText:
                    widget.presenters.auth.state.account?.currency ?? '',
              ),
              validator: BillInputRules.amount,
            ),
            MoneyAccountField(
              presenters: widget.presenters,
              selected: _moneyAccountId,
              onChanged: (id) => setState(() => _moneyAccountId = id),
            ),
            const SizedBox(height: 16),
            DateChoice(
              date: _date,
              today: widget.presenters.bills.today,
              onChanged: (date) => setState(() => _date = date),
              onPickOther: _pickDate,
            ),
            if (state.error case final message?)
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
              onPressed: state.saving ? null : _pay,
              child: Text(state.saving ? 'One moment…' : 'Confirm payment'),
            ),
          ],
        ),
      ),
    ),
  );
}
