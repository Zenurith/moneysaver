import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/savings/model/savings_goal.dart';
import '../features/wishlist/model/wish.dart';
import '../features/wishlist/presenter/wishlist_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/show_problem.dart';
import '../widgets/updated_line.dart';
import '../widgets/wish_goal.dart';
import '../widgets/wish_impact_card.dart';
import '../widgets/worth_choice.dart';
import 'goal_screen.dart';
import 'reminders_screen.dart';
import 'wish_chat_screen.dart';
import 'wish_editor.dart';
import 'wish_purchase_editor.dart';

/// One wishlist item, and the choice to buy or skip it once the wait is over.
class WishScreen extends StatelessWidget {
  final AppPresenters presenters;
  final String wishId;
  const WishScreen({super.key, required this.presenters, required this.wishId});

  WishlistPresenter get _presenter => presenters.wishlist;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  Future<void> _skip(BuildContext context, Wish wish) async {
    final title = 'Skip ${wish.name}?';
    final message =
        '${money(wish.price, _currency)} is added to the money you '
        'didn’t spend.';
    final goal = presenters.savings.state.goalFor(wish.id);
    final bool? deleteGoal;
    if (goal != null) {
      deleteGoal = await _askAboutGoal(context, title, message, goal);
    } else {
      final confirmed = await confirmDelete(
        context,
        title,
        message: message,
        action: 'Skip',
      );
      deleteGoal = confirmed ? false : null;
    }
    if (deleteGoal == null) return;
    final skipped = await _presenter.skip(wish, deleteGoal: deleteGoal);
    if (!skipped && context.mounted) await _showError(context);
  }

