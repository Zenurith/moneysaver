import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/presenter_builder.dart';
import '../features/budgets/presenter/budget_presenter.dart';
import '../features/categories/model/category.dart';
import '../models/finance.dart';
import '../widgets/budget_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/month_picker.dart';
import '../widgets/show_problem.dart';
import '../widgets/updated_line.dart';
import '../widgets/waiting_notice.dart';
import 'budget_editor.dart';

class BudgetsTab extends StatelessWidget {
  final AppPresenters presenters;
  const BudgetsTab({super.key, required this.presenters});

  BudgetPresenter get _presenter => presenters.budgets;

  Future<void> _copy(BuildContext context) async {
    final copied = await _presenter.copyPreviousMonth();
    final error = _presenter.state.error;
    if (!copied && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.categories,
    builder: (context, categories) => PresenterBuilder(
      presenter: _presenter,
      builder: (context, state) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: state.budgets == null || state.fromCopy
            ? null
            : FloatingActionButton.extended(
                heroTag: null,
                onPressed: () => showBudgetEditor(context, presenters),
                icon: const Icon(AppIcons.plus),
                label: const Text('Add budget'),
              ),
        body: RefreshIndicator(
          onRefresh: _presenter.reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Leaves room for the add button below the last row.
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
            children: [
              MonthPicker(month: state.month, onChanged: _presenter.showMonth),
              const SizedBox(height: 8),
              WaitingNotice(presenters: presenters),
              ..._content(context, state, {
                for (final category in categories.categories)
                  category.id: category,
              }),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(
    BuildContext context,
    BudgetState state,
    Map<String, Category> categories,
  ) => [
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
    if (state.budgets case final budgets?) ...[
      if (budgets.isEmpty) ...[
        EmptyState(
          icon: AppIcons.chartDonutFill,
          title: 'No budgets yet',
          message: 'Set a spending limit for ${monthLabel(state.month)}.',
        ),
        if (!state.fromCopy)
          Center(
            child: OutlinedButton(
              onPressed: state.saving ? null : () => _copy(context),
              child: Text(
                'Copy from ${monthLabel(_presenter.previousMonth)}',
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
      for (final progress in budgets)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BudgetCard(
            progress: progress,
            category: categories[progress.budget.categoryId],
            currency: presenters.auth.state.account?.currency ?? '',
            onTap: state.fromCopy
                ? null
                : () => showBudgetEditor(context, presenters, progress.budget),
          ),
        ),
    ] else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];
}
