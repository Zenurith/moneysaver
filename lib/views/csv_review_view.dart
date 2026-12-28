import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../features/csv_import/model/import_review.dart';
import '../features/csv_import/presenter/csv_import_presenter.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/status_line.dart';
import 'csv_columns_view.dart';
import 'csv_import_screen.dart';

enum _List { fresh, duplicates, problems }

/// What an import adds, before it is saved.
class CsvReviewView extends StatefulWidget {
  final CsvImportPresenter presenter;
  final ImportReview review;
  final String currency;
  const CsvReviewView({
    super.key,
    required this.presenter,
    required this.review,
    required this.currency,
  });

  @override
  State<CsvReviewView> createState() => _CsvReviewViewState();
}

class _CsvReviewViewState extends State<CsvReviewView> {
  late var _list = _review.fresh.isNotEmpty
      ? _List.fresh
      : _review.duplicates.isNotEmpty
      ? _List.duplicates
      : _List.problems;

  CsvImportPresenter get _presenter => widget.presenter;
  ImportReview get _review => widget.review;
  String _money(int amount) => money(amount, widget.currency);

  Future<void> _chooseCategory(int index) async {
    final row = _review.rows[index];
    final others = _review.sameNote(index).length - 1;
    var all = others > 0;
    final id = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SimpleDialog(
          title: Text(
            row.note.isEmpty ? 'Choose a category' : row.note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          children: [
            if (others > 0)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(
                  others == 1
                      ? 'Also for the other row with this note'
                      : 'Also for the other $others rows with this note',
                ),
                value: all,
                onChanged: (value) => setState(() => all = value),
              ),
            for (final category in _review.ofType(row.type))
              SimpleDialogOption(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                onPressed: () => Navigator.pop(context, category.id),
                child: Text(category.name),
              ),
          ],
        ),
      ),
    );
    if (id != null) _presenter.setRowCategory(index, id, withSameNote: all);
  }

  @override
  Widget build(BuildContext context) {
    final state = _presenter.state;
    final padding = pagePadding(context);
    final indexes = switch (_list) {
      _List.fresh => _review.fresh,
      _List.duplicates => _review.duplicates.toList(),
      _List.problems => _review.problems,
    };
    final count = _review.included.length;
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: padding,
                sliver: SliverList.list(children: _choices(context)),
              ),
              SliverPadding(
                padding: padding.copyWith(top: 0),
                // Built row by row, because there can be thousands.
                sliver: SliverList.builder(
                  itemCount: indexes.length,
                  itemBuilder: (context, position) {
                    final index = indexes[position];
                    final row = _review.rows[index];
                    return CsvRowTile(
                      key: ValueKey(index),
                      row: row,
                      currency: widget.currency,
                      category: _review.categoryLabel(index) ?? 'No category',
                      included: _review.included.contains(index),
                      onToggle: () => _presenter.toggle(index),
                      onTap: () => _chooseCategory(index),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(padding.left, 8, padding.right, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.error ?? (count == 0 ? null : _review.invalid)
                  case final message?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: TextStyle(
                        color: state.error == null
                            ? context.colors.mutedInk
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              FilledButton(
                onPressed: state.busy || _review.invalid != null
                    ? null
                    : _presenter.import,
                child: Text(
                  state.saving
                      ? 'One moment…'
                      : count == 0
                      ? 'Nothing to import'
                      : 'Import ${transactionCount(count)}',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _choices(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleLarge;
    final muted = TextStyle(color: context.colors.mutedInk);
    final income = _review.total(EntryType.income);
    final spending = _review.total(EntryType.expense);
    final without = _review.withoutCategory;
    return [
      Text(
        [
          if (spending > 0) '${_money(spending)} spending',
          if (income > 0) '${_money(income)} income',
          if (_review.included.isEmpty) 'Nothing to import',
        ].join(' and '),
        style: titles,
      ),
      const SizedBox(height: 8),
      StatusLine(
        icon: AppIcons.info,
        color: context.colors.mutedInk,
        text:
            'Switch off money moved between your own accounts and card '
            'payments, because they are not real spending.',
      ),
      if (_review.named.isNotEmpty || without.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Categories', style: titles),
        for (final MapEntry(key: name, value: choice)
            in _review.named.entries) ...[
          const SizedBox(height: 16),
          _named(name, choice),
        ],
        for (final type in EntryType.values)
          if (without.contains(type)) ...[
            const SizedBox(height: 16),
            _fallback(type),
          ],
      ],
      if (_review.accounts.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Money account', style: titles),
        const SizedBox(height: 16),
        DropdownButtonFormField<String?>(
          key: const ValueKey('import account'),
          isExpanded: true,
          initialValue: _review.accountId,
          decoration: const InputDecoration(labelText: 'Belongs to'),
          items: [
            const DropdownMenuItem(child: Text('No account')),
            for (final account in _review.accounts)
              DropdownMenuItem(
                value: account.id,
                child: Text(account.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _presenter.setMoneyAccount,
        ),
        if (_review.namesAccounts)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Use the accounts in the file'),
            subtitle: _review.unknownAccounts.isEmpty
                ? null
                : Text('You have no ${_review.unknownAccounts.join(', ')}'),
            value: _review.fileAccounts,
            onChanged: _presenter.setFileAccounts,
          ),
        const SizedBox(height: 8),
        if (_review.balances.isEmpty)
          Text('Your account balances stay the same.', style: muted)
        else
          for (final (account, balance) in _review.balances)
            Text(
              '${account.name} goes from ${_money(account.balance)} to '
              '${_money(balance)}.',
            ),
      ],
      const SizedBox(height: 24),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (list, label, count) in [
            (_List.fresh, 'Ready', _review.fresh.length),
            (_List.duplicates, 'Already in the app', _review.duplicates.length),
            (_List.problems, 'With a problem', _review.problems.length),
          ])
            if (count > 0)
              ChoicePill(
                label: '$label ($count)',
                selected: _list == list,
                onTap: () => setState(() => _list = list),
              ),
        ],
      ),
      const SizedBox(height: 8),
      Text(switch (_list) {
        _List.fresh => 'Tap a row to change its category.',
        _List.duplicates =>
          'These have the same date, amount and note as a transaction you '
              'have. Tick one to import it anyway.',
        _List.problems =>
          'These are left out. You can fix them in the file, or add them '
              'yourself.',
      }, style: muted),
    ];
  }

  Widget _named(FileCategory name, CategoryChoice choice) {
    // The name of a new category is kept while another one is chosen.
    final original = _review.rows
        .firstWhere(
          (row) =>
              row.problem == null &&
              row.type == name.type &&
              row.category.toLowerCase() == name.key,
        )
        .category;
    final CategoryChoice added = (
      id: null,
      newName: ImportReview.newCategoryName(original),
    );
    return DropdownButtonFormField<CategoryChoice>(
      key: ValueKey('category ${name.type.name} ${name.key}'),
      isExpanded: true,
      initialValue: choice,
      decoration: InputDecoration(
        labelText:
            '“$original” in the file'
            '${name.type == EntryType.income ? ' (income)' : ''}',
      ),
      items: [
        DropdownMenuItem(
          value: added,
          child: Text(
            'Add new: ${added.newName}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
        for (final category in _review.ofType(name.type))
          DropdownMenuItem(
            value: (id: category.id, newName: null),
            child: Text(category.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (choice) => _presenter.setNamed(name, choice!),
    );
  }

  Widget _fallback(EntryType type) => DropdownButtonFormField<String>(
    key: ValueKey('fallback ${type.name}'),
    isExpanded: true,
    initialValue: _review.fallback[type],
    decoration: InputDecoration(
      labelText: type == EntryType.income
          ? 'Income without a category'
          : 'Spending without a category',
    ),
    items: [
      for (final category in _review.ofType(type))
        DropdownMenuItem(
          value: category.id,
          child: Text(category.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (id) => _presenter.setFallback(type, id!),
  );
}
