import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/bills/model/bill.dart';
import '../features/bills/presenter/bill_presenter.dart';
import '../features/categories/model/category.dart';
import '../models/finance.dart';
import '../widgets/category_badge.dart';
import '../widgets/empty_state.dart';
import '../widgets/ruled_card.dart';
import '../widgets/updated_line.dart';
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
        floatingActionButton: state.bills == null || state.fromCopy
            ? null
            : FloatingActionButton.extended(
                onPressed: () => showBillEditor(context, presenters),
                icon: const Icon(AppIcons.plus),
                label: const Text('Add bill'),
              ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _presenter.reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Leaves room for the add button below the last row.
              padding: pagePadding(context, bottom: 96),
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
      if (state.updatedAt case final at? when state.stale)
        UpdatedLine(at: at, today: _presenter.today),
      if (bills == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (bills.isEmpty)
        const EmptyState(
          icon: AppIcons.receiptFill,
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
            style: TextStyle(color: context.colors.mutedInk),
          ),
        for (final (status, title) in const [
          (BillStatus.overdue, 'Overdue'),
          (BillStatus.dueSoon, 'Next 7 days'),
          (BillStatus.later, 'Later'),
          (BillStatus.paid, 'Paid'),
          (BillStatus.ended, 'Ended'),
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
      RuledCard(
        children: [
          for (final bill in bills)
            ListTile(
              leading: CategoryBadge(categories[bill.categoryId]),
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
              trailing: const Icon(AppIcons.caretRight),
              onTap: () => _open(context, bill),
            ),
        ],
      ),
    ],
  ];
}
