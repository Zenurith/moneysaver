import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/wishlist/model/wish.dart';
import '../features/wishlist/presenter/wishlist_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/show_problem.dart';
import '../widgets/wish_impact_card.dart';
import '../widgets/worth_choice.dart';
import 'reminders_screen.dart';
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
    final confirmed = await confirmDelete(
      context,
      'Skip ${wish.name}?',
      message:
          '${money(wish.price, _currency)} is added to the money you '
          'didn’t spend.',
      action: 'Skip',
    );
    if (!confirmed) return;
    final skipped = await _presenter.skip(wish);
    if (!skipped && context.mounted) await _showError(context);
  }

  Future<void> _delete(BuildContext context, Wish wish) async {
    final confirmed = await confirmDelete(
      context,
      'Delete this item?',
      message: switch (wish.status) {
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
            if (wish != null && wish.status == WishStatus.waiting)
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
          price: wish.price,
          currency: _currency,
          onRetry: presenters.monthMoney.reload,
        ),
      ),
    ],
    if (wish.stage(_presenter.today) == WishStage.waiting) _remindMe(),
    if (wish.stage(_presenter.today) == WishStage.ready) ...[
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
    if (wish.status == WishStatus.bought) ...[
      const SizedBox(height: 24),
      Text('Was it worth it?', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      WorthChoice(
        selected: wish.worth,
        onChanged: (worth) => _review(context, wish, worth),
      ),
    ],
    const SizedBox(height: 16),
    TextButton(
      onPressed: state.saving ? null : () => _delete(context, wish),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.error,
      ),
      child: const Text('Delete item'),
    ),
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
