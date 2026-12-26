import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/wishlist/model/wish.dart';
import '../models/finance.dart';
import '../widgets/category_choice.dart';
import '../widgets/date_choice.dart';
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
            _categoryField(),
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
              Icon(
                Icons.warning_amber_rounded,
                size: 20,
                color: context.colors.warning,
              ),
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

  Widget _categoryField() => PresenterBuilder(
    presenter: widget.presenters.categories,
    builder: (context, state) {
      final categories = state.ofType(EntryType.expense);
      if (categories.isEmpty) {
        if (state.loading) return const LinearProgressIndicator();
        return Row(
          children: [
            Expanded(
              child: Text(
                state.loadError ?? 'Add an expense category in Settings first.',
              ),
            ),
            if (state.loadError != null)
              TextButton(
                onPressed: widget.presenters.categories.reload,
                child: const Text('Try again'),
              ),
          ],
        );
      }
      final ids = [for (final category in categories) category.id];
      return CategoryChoice(
        // Rebuilt from scratch whenever the choices change.
        key: ValueKey('category ${ids.join()}'),
        categories: categories,
        frequent: widget.presenters.recentChoices.state.categoryIds,
        initialValue: ids.contains(_categoryId) ? _categoryId : null,
        onChanged: (value) => setState(() => _categoryId = value),
        validator: WishInputRules.categoryId,
      );
    },
  );
}
