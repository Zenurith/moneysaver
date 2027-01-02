import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/debts/model/debt.dart';
import '../features/debts/presenter/debt_presenter.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/confirm_delete.dart';
import 'bill_editor.dart';
import 'category_field.dart';
import 'debt_screen.dart';
import 'reminders_screen.dart';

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

  /// Whether to add a monthly bill. Null until the user decides.
  bool? _remindChoice;
  DateTime? _dueDate;
  String? _categoryId;

  List<Bill>? get _bills => widget.presenters.bills.state.bills;
  Bill? get _bill => _bills?.where((bill) => bill.id == _billId).firstOrNull;

  /// Also when the bill is not among those loaded, which can be older than the
  /// debt. Only the user ends the link.
  bool get _linked => _billId != null;
  bool get _billSetsPayment => _bill?.repeat == BillRepeat.monthly;

  /// Editing must not add a bill by surprise.
  bool get _remind =>
      !_linked &&
      (_remindChoice ?? (widget.debt == null && _kind != DebtKind.person));

  /// The category of the newest bill, or the one called Bills.
  String? get _billCategory {
    if (_categoryId != null) return _categoryId;
    Bill? newest;
    for (final bill in _bills ?? const <Bill>[]) {
      final added = bill.addedAt, latest = newest?.addedAt;
      if (added != null && (latest == null || added.isAfter(latest))) {
        newest = bill;
      }
    }
    return newest?.categoryId ??
        widget.presenters.categories.state
            .ofType(EntryType.expense)
            .where((category) => category.name.trim().toLowerCase() == 'bills')
            .firstOrNull
            ?.id;
  }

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
    final payment = _billSetsPayment
        ? _bill!.amount
        : minorUnits(_payment.text);
    final saved = await widget.presenters.debts.save(
      DebtDraft(
        name: _name.text,
        kind: kind,
        owed:
            widget.debt?.owed ??
            (kind == DebtKind.instalments
                ? payment! * DebtInputRules.countOf(_count.text)!
                : minorUnitsOrZero(_owed.text)!),
        rate: _asksRate ? DebtInputRules.rateOf(_rate.text)! : 0,
        monthlyPayment: payment,
        billId: _linked ? _billId : null,
      ),
      debt: widget.debt,
      newBill: _remind
          ? NewDebtBill(
              // Empty when there are no categories, which the presenter
              // refuses.
              categoryId: _billCategory ?? '',
              dueDate: _dueDate!,
            )
          : null,
    );
    if (saved && mounted) Navigator.pop(context, false);
  }

  Future<void> _delete(Debt debt) async {
    final bill = widget.debt?.billId == null
        ? null
        : _bills?.where((bill) => bill.id == debt.billId).firstOrNull;
    var withBill = false;
    if (bill == null) {
      final confirmed = await confirmDelete(
        context,
        'Delete this debt?',
        message: 'Past payments stay in your transactions.',
      );
      if (!confirmed) return;
    } else {
      final choice = await _askAboutBill(bill);
      if (choice == null) return;
      withBill = choice;
    }
    if (!mounted) return;
    final deleted = await widget.presenters.debts.delete(
      debt.id,
      withBill: withBill,
    );
    if (deleted && mounted) Navigator.pop(context, true);
  }

  /// Whether to delete [bill] as well, or null to delete nothing.
  Future<bool?> _askAboutBill(Bill bill) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete this debt?'),
      content: Text(
        'It is paid through the bill ${bill.name}, which keeps reminding you '
        'if it stays. Past payments stay in your transactions either way.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Only the debt'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('The debt and its bill'),
        ),
      ],
    ),
  );

  Future<void> _pickBill(List<Bill> bills) async {
    final currency = widget.presenters.auth.state.account?.currency ?? '';
    final picked = await showDialog<Bill>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Which bill pays this debt?'),
        children: [
          for (final bill in bills)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, bill),
              child: Text('${bill.name}\n${money(bill.amount, currency)}'),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _billId = picked.id;
      if (_name.text.trim().isEmpty) _name.text = picked.name;
    });
  }

  /// Goes back to a payment of its own, starting with what [bill] had.
  void _stopUsing(Bill bill) => setState(() {
    if (bill.repeat == BillRepeat.monthly) {
      _payment.text = amountInput(bill.amount);
    }
    _billId = null;
    _remindChoice = false;
  });

  Future<void> _editBill(Bill bill) async {
    // Needed again if the bill does not stay monthly.
    if (bill.repeat == BillRepeat.monthly) {
      _payment.text = amountInput(bill.amount);
    }
    final deleted = await showBillEditor(context, widget.presenters, bill);
    if (deleted && mounted) _stopUsing(bill);
  }

  Future<void> _pickDueDate(FormFieldState<DateTime> field) async {
    final today = widget.presenters.debts.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 10),
    );
    if (picked == null || !mounted) return;
    field.didChange(picked);
    setState(() => _dueDate = picked);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.bills,
    builder: (context, _) =>
        PresenterBuilder(presenter: widget.presenters.debts, builder: _content),
  );

  Widget _content(BuildContext context, DebtState state) {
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
  }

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
        DebtKind.person when _remind => 'Monthly payment',
        DebtKind.person => 'Monthly payment (optional)',
      },
      currency,
      kind == DebtKind.person && !_remind
          ? DebtInputRules.optionalPayment
          : DebtInputRules.payment,
    );
    return [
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
      if (!_billSetsPayment) payment,
      if (_bill case final bill?)
        ..._linkedBill(bill, currency)
      else if (_linked && _bills != null) ...[
        gap,
        const Text('Paid through a bill that is not in your list right now.'),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => setState(() {
              _billId = null;
              _remindChoice = false;
            }),
            child: const Text('Stop using this bill'),
          ),
        ),
      ],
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
      if (!_linked) ..._newBill(),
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

  /// What the linked bill does, and ways to change that.
  List<Widget> _linkedBill(Bill bill, String currency) => [
    if (!_billSetsPayment) const SizedBox(height: 16),
    Text(
      _billSetsPayment
          ? '${money(bill.amount, currency)} a month, set by the bill '
                '${bill.name}.'
          : 'Paid through ${bill.name}, which is not a monthly bill.',
    ),
    Wrap(
      spacing: 8,
      children: [
        TextButton(
          onPressed: () => _editBill(bill),
          child: const Text('Edit bill'),
        ),
        TextButton(
          onPressed: () => _stopUsing(bill),
          child: const Text('Stop using this bill'),
        ),
      ],
    ),
  ];

  /// Adds a monthly bill with the debt, or links one there is.
  List<Widget> _newBill() {
    final used = {
      for (final debt in widget.presenters.debts.state.debts ?? const <Debt>[])
        if (debt.id != widget.debt?.id) debt.billId,
    };
    final available = [
      for (final bill in _bills ?? const <Bill>[])
        if (bill.repeat == BillRepeat.monthly &&
            !bill.ended &&
            !used.contains(bill.id))
          bill,
    ];
    return [
      const SizedBox(height: 8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Remind me to pay this monthly'),
        subtitle: const Text('Adds a monthly bill that lowers what you owe'),
        value: _remind,
        onChanged: (value) => setState(() => _remindChoice = value),
      ),
      if (_remind) ...[
        const SizedBox(height: 8),
        FormField<DateTime>(
          initialValue: _dueDate,
          validator: (date) => date == null ? 'Choose a due date' : null,
          builder: (field) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickDueDate(field),
                icon: const Icon(AppIcons.calendarBlank, size: 18),
                label: Text(switch (_dueDate) {
                  final date? => 'Due ${dayLabel(date)}',
                  null => 'Choose the next due date',
                }),
              ),
              if (field.errorText case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        CategoryField(
          presenters: widget.presenters,
          type: EntryType.expense,
          selected: _billCategory,
          onChanged: (value) => _categoryId = value,
          validator: DebtInputRules.categoryId,
        ),
        _remindersOff(),
      ],
      if (available.isNotEmpty)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => _pickBill(available),
            child: const Text('Use a bill I already have'),
          ),
        ),
    ];
  }

  /// Without reminders the bill would never remind anyone.
  Widget _remindersOff() {
    final reminders = widget.presenters.reminders;
    return PresenterBuilder(
      presenter: reminders,
      builder: (context, state) {
        final settings = state.settings;
        if (settings == null || (settings.enabled && !state.blocked)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bill reminders are off, so you will only see this bill in '
                'the app.',
              ),
              TextButton(
                onPressed: () {
                  reminders.checkPermission();
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => RemindersScreen(presenter: reminders),
                    ),
                  );
                },
                child: const Text('Turn on reminders'),
              ),
            ],
          ),
        );
      },
    );
  }
}
