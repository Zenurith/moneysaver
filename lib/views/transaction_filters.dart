import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../features/categories/model/category.dart';
import '../features/money_accounts/model/money_account.dart';
import '../features/transactions/model/transaction.dart';
import '../features/transactions/presenter/transaction_presenter.dart';
import '../models/finance.dart';
import '../widgets/month_picker.dart';

/// Month, search, type, category and money account controls above the transaction list.
class TransactionFilters extends StatefulWidget {
  final TransactionPresenter presenter;
  final List<Category> categories;

  /// The account control is left out while this is empty.
  final List<MoneyAccount> accounts;
  const TransactionFilters({
    super.key,
    required this.presenter,
    required this.categories,
    required this.accounts,
  });

  @override
  State<TransactionFilters> createState() => _TransactionFiltersState();
}

class _TransactionFiltersState extends State<TransactionFilters> {
  late final _search = TextEditingController(text: _filter.query);
  Timer? _typing;

  TransactionFilter get _filter => widget.presenter.state.filter;

  @override
  void didUpdateWidget(TransactionFilters oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The filter can also be changed from the Overview tab.
    final typing = _typing?.isActive ?? false;
    if (!typing && _search.text.trim() != _filter.query) {
      _search.text = _filter.query;
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _apply(TransactionFilter filter) => widget.presenter.setFilter(filter);

  void _searchNow() {
    _typing?.cancel();
    final query = _search.text.trim();
    if (query != _filter.query) _apply(_filter.copyWith(query: query));
  }

  void _setType(EntryType? type) {
    final category = _filter.categoryId;
    final fits =
        type == null ||
        widget.categories.any((c) => c.id == category && c.type == type);
    _apply(
      _filter.copyWith(
        type: () => type,
        categoryId: () => fits ? category : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter;
    final choices = [
      for (final category in widget.categories)
        if (filter.type == null || category.type == filter.type) category,
    ];
    final selected = choices.any((c) => c.id == filter.categoryId)
        ? filter.categoryId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _month(filter.month),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Search notes',
            prefixIcon: Icon(AppIcons.magnifyingGlass),
          ),
          onChanged: (_) {
            _typing?.cancel();
            _typing = Timer(const Duration(milliseconds: 400), _searchNow);
          },
          onSubmitted: (_) => _searchNow(),
        ),
        const SizedBox(height: 12),
        SegmentedButton<EntryType?>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: null, label: Text('All')),
            ButtonSegment(value: EntryType.expense, label: Text('Expenses')),
            ButtonSegment(value: EntryType.income, label: Text('Income')),
          ],
          selected: {filter.type},
          onSelectionChanged: (value) => _setType(value.single),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          key: ValueKey('$selected ${choices.map((c) => c.id).join()}'),
          isExpanded: true,
          initialValue: selected,
          decoration: const InputDecoration(labelText: 'Category'),
          items: [
            const DropdownMenuItem(value: null, child: Text('All categories')),
            for (final category in choices)
              DropdownMenuItem(
                value: category.id,
                child: Text(
                  // Both types can have a category with the same name.
                  filter.type == null && category.type == EntryType.income
                      ? '${category.name} (income)'
                      : category.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) =>
              _apply(_filter.copyWith(categoryId: () => value)),
        ),
        if (widget.accounts.isNotEmpty) ...[
          const SizedBox(height: 12),
          _account(filter.moneyAccountId),
        ],
      ],
    );
  }

  Widget _account(String? id) {
    final accounts = widget.accounts;
    final selected = accounts.any((a) => a.id == id) ? id : null;
    return DropdownButtonFormField<String?>(
      key: ValueKey('account $selected ${accounts.map((a) => a.id).join()}'),
      isExpanded: true,
      initialValue: selected,
      decoration: const InputDecoration(labelText: 'Account'),
      items: [
        const DropdownMenuItem(value: null, child: Text('All accounts')),
        for (final account in accounts)
          DropdownMenuItem(
            value: account.id,
            child: Text(account.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) =>
          _apply(_filter.copyWith(moneyAccountId: () => value)),
    );
  }

  Widget _month(DateTime? month) {
    final today = widget.presenter.today;
    void show(DateTime? value) => _apply(_filter.copyWith(month: () => value));
    if (month == null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'All time',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TextButton(
            onPressed: () => show(DateTime(today.year, today.month)),
            child: const Text('By month'),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: MonthPicker(month: month, onChanged: show),
        ),
        TextButton(onPressed: () => show(null), child: const Text('All time')),
      ],
    );
  }
}
