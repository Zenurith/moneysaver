import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/wishlist/model/month_money.dart';
import '../features/wishlist/model/wish.dart';
import '../features/wishlist/presenter/wishlist_presenter.dart';
import '../models/finance.dart';
import '../widgets/empty_state.dart';
import '../widgets/ruled_card.dart';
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
        floatingActionButton: state.wishes == null
            ? null
            : FloatingActionButton.extended(
                onPressed: () => showWishEditor(context, presenters),
                icon: const Icon(Icons.add_rounded),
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
      if (wishes == null) ...[
        if (state.loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
      ] else if (wishes.isEmpty)
        const EmptyState(
          icon: Icons.favorite_border_rounded,
          title: 'Nothing on your wishlist',
          message:
              'Add something you are tempted to buy, wait a few days, then '
              'decide whether you still want it.',
        )
      else ...[
        if (unspent > 0) _unspent(context, unspent),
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
                if (wish.stage(_presenter.today) == stage) wish,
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
      ? month?.verdict(wish.price)
      : null;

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
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      WishScreen(presenters: presenters, wishId: wish.id),
                ),
              ),
            ),
        ],
      ),
    ],
  ];
}
