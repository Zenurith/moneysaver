import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/wishlist/model/wish.dart';
import '../models/finance.dart';
import '../widgets/date_choice.dart';
import 'category_field.dart';
import 'money_account_field.dart';

/// Asks for the price paid, category and date, then marks [wish] as bought.
Future<void> showWishPurchaseEditor(
  BuildContext context,
  AppPresenters presenters,
  Wish wish,
) async {
  presenters.wishlist.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => WishPurchaseEditor(presenters: presenters, wish: wish),
  );
}

class WishPurchaseEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Wish wish;
  const WishPurchaseEditor({
    super.key,
    required this.presenters,
    required this.wish,
  });

  @override
  State<WishPurchaseEditor> createState() => _WishPurchaseEditorState();
}

class _WishPurchaseEditorState extends State<WishPurchaseEditor> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: amountInput(widget.wish.price),
  );
  late var _date = widget.presenters.wishlist.today;
  String? _categoryId;
  bool _deleteGoal = true;
  late var _moneyAccountId = suggestedAccount(widget.presenters);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  SavingsGoal? get _goal =>
      widget.presenters.savings.state.goalFor(widget.wish.id);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: widget.presenters.wishlist.today,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _buy() async {
    if (!_form.currentState!.validate()) return;
    final bought = await widget.presenters.wishlist.buy(
      widget.wish,
      // Empty when there are no categories, which the presenter refuses.
      categoryId: _categoryId ?? '',
      amount: minorUnits(_amount.text)!,
      boughtOn: _date,
      moneyAccountId: _moneyAccountId,
      deleteGoal: _deleteGoal && _goal != null,
    );
    if (bought && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.wishlist,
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
              'Buy ${widget.wish.name}',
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
              // The budget note depends on the amount.
              onChanged: (_) => setState(() {}),
              validator: WishInputRules.price,
            ),
            const SizedBox(height: 16),
            CategoryField(
              presenters: widget.presenters,
              type: EntryType.expense,
              selected: _categoryId,
              onChanged: (value) => setState(() => _categoryId = value),
              validator: WishInputRules.categoryId,
            ),
            _budgetNote(),
            MoneyAccountField(
              presenters: widget.presenters,
              selected: _moneyAccountId,
              onChanged: (id) => setState(() => _moneyAccountId = id),
            ),
            const SizedBox(height: 16),
            DateChoice(
              date: _date,
              today: widget.presenters.wishlist.today,
              onChanged: (date) => setState(() => _date = date),
              onPickOther: _pickDate,
            ),
            _goalSwitch(),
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
              onPressed: state.saving ? null : _buy,
              child: Text(state.saving ? 'One moment…' : 'Confirm purchase'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _goalSwitch() => PresenterBuilder(
    presenter: widget.presenters.savings,
    builder: (context, _) {
      final goal = _goal;
      if (goal == null) return const SizedBox.shrink();
      final currency = widget.presenters.auth.state.account?.currency ?? '';
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Delete its savings goal'),
          subtitle: Text(
            'You saved ${money(goal.saved, currency)} in it. Turn this off to '
            'keep it as an ordinary goal.',
          ),
          value: _deleteGoal,
          onChanged: (value) => setState(() => _deleteGoal = value),
        ),
      );
    },
  );

  /// Warns when the purchase would break this month's budget for the category.
  Widget _budgetNote() => PresenterBuilder(
    presenter: widget.presenters.monthMoney,
    builder: (context, state) {
      final amount = minorUnits(_amount.text), categoryId = _categoryId;
      final today = widget.presenters.wishlist.today;
      if (amount == null ||
          categoryId == null ||
          periodOf(_date) != periodOf(today)) {
        return const SizedBox.shrink();
      }
      final over = state.money?.overBudget(categoryId, amount) ?? 0;
      if (over == 0) return const SizedBox.shrink();
      final name = widget.presenters.categories.state.categories
          .where((category) => category.id == categoryId)
          .firstOrNull
          ?.name;
      final currency = widget.presenters.auth.state.account?.currency ?? '';
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(AppIcons.warning, size: 20, color: context.colors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This would put you ${money(over, currency)} over your '
                  '${name ?? 'category'} budget this month.',
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
