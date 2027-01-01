import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/presentation/presenter.dart';
import '../core/view/app_icons.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/savings/model/savings_repository.dart';
import '../features/savings/presenter/savings_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/goal_progress.dart';
import '../widgets/ruled_card.dart';
import '../widgets/show_problem.dart';
import '../widgets/updated_line.dart';
import 'goal_editor.dart';
import 'celebration_screen.dart';
import 'savings_entry_editor.dart';

/// The goal opened in the presenter, with its history.
class GoalScreen extends StatefulWidget {
  final AppPresenters presenters;
  const GoalScreen({super.key, required this.presenters});

  @override
  State<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends State<GoalScreen> {
  late final StreamSubscription<PresentationEffect> _effects;

  AppPresenters get presenters => widget.presenters;
  SavingsPresenter get _presenter => presenters.savings;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  @override
  void initState() {
    super.initState();
    _effects = _presenter.effects.listen((effect) {
      if (effect is GoalReached) unawaited(_celebrate(effect));
    });
  }

  @override
  void dispose() {
    _effects.cancel();
    super.dispose();
  }

  Future<void> _celebrate(GoalReached goal) async {
    // The sheet for adding money closes first.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await showCelebration(
      context,
      title: 'Goal reached',
      amount: money(goal.saved, _currency),
      caption: 'saved for ${goal.name}',
    );
  }

  Future<void> _edit(BuildContext context, SavingsGoal goal) async {
    final deleted = await showGoalEditor(context, presenters, goal);
    if (deleted && context.mounted) Navigator.pop(context);
  }

  Future<void> _deleteEntry(BuildContext context, SavingsEntry entry) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this entry?',
      message: 'The amount saved will change to match.',
    );
    if (!confirmed) return;
    final deleted = await _presenter.deleteEntry(entry.id);
    final error = _presenter.state.error;
    if (!deleted && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) {
      final goal = state.openGoal;
      return Scaffold(
        appBar: AppBar(
          title: Text(goal?.name ?? 'Savings goal'),
          actions: [
            if (goal != null && !state.fromCopy)
              IconButton(
                tooltip: 'Edit goal',
                onPressed: () => _edit(context, goal),
                icon: const Icon(AppIcons.pencilSimple),
              ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _presenter.reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pagePadding(context),
              children: goal == null
                  ? const [Text('This goal no longer exists.')]
                  : _content(context, state, goal),
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _content(
    BuildContext context,
    SavingsState state,
    SavingsGoal goal,
  ) => [
    if (state.updatedAt case final at? when state.stale)
      UpdatedLine(at: at, today: _presenter.today),
    Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: GoalProgress(
          goal: goal,
          currency: _currency,
          today: _presenter.today,
        ),
      ),
    ),
    if (!state.fromCopy) ...[
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () =>
            showSavingsEntryEditor(context, presenters, SavingsType.deposit),
        icon: const Icon(AppIcons.plus),
        label: const Text('Add money'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: goal.saved == 0
            ? null
            : () => showSavingsEntryEditor(
                context,
                presenters,
                SavingsType.withdrawal,
              ),
        icon: const Icon(AppIcons.minus),
        label: const Text('Take money out'),
      ),
    ],
    const SizedBox(height: 24),
    Text('History', style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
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
    if (state.entries case final entries?) ...[
      if (entries.isEmpty)
        const Text('Nothing added yet.')
      else
        RuledCard(
          children: [
            for (final entry in entries)
              ListTile(
                title: Text(
                  '${entry.type == SavingsType.deposit ? '+' : '-'}'
                  '${money(entry.amount, _currency)}',
                ),
                subtitle: Text(dayLabel(entry.date)),
                trailing: IconButton(
                  tooltip: 'Delete entry',
                  onPressed: state.saving
                      ? null
                      : () => _deleteEntry(context, entry),
                  icon: const Icon(AppIcons.trash),
                ),
              ),
          ],
        ),
      if (entries.length == SavingsRepository.maxEntries)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Showing the latest ${SavingsRepository.maxEntries}.'),
        ),
    ] else if (state.loading)
      const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
  ];
}
