import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../features/csv_import/model/csv_values.dart';
import '../features/csv_import/model/import_file.dart';
import '../features/csv_import/presenter/csv_import_presenter.dart';
import '../models/finance.dart';
import '../widgets/ruled_card.dart';
import 'csv_import_screen.dart';

/// Which column of the file is what, with the first rows as they are read.
class CsvColumnsView extends StatelessWidget {
  static const _previewed = 3;
  final CsvImportPresenter presenter;
  final ImportFile file;
  final String currency;
  const CsvColumnsView({
    super.key,
    required this.presenter,
    required this.file,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleLarge;
    final state = presenter.state;
    return ListView(
      padding: pagePadding(context),
      children: [
        Text(
          '${file.name} has ${file.body.length} '
          '${file.body.length == 1 ? 'row' : 'rows'}. Check that each column '
          'is right.',
        ),
        const SizedBox(height: 20),
        _column(CsvColumn.date, 'Date'),
        if (file.unclearDate case final date?) _dateOrder(context, date),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('One amount')),
            ButtonSegment(value: true, label: Text('In and out')),
          ],
          selected: {file.split},
          onSelectionChanged: (value) => presenter.setSplit(value.single),
        ),
        const SizedBox(height: 16),
        if (file.split) ...[
          _column(CsvColumn.moneyOut, 'Money out', optional: true),
          const SizedBox(height: 16),
          _column(CsvColumn.moneyIn, 'Money in', optional: true),
        ] else ...[
          _column(CsvColumn.amount, 'Amount'),
          const SizedBox(height: 16),
          _column(CsvColumn.type, 'Income or spending', optional: true),
          if (file.asksType) _onlyType(context),
          if (file.canSwap)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Swap income and spending'),
              subtitle: const Text(
                'For card statements that show spending without a minus',
              ),
              value: file.swapped,
              onChanged: presenter.setSwapped,
            ),
        ],
        const SizedBox(height: 16),
        _column(CsvColumn.currency, 'Currency', optional: true),
        const SizedBox(height: 16),
        _column(CsvColumn.note, 'Note', optional: true),
        const SizedBox(height: 16),
        _column(CsvColumn.category, 'Category', optional: true),
        const SizedBox(height: 16),
        _column(CsvColumn.account, 'Money account', optional: true),
        if (file.missing == null) ...[
          const SizedBox(height: 24),
          Text('How it is read', style: titles),
          const SizedBox(height: 8),
          RuledCard(
            children: [
              for (final row in file.rows.take(_previewed))
                CsvRowTile(row: row, currency: currency),
            ],
          ),
        ],
        if (state.error case final error?) CsvError(error),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: state.busy || file.missing != null
              ? null
              : presenter.review,
          child: Text(state.busy ? 'One moment…' : 'Continue'),
        ),
        if (file.missing case final missing?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              missing,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.mutedInk),
            ),
          ),
      ],
    );
  }

  Widget _column(CsvColumn column, String label, {bool optional = false}) {
    final selected = file.columns[column];
    final sample = selected == null ? '' : file.sampleOf(selected);
    return DropdownButtonFormField<int?>(
      key: ValueKey('column ${column.name}'),
      isExpanded: true,
      initialValue: selected,
      decoration: InputDecoration(
        labelText: label,
        helperText: sample.isEmpty ? null : 'For example: $sample',
      ),
      items: [
        if (optional)
          const DropdownMenuItem(child: Text('Not in this file'))
        else if (selected == null)
          const DropdownMenuItem(child: Text('Choose a column')),
        for (var i = 0; i < file.width; i++)
          DropdownMenuItem(
            value: i,
            child: Text(file.columnName(i), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (position) => presenter.setColumn(column, position),
    );
  }

  Widget _dateOrder(BuildContext context, String example) {
    String read(DateOrder order) => switch (parseDay(example, order)) {
      final date? => dayLabel(date),
      null => 'Not a date',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What day is $example?'),
          RadioGroup<DateOrder>(
            groupValue: file.order,
            onChanged: (order) => presenter.setDateOrder(order!),
            child: Column(
              children: [
                for (final order in DateOrder.values)
                  RadioListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(read(order)),
                    value: order,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _onlyType(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'No amount has a minus. Is this all spending or all income?',
        ),
        const SizedBox(height: 8),
        SegmentedButton<EntryType>(
          showSelectedIcon: false,
          emptySelectionAllowed: true,
          segments: const [
            ButtonSegment(value: EntryType.expense, label: Text('Spending')),
            ButtonSegment(value: EntryType.income, label: Text('Income')),
          ],
          selected: {?file.onlyType},
          onSelectionChanged: (value) {
            if (value.isNotEmpty) presenter.setOnlyType(value.single);
          },
        ),
      ],
    ),
  );
}

/// A row of the file as it was understood, or what is wrong with it.
class CsvRowTile extends StatelessWidget {
  final ImportRow row;
  final String currency;
  final String? category;

  /// Whether it will be imported. Null shows no box to tick.
  final bool? included;
  final VoidCallback? onToggle, onTap;
  const CsvRowTile({
    super.key,
    required this.row,
    required this.currency,
    this.category,
    this.included,
    this.onToggle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (row.problem case final problem?) {
      return ListTile(
        title: Text('Line ${row.line}: $problem'),
        subtitle: Text(row.text, maxLines: 2, overflow: TextOverflow.ellipsis),
      );
    }
    final income = row.type == EntryType.income;
    return ListTile(
      contentPadding: included == null
          ? null
          : const EdgeInsetsDirectional.only(start: 4, end: 16),
      horizontalTitleGap: included == null ? null : 4,
      leading: switch (included) {
        final included? => Checkbox(
          value: included,
          semanticLabel: 'Import',
          onChanged: (_) => onToggle?.call(),
        ),
        null => null,
      },
      title: Text(
        row.note.isEmpty ? (income ? 'Income' : 'Spending') : row.note,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          '${income ? '+' : '−'}${money(row.amount, currency)}',
          dayLabel(row.date),
          ?category,
        ].join('\n'),
      ),
      trailing: onTap == null ? null : const Icon(AppIcons.pencilSimple),
      onTap: onTap,
    );
  }
}
