import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/category_style.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/bills/presenter/bill_presenter.dart';
import '../features/categories/model/category.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import 'bill_editor.dart';
import 'bill_screen.dart';

/// Every bill grouped by when it is due, opened from the Overview.
class BillsScreen extends StatelessWidget {
  final AppPresenters presenters;
  const BillsScreen({super.key, required this.presenters});

  BillPresenter get _presenter => presenters.bills;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  void _open(BuildContext context, Bill bill) {
    _presenter.openBill(bill.id);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BillScreen(presenters: presenters),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.categories,
    builder: (context, categories) => PresenterBuilder(
      presenter: _presenter,
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Bills')),
        floatingActionButton: state.bills == null
            ? null
            : FloatingActionButton.extended(
                onPressed: () => showBillEditor(context, presenters),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add bill'),
              ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _presenter.reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Leaves room for the add button below the last row.
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
              children: _content(context, state, {
                for (final category in categories.categories)
                  category.id: category,
              }),
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(
    BuildContext context,
    BillState state,
    Map<String, Category> categories,
  ) {
    final bills = state.bills;
    final commitment = monthlyCommitment(bills ?? const []);
    return [
      if (state.loadError case final error?)
        Row(
          children: [
            Expanded(child: Text(error)),
            TextButton(
              onPressed: _presenter.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      if (bills == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (bills.isEmpty)
        const EmptyState(
          icon: Icons.receipt_long_rounded,
          title: 'No bills yet',
          message:
              'Add regular payments like rent, phone or subscriptions '
              'to see what is due.',
        )
      else ...[
        if (commitment > 0)
          Text(
            'Repeating bills come to about ${money(commitment, _currency)} '
            'a month.',
            style: const TextStyle(color: mutedInk),
          ),
        for (final (status, title) in const [
          (BillStatus.overdue, 'Overdue'),
          (BillStatus.dueSoon, 'Next 7 days'),
          (BillStatus.later, 'Later'),
          (BillStatus.paid, 'Paid'),
        ])
          ..._section(context, title, [
            for (final bill in bills)
              if (bill.status(_presenter.today) == status) bill,
          ], categories),
      ],
    ];
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<Bill> bills,
    Map<String, Category> categories,
  ) => [
    if (bills.isNotEmpty) ...[
      const SizedBox(height: 24),
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final bill in bills)
              ListTile(
                leading: Icon(
                  categoryIcon(categories[bill.categoryId]?.icon ?? ''),
                  color: categoryColor(
                    categories[bill.categoryId]?.color ?? '',
                  ),
                ),
                title: Text(
                  bill.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  [
                    money(bill.amount, _currency),
                    if (bill.dueDate case final date?) dayLabel(date),
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(context, bill),
              ),
          ],
        ),
      ),
    ],
  ];
}
