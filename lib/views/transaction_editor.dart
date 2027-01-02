import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/scan/model/scan.dart';
import '../features/transactions/model/transaction.dart';
import '../features/transactions/model/typed_transaction.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/date_choice.dart';
import 'category_field.dart';
import 'deleted_transactions_screen.dart';
import 'money_account_field.dart';
import 'scan_field.dart';

/// Opens the editor.
Future<void> showTransactionEditor(
  BuildContext context,
  AppPresenters presenters, [
  Transaction? transaction,
]) async {
  presenters.transactions.beginEditing();
  presenters.scan.begin();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        TransactionEditor(presenters: presenters, transaction: transaction),
  );
}

/// Bottom sheet for adding a transaction, or editing and deleting
/// [transaction]. Closes with a message once the change is saved.
class TransactionEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Transaction? transaction;
  const TransactionEditor({
    super.key,
    required this.presenters,
    this.transaction,
  });

  @override
  State<TransactionEditor> createState() => _TransactionEditorState();
}

enum _Field { type, amount, category, account, date, note }

class _TransactionEditorState extends State<TransactionEditor> {
  final _form = GlobalKey<FormState>();
  final _typed = TextEditingController();
  late final _typedFocus = FocusNode()..addListener(() => setState(() {}));
  var _read = const TypedTransaction();

  /// What the last picture said. The typed text goes before it.
  Scan? _scan;

  /// The amount chosen from those of [_scan]. The next scan replaces it.
  int? _scanAmount;

  /// Whether the amount is already recorded on that day, for a scan.
  bool? _recorded;
  int _checks = 0;

  /// What the user chose themselves, which the typed text and a scan never
  /// change.
  final _byHand = <_Field>{};

  /// Counts the categories chosen for the user, to rebuild the choice.
  int _categoryReads = 0;
  late final _amount = TextEditingController(
    text: switch (widget.transaction) {
      final transaction? => amountInput(transaction.amount),
      null => '',
    },
  );
  late final _note = TextEditingController(text: widget.transaction?.note);
  late var _type = widget.transaction?.type ?? EntryType.expense;
  late var _categoryId = widget.transaction?.categoryId;
  late var _date =
      widget.transaction?.date ?? widget.presenters.transactions.today;

  /// An older transaction without an account stays that way.
  late var _moneyAccountId = switch (widget.transaction) {
    final transaction? => transaction.moneyAccountId,
    null => suggestedAccount(widget.presenters),
  };

