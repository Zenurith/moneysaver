import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/debts/model/debt.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/confirm_delete.dart';
import 'debt_screen.dart';

/// Opens the editor. Returns whether the debt was deleted.
Future<bool> showDebtEditor(
  BuildContext context,
  AppPresenters presenters, [
  Debt? debt,
]) async {
  presenters.debts.beginEditing();
  final deleted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DebtEditor(presenters: presenters, debt: debt),
  );
  return deleted ?? false;
}

/// Bottom sheet for adding a debt, or editing and deleting [debt]. Its type is
/// fixed, and what is owed has its own editor. Closes with true after deleting.
class DebtEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Debt? debt;
  const DebtEditor({super.key, required this.presenters, this.debt});

  @override
  State<DebtEditor> createState() => _DebtEditorState();
}

class _DebtEditorState extends State<DebtEditor> {
  final _form = GlobalKey<FormState>();
  late var _kind = widget.debt?.kind;
  late var _interestIncluded = widget.debt?.interestIncluded ?? false;
  late final _name = TextEditingController(text: widget.debt?.name);
  late final _rate = _amount(widget.debt?.rate);
  late final _payment = _amount(widget.debt?.monthlyPayment);
  final _owed = TextEditingController(), _count = TextEditingController();
  late var _billId = widget.debt?.billId;

  static TextEditingController _amount(int? amount) => TextEditingController(
    text: amount == null || amount == 0 ? '' : amountInput(amount),
  );

  @override
  void initState() {
    super.initState();
    // A card may really charge nothing for now.
    if (widget.debt case Debt(kind: DebtKind.card, rate: 0)) _rate.text = '0';
  }

  @override
  void dispose() {
    for (final field in [_name, _rate, _payment, _owed, _count]) {
      field.dispose();
    }
    super.dispose();
  }

  bool get _asksRate =>
      _kind == DebtKind.card || _kind == DebtKind.loan && !_interestIncluded;

  Future<void> _save(DebtKind kind) async {
    if (!_form.currentState!.validate()) return;
    final payment = minorUnits(_payment.text);
    final saved = await widget.presenters.debts.save(
      DebtDraft(
        name: _name.text,
        kind: kind,
        owed:
            widget.debt?.owed ??
            (kind == DebtKind.instalments
                ? payment! * DebtInputRules.countOf(_count.text)!
                : DebtInputRules.units(_owed.text)!),
        rate: _asksRate ? DebtInputRules.rateOf(_rate.text)! : 0,
        monthlyPayment: payment,
        billId: _billId,
      ),
      debt: widget.debt,
    );
    if (saved && mounted) Navigator.pop(context, false);
  }

