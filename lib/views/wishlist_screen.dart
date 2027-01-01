import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/wishlist/model/month_money.dart';
import '../features/wishlist/model/purchase_review.dart';
import '../features/wishlist/model/wish.dart';
import '../features/wishlist/presenter/wishlist_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import '../widgets/ruled_card.dart';
import '../widgets/show_problem.dart';
import '../widgets/updated_line.dart';
import '../widgets/worth_choice.dart';
import 'wish_editor.dart';
import 'wish_screen.dart';

/// Every wishlist item grouped by where it stands, opened from the Overview.
class WishlistScreen extends StatelessWidget {
  final AppPresenters presenters;
  const WishlistScreen({super.key, required this.presenters});

  WishlistPresenter get _presenter => presenters.wishlist;
  String get _currency => presenters.auth.state.account?.currency ?? '';

  Future<void> _reload() =>
      Future.wait([_presenter.reload(), presenters.monthMoney.reload()]);

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.monthMoney,
    builder: (context, month) => PresenterBuilder(
      presenter: _presenter,
      builder: (context, state) => _page(context, state, month.money),
    ),
  );

  Widget _page(BuildContext context, WishlistState state, MonthMoney? month) =>
      Scaffold(
        appBar: AppBar(title: const Text('Wishlist')),
        floatingActionButton: state.wishes == null || state.fromCopy
            ? null
            : FloatingActionButton.extended(
                onPressed: () => showWishEditor(context, presenters),
                icon: const Icon(AppIcons.plus),
                label: const Text('Add item'),
              ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Leaves room for the add button below the last row.
              padding: pagePadding(context, bottom: 96),
              children: _content(context, state, month),
            ),
          ),
        ),
      );

  List<Widget> _content(
    BuildContext context,
    WishlistState state,
    MonthMoney? month,
  ) {
    final wishes = state.wishes;
    final unspent = unspentTotal(wishes ?? const []);
    final review = PurchaseReview(wishes ?? const []);
    // The longest ago first.
    final toReview = [
      for (final wish in wishes ?? const <Wish>[])
        if (wish.needsReview(_presenter.today)) wish,
    ]..sort((a, b) => a.reviewOn!.compareTo(b.reviewOn!));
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
      if (wishes == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (wishes.isEmpty)
        const EmptyState(
          icon: AppIcons.heartFill,
          title: 'Nothing on your wishlist',
          message:
              'Add something you are tempted to buy, wait a few days, then '
              'decide whether you still want it.',
        )
      else ...[
        if (toReview.isNotEmpty) ...[
          _toReview(context, toReview, canAnswer: !state.fromCopy),
          const SizedBox(height: 24),
        ],
        if (unspent > 0) _unspent(context, unspent),
        if (review.answered > 0) ...[
          if (unspent > 0) const SizedBox(height: 12),
          _review(context, review),
        ],
        for (final (stage, title) in const [
          (WishStage.ready, 'Ready to decide'),
          (WishStage.waiting, 'Still waiting'),
          (WishStage.bought, 'Bought'),
          (WishStage.skipped, 'Skipped'),
        ])
          ..._section(
            context,
            title,
            [
              for (final wish in wishes)
                if (wish.stage(_presenter.today) == stage &&
                    !toReview.contains(wish))
                  wish,
            ]..sort((a, b) => _compare(a, b, month)),
            month,
          ),
      ],
    ];
  }

  /// Items to decide on that fit this month come first, then the longest ready.
  int _compare(Wish a, Wish b, MonthMoney? month) {
    int rank(Wish wish) => switch (_verdict(wish, month)) {
      WishVerdict.fits => 0,
      WishVerdict.unknown || null => 1,
      WishVerdict.wait => 2,
    };
    final byVerdict = rank(a).compareTo(rank(b));
    return byVerdict != 0 ? byVerdict : a.readyOn.compareTo(b.readyOn);
  }

  /// Null unless the item is ready to decide and the month has loaded.
  WishVerdict? _verdict(Wish wish, MonthMoney? month) =>
      wish.stage(_presenter.today) == WishStage.ready
      ? month?.verdict(wish.price, wish.id)
      : null;

  void _open(BuildContext context, Wish wish) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => WishScreen(presenters: presenters, wishId: wish.id),
    ),
  );

  Future<void> _answer(BuildContext context, Wish wish, WishWorth worth) async {
    final saved = await _presenter.review(wish.id, worth);
    final error = _presenter.state.error;
    if (!saved && error != null && context.mounted) {
      await showProblem(context, error);
    }
  }

  Widget _toReview(
    BuildContext context,
    List<Wish> wishes, {
    required bool canAnswer,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Was it worth it?', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      RuledCard(
        children: [
          for (final wish in wishes)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  title: Text(
                    wish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${money(wish.paid ?? wish.price, _currency)} · '
                    'bought ${dayLabel(wish.boughtOn!)}',
                  ),
                  trailing: const Icon(AppIcons.caretRight),
                  onTap: () => _open(context, wish),
                ),
                if (canAnswer)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: WorthChoice(
                      selected: null,
                      onChanged: (worth) => _answer(context, wish, worth),
                    ),
                  ),
              ],
            ),
        ],
      ),
    ],
  );

  Widget _review(BuildContext context, PurchaseReview review) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            review.answered == 1
                ? '${review.worthIt} of 1 purchase was worth it'
                : '${review.worthIt} of ${review.answered} purchases were '
                      'worth it',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (review.regretted > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${money(review.regretted, _currency)} spent on things that '
              'were not',
            ),
          ],
          if (review.mood case final mood?) ...[
            const SizedBox(height: 8),
            Text(
              'You regret ${mood.regrets} of the ${mood.answered} things you '
              'added when you felt ${mood.mood.label.toLowerCase()}',
            ),
          ],
        ],
      ),
    ),
  );

  Widget _unspent(BuildContext context, int amount) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Money you didn’t spend',
            style: TextStyle(color: context.colors.mutedInk),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(amount, _currency),
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _section(
    BuildContext context,
    String title,
    List<Wish> wishes,
    MonthMoney? month,
  ) => [
    if (wishes.isNotEmpty) ...[
      const SizedBox(height: 24),
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      RuledCard(
        children: [
          for (final wish in wishes)
            ListTile(
              title: Text(
                wish.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                [
                  money(wish.price, _currency),
                  wish.kind.label,
                  if (wish.stage(_presenter.today) == WishStage.waiting)
                    'until ${dayLabel(wish.readyOn)}',
                  if (_verdict(wish, month) case final verdict?
                      when verdict != WishVerdict.unknown)
                    verdict == WishVerdict.fits
                        ? 'Fits this month'
                        : 'Better to wait',
                  if (wish.worth case final worth?)
                    switch (worth) {
                      WishWorth.yes => 'Worth it',
                      WishWorth.unsure => 'Not sure',
                      WishWorth.no => 'Not worth it',
                    },
                ].join(' · '),
              ),
              trailing: const Icon(AppIcons.caretRight),
              onTap: () => _open(context, wish),
            ),
        ],
      ),
    ],
  ];
}
