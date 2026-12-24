import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/savings/presenter/savings_presenter.dart';
import '../widgets/empty_state.dart';
import '../widgets/goal_progress.dart';
import 'goal_editor.dart';
import 'goal_screen.dart';

/// Every savings goal, opened from the Overview.
class SavingsScreen extends StatelessWidget {
  final AppPresenters presenters;
  const SavingsScreen({super.key, required this.presenters});

  SavingsPresenter get _presenter => presenters.savings;

  void _open(BuildContext context, SavingsGoal goal) {
    _presenter.openGoal(goal.id);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GoalScreen(presenters: presenters),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Savings goals')),
      floatingActionButton: state.goals == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showGoalEditor(context, presenters),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add goal'),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _presenter.reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Leaves room for the add button below the last row.
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
            children: _content(context, state),
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, SavingsState state) => [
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
    if (state.goals case final goals?) ...[
      if (goals.isEmpty)
        const EmptyState(
          icon: Icons.savings_rounded,
          title: 'No savings goals yet',
          message:
              'Set a target and add money as you save. '
              'It is kept separate from your spending.',
        ),
      for (final goal in goals)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(context, goal),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GoalProgress(
                      goal: goal,
                      currency: presenters.auth.state.account?.currency ?? '',
                      today: _presenter.today,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ] else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];
}