  Future<void> _delete(Debt debt) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this debt?',
      message: 'Its bill and past payments stay.',
    );
    if (!confirmed || !mounted) return;
    final deleted = await widget.presenters.debts.delete(debt.id);
    if (deleted && mounted) Navigator.pop(context, true);
  }

  void _chooseBill(String? id, List<Bill> bills) {
    _billId = id;
    final bill = bills.where((bill) => bill.id == id).firstOrNull;
    if (bill == null) return;
    if (_name.text.trim().isEmpty) _name.text = bill.name;
    if (_payment.text.trim().isEmpty) _payment.text = amountInput(bill.amount);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.debts,
    builder: (context, state) {
      final debt = widget.debt, kind = _kind;
      final error = Theme.of(context).colorScheme.error;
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
                debt == null ? 'New debt' : 'Edit debt',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (debt == null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final choice in DebtKind.values)
                      ChoicePill(
                        label: choice.label,
                        icon: debtIcon(choice),
                        selected: choice == kind,
                        onTap: () => setState(() => _kind = choice),
                      ),
                  ],
                )
              else
                Text(debt.kind.label),
              if (kind != null) ...[
                const SizedBox(height: 20),
                ..._fields(kind),
                if (state.error case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(message, style: TextStyle(color: error)),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: state.saving ? null : () => _save(kind),
                  child: Text(state.saving ? 'One moment…' : 'Save'),
                ),
              ],
              if (debt != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(debt),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete debt'),
                ),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _fields(DebtKind kind) {
    final currency = widget.presenters.auth.state.account?.currency ?? '';
    final adding = widget.debt == null;
    const gap = SizedBox(height: 16);
    final payment = _number(
      'debt payment',
      _payment,
      switch (kind) {
        DebtKind.loan => 'Monthly instalment',
        DebtKind.card => 'What you plan to pay each month',
        DebtKind.instalments => 'Each monthly instalment',
        DebtKind.person => 'Monthly payment (optional)',
      },
      currency,
      kind == DebtKind.person
          ? DebtInputRules.optionalPayment
          : DebtInputRules.payment,
    );
    return [
      _billField(),
      gap,
      TextFormField(
        key: const ValueKey('debt name'),
        controller: _name,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: kind == DebtKind.person ? 'Who you owe' : 'Name',
        ),
        validator: DebtInputRules.name,
      ),
      gap,
      if (kind == DebtKind.loan) ...[
        Text('Interest', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (included, label) in const [
              (false, 'On what is left'),
              (true, 'Already included'),
            ])
              ChoicePill(
                label: label,
                selected: included == _interestIncluded,
                onTap: () => setState(() => _interestIncluded = included),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _interestIncluded
              ? 'The interest was fixed at the start, as with many car loans.'
              : 'The interest gets smaller as you pay the loan down.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        gap,
      ],
      if (adding && kind != DebtKind.instalments) ...[
        _number(
          'debt owed',
          _owed,
          'Left to pay now',
          currency,
          DebtInputRules.owed,
          helper: switch (kind) {
            DebtKind.loan when _interestIncluded =>
              'All the instalments left, added up',
            DebtKind.loan || DebtKind.card => 'From your latest statement',
            _ => null,
          },
        ),
        gap,
      ],
      if (_asksRate) ...[
        _number(
          'debt rate',
          _rate,
          'Interest a year',
          '%',
          kind == DebtKind.loan ? DebtInputRules.loanRate : DebtInputRules.rate,
        ),
        gap,
      ],
      payment,
      if (adding && kind == DebtKind.instalments) ...[
        gap,
        TextFormField(
          key: const ValueKey('debt count'),
          controller: _count,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Instalments left'),
          validator: DebtInputRules.count,
        ),
      ],
    ];
  }

  Widget _number(
    String key,
    TextEditingController controller,
    String label,
    String suffix,
    FormFieldValidator<String> validator, {
    String? helper,
  }) => TextFormField(
    key: ValueKey(key),
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      helperMaxLines: 2,
      errorMaxLines: 3,
      suffixText: suffix,
    ),
    validator: validator,
  );

  /// Monthly bills that do not pay another debt yet.
  Widget _billField() => PresenterBuilder(
    presenter: widget.presenters.bills,
    builder: (context, state) {
      final used = {
        for (final debt
            in widget.presenters.debts.state.debts ?? const <Debt>[])
          if (debt.id != widget.debt?.id) debt.billId,
      };
      final bills = [
        for (final bill in state.bills ?? const <Bill>[])
          if (bill.id == _billId ||
              (bill.repeat == BillRepeat.monthly && !used.contains(bill.id)))
            bill,
      ];
      return DropdownButtonFormField<String?>(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('bill ${[for (final bill in bills) bill.id].join()}'),
        isExpanded: true,
        initialValue: bills.any((bill) => bill.id == _billId) ? _billId : null,
        decoration: InputDecoration(
          labelText: 'Paid through',
          helperText: bills.isEmpty
              ? 'Add a monthly bill under Bills to link it here'
              : 'Paying this bill lowers what you owe',
          helperMaxLines: 2,
        ),
        items: [
          const DropdownMenuItem(child: Text('No bill')),
          for (final bill in bills)
            DropdownMenuItem(
              value: bill.id,
              child: Text(bill.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) => _chooseBill(id, bills),
      );
    },
  );
}