  @override
  void dispose() {
    _typed.dispose();
    _typedFocus.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String get _currency =>
      widget.presenters.auth.state.account?.currency ?? 'MYR';

  /// Fills in what the typed text says, and then what the picture says. The
  /// rest goes back to how it started.
  void _readTyped() {
    final presenters = widget.presenters;
    final scan = _scan;
    final scanned = scan == null || scan.isForeignTo(_currency)
        ? null
        : scan.amount;
    // A category chosen by hand also settles the type.
    final typeChosen =
        _byHand.contains(_Field.type) || _byHand.contains(_Field.category);
    final read = readTransaction(
      _typed.text,
      today: presenters.transactions.today,
      categories: presenters.categories.state.categories,
      accounts: presenters.moneyAccounts.state.choices,
      recent: presenters.recentChoices.state.transactions,
      currency: _currency,
      type: typeChosen ? _type : null,
    );
    void fill(_Field field, VoidCallback change) {
      if (!_byHand.contains(field)) change();
    }

    setState(() {
      _read = read;
      _type = read.type;
      fill(_Field.category, () {
        final categoryId =
            read.categoryId ??
            (scan == null || scan.kind != ScanKind.spending
                ? null
                : suggestCategory(
                    scan.note,
                    type: read.type,
                    categories: presenters.categories.state.categories,
                    recent: presenters.recentChoices.state.transactions,
                  ));
        if (_categoryId != categoryId) _categoryReads++;
        _categoryId = categoryId;
      });
      fill(
        _Field.amount,
        () => _amount.text = switch (_scanAmount ?? read.amount ?? scanned) {
          final amount? => amountInput(amount),
          null => '',
        },
      );
      fill(
        _Field.account,
        () => _moneyAccountId =
            read.moneyAccountId ??
            (scan == null
                ? null
                : accountOf(scan, presenters.moneyAccounts.state.choices)) ??
            suggestedAccount(presenters),
      );
      fill(
        _Field.date,
        () => _date = read.date ?? scan?.date ?? presenters.transactions.today,
      );
      fill(
        _Field.note,
        () => _note.text = read.note.isEmpty ? scan?.note ?? '' : read.note,
      );
    });
    _checkRecorded();
  }

  void _useScan(Scan scan) {
    if (!mounted) return;
    // Closes the keyboard, so the result can be checked.
    FocusManager.instance.primaryFocus?.unfocus();
    _scan = scan;
    _scanAmount = null;
    _readTyped();
  }

  void _chooseAmount(int amount) {
    setState(() {
      _amount.text = amountInput(amount);
      _scanAmount = amount;
      _byHand.remove(_Field.amount);
    });
    _checkRecorded();
  }

  /// The same payment is easily scanned twice.
  Future<void> _checkRecorded() async {
    if (_scan?.kind != ScanKind.spending) return;
    final check = ++_checks;
    final amount = minorUnits(_amount.text);
    final recorded = amount == null || _type != EntryType.expense
        ? null
        : await widget.presenters.scan.isRecorded(amount, _date);
    if (check == _checks && mounted) setState(() => _recorded = recorded);
  }

  /// What the typed text leaves for the user to fill in.
  String? get _missing {
    if (_typed.text.trim().isEmpty) return null;
    if (_amount.text.isEmpty) {
      return _read.severalAmounts
          ? 'More than one amount found. Enter the right one below.'
          : _read.foreignAmount
          ? 'This amount is in another currency. Enter the amount in '
                '$_currency below.'
          : _typedFocus.hasFocus
          ? null
          : 'No amount found. Enter it below.';
    }
    return _categoryId == null ? 'Choose a category below.' : null;
  }

  void _chooseType(EntryType type) {
    setState(() {
      _type = type;
      _categoryId = null;
      _byHand
        ..add(_Field.type)
        ..remove(_Field.category);
    });
    if (widget.transaction == null) _readTyped();
  }

  void _chooseDate(DateTime date) {
    setState(() {
      _date = date;
      _byHand.add(_Field.date);
    });
    _checkRecorded();
  }

  Future<void> _pickDate() async {
    final today = widget.presenters.transactions.today;
    final first = DateTime(2000), last = DateTime(today.year + 1, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(first) ? _date : first,
      lastDate: _date.isAfter(last) ? _date : last,
    );
    if (picked != null && mounted) _chooseDate(picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.transactions.save(
      TransactionDraft(
        type: _type,
        categoryId: _categoryId!,
        amount: minorUnits(_amount.text)!,
        date: _date,
        note: _note.text,
        moneyAccountId: _moneyAccountId,
      ),
      id: widget.transaction?.id,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  Future<void> _delete(Transaction transaction) async {
    final messenger = ScaffoldMessenger.of(context);
    final presenters = widget.presenters;
    if (presenters.waiting.keeps(transaction.id)) {
      // Nothing keeps a copy of it, so there is no Undo.
      if (!await confirmDelete(context, 'Delete this transaction?')) return;
      final deleted = await presenters.transactions.delete(transaction.id);
      if (deleted && mounted) Navigator.pop(context);
      return;
    }
    if (!await presenters.transactions.delete(transaction.id)) return;
    if (mounted) Navigator.pop(context);
    showTransactionDeleted(
      messenger,
      presenters.deletedTransactions,
      transaction.id,
    );
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.transactions,
    builder: (context, state) {
      final transaction = widget.transaction;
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
                transaction == null ? 'New transaction' : 'Edit transaction',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              if (transaction == null) ...[
                TextFormField(
                  key: const ValueKey('typed'),
                  controller: _typed,
                  focusNode: _typedFocus,
                  autofocus: true,
                  // It would "correct" names and mixed languages.
                  autocorrect: false,
                  textCapitalization: TextCapitalization.sentences,
                  // Closes the keyboard, so the result can be checked.
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Type it in one line',
                    helper: Semantics(
                      liveRegion: _missing != null,
                      child: Text(
                        _missing ?? 'Like "lunch 12.50 yesterday"',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  onChanged: (_) => _readTyped(),
                ),
                const SizedBox(height: 12),
                ScanField(
                  presenters: widget.presenters,
                  scan: _scan,
                  amount: minorUnits(_amount.text),
                  recorded: _recorded,
                  noteByHand: _byHand.contains(_Field.note),
                  onScanned: _useScan,
                  onAmountChosen: _chooseAmount,
                ),
                const SizedBox(height: 16),
              ],
              SegmentedButton<EntryType>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: EntryType.expense,
                    label: Text('Expense'),
                  ),
                  ButtonSegment(value: EntryType.income, label: Text('Income')),
                ],
                selected: {_type},
                onSelectionChanged: (value) => _chooseType(value.single),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('amount'),
                controller: _amount,
                onChanged: (_) {
                  setState(() => _byHand.add(_Field.amount));
                  _checkRecorded();
                },
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  suffixText:
                      widget.presenters.auth.state.account?.currency ?? '',
                ),
                validator: TransactionInputRules.amount,
              ),
              const SizedBox(height: 16),
              CategoryField(
                key: ValueKey(_categoryReads),
                presenters: widget.presenters,
                type: _type,
                selected: _categoryId,
                onChanged: (value) => setState(() {
                  _categoryId = value;
                  _byHand.add(_Field.category);
                }),
                validator: TransactionInputRules.categoryId,
              ),
              MoneyAccountField(
                presenters: widget.presenters,
                selected: _moneyAccountId,
                onChanged: (id) => setState(() {
                  _moneyAccountId = id;
                  _byHand.add(_Field.account);
                }),
              ),
              const SizedBox(height: 16),
              DateChoice(
                date: _date,
                today: widget.presenters.transactions.today,
                onChanged: _chooseDate,
                onPickOther: _pickDate,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('note'),
                controller: _note,
                onChanged: (_) => _byHand.add(_Field.note),
                // A receipt has a line for each product.
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                validator: TransactionInputRules.note,
              ),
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
                onPressed: state.saving ? null : _save,
                child: Text(state.saving ? 'One moment…' : 'Save'),
              ),
              if (transaction != null)
                TextButton(
                  onPressed: state.saving ? null : () => _delete(transaction),
                  style: TextButton.styleFrom(foregroundColor: error),
                  child: const Text('Delete transaction'),
                ),
            ],
          ),
        ),
      );
    },
  );
}