  /// Whether to delete the goal, or null when the user changes their mind.
  Future<bool?> _askAboutGoal(
    BuildContext context,
    String title,
    String message,
    SavingsGoal goal,
  ) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(
        '$message\n\nYou saved ${money(goal.saved, _currency)} in its savings '
        'goal. Keep the goal for something else, or delete it?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete the goal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep the goal'),
        ),
      ],
    ),
  );

  Future<void> _startGoal(BuildContext context, Wish wish) async {
    final started = await presenters.savings.saveForWish(
      wish.id,
      name: wish.name,
      price: wish.price,
    );
    if (!context.mounted) return;
    if (started) {
      _openGoal(context, wish.id);
    } else if (presenters.savings.state.error case final error?) {
      await showProblem(context, error);
    }
  }

  void _openGoal(BuildContext context, String id) {
    presenters.savings.openGoal(id);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GoalScreen(presenters: presenters),
      ),
    );
  }

  Future<void> _delete(BuildContext context, Wish wish) async {
    final hasGoal = presenters.savings.state.goalFor(wish.id) != null;
    final confirmed = await confirmDelete(
      context,
      'Delete this item?',
      message: switch (wish.status) {
        WishStatus.waiting when hasGoal =>
          'Its savings goal stays as an ordinary goal. This cannot be undone.',
        WishStatus.waiting => 'This cannot be undone.',
        WishStatus.bought => 'Its transaction stays in your transactions.',
        WishStatus.skipped =>
          'Its price no longer counts as money you didn’t spend.',
      },
    );
    if (!confirmed) return;
    final deleted = await _presenter.delete(wish.id);
    if (!context.mounted) return;
    if (deleted) {
      Navigator.pop(context);
    } else {
      await _showError(context);
    }
  }

  Future<void> _review(BuildContext context, Wish wish, WishWorth worth) async {
    final saved = await _presenter.review(wish.id, worth);
    if (!saved && context.mounted) await _showError(context);
  }

  Future<void> _showError(BuildContext context) async {
    final error = _presenter.state.error;
    if (error != null) await showProblem(context, error);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) {
      final wish = state.find(wishId);
      return Scaffold(
        appBar: AppBar(
          title: Text(wish?.name ?? 'Wishlist item'),
          actions: [
            if (wish != null &&
                wish.status == WishStatus.waiting &&
                !state.fromCopy)
              IconButton(
                tooltip: 'Edit item',
                onPressed: () => showWishEditor(context, presenters, wish),
                icon: const Icon(AppIcons.pencilSimple),
              ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () => Future.wait([
              _presenter.reload(),
              presenters.monthMoney.reload(),
              presenters.savings.reload(),
            ]),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: pagePadding(context),
              children: [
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
                if (wish == null)
                  const Text('This item no longer exists.')
                else
                  ..._content(context, state, wish),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _content(
    BuildContext context,
    WishlistState state,
    Wish wish,
  ) => [
    _summary(context, wish),
    if (wish.status == WishStatus.waiting) ...[
      const SizedBox(height: 12),
      PresenterBuilder(
        presenter: presenters.monthMoney,
        builder: (context, month) => WishImpactCard(
          state: month,
          wishId: wish.id,
          price: wish.price,
          currency: _currency,
          onRetry: presenters.monthMoney.reload,
        ),
      ),
      const SizedBox(height: 12),
      PresenterBuilder(
        presenter: presenters.savings,
        builder: (context, savings) => WishGoal(
          state: savings,
          wishId: wish.id,
          currency: _currency,
          today: _presenter.today,
          onStart: () => _startGoal(context, wish),
          onOpen: (goal) => _openGoal(context, goal.id),
          onRetry: presenters.savings.reload,
        ),
      ),
      if (!state.fromCopy) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  WishChatScreen(presenters: presenters, wishId: wish.id),
            ),
          ),
          child: const Text('Talk it through'),
        ),
      ],
    ],
    if (wish.stage(_presenter.today) == WishStage.waiting) _remindMe(),
    if (!state.fromCopy && wish.stage(_presenter.today) == WishStage.ready) ...[
      const SizedBox(height: 24),
      Text(
        'Do you still want it?',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (wish.mood case final mood?) ...[
        const SizedBox(height: 4),
        Text('You felt ${mood.label.toLowerCase()} when you added this.'),
      ],
      const SizedBox(height: 12),
      FilledButton(
        onPressed: state.saving ? null : () => _skip(context, wish),
        child: const Text('Skip it'),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: state.saving
            ? null
            : () => showWishPurchaseEditor(context, presenters, wish),
        child: const Text('Buy it'),
      ),
    ],
    if (!state.fromCopy && wish.status == WishStatus.bought) ...[
      const SizedBox(height: 24),
      Text('Was it worth it?', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      WorthChoice(
        selected: wish.worth,
        onChanged: (worth) => _review(context, wish, worth),
      ),
    ],
    if (!state.fromCopy) ...[
      const SizedBox(height: 16),
      TextButton(
        onPressed: state.saving ? null : () => _delete(context, wish),
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        child: const Text('Delete item'),
      ),
    ],
  ];

  /// Offers reminders to users who have them off, where they can work.
  Widget _remindMe() => PresenterBuilder(
    presenter: presenters.reminders,
    builder: (context, state) =>
        !presenters.reminders.supported || (state.settings?.enabled ?? true)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RemindersScreen(presenter: presenters.reminders),
                ),
              ),
              icon: const Icon(AppIcons.bell, size: 18),
              label: const Text('Remind me when the wait is over'),
            ),
          ),
  );

  Widget _summary(BuildContext context, Wish wish) {
    final colors = context.colors;
    // Colour always comes with an icon and words.
    final (color, icon, message) = switch (wish.stage(_presenter.today)) {
      WishStage.ready => (
        colors.positive,
        AppIcons.checkCircle,
        'The wait is over',
      ),
      WishStage.waiting => (
        colors.warning,
        AppIcons.clock,
        'Decide from ${dayLabel(wish.readyOn)}',
      ),
      WishStage.bought => (colors.mutedInk, AppIcons.shoppingBag, 'Bought'),
      WishStage.skipped => (colors.positive, AppIcons.checkCircle, 'Skipped'),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                money(wish.price, _currency),
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${wish.kind.label} · added ${dayLabel(wish.addedOn)}',
              style: TextStyle(color: colors.mutedInk),
            ),
            if (wish.reason.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(wish.reason),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(message)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
