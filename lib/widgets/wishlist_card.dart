import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../features/wishlist/model/wish.dart';
import '../features/wishlist/presenter/wishlist_presenter.dart';
import '../models/finance.dart';
import 'updated_line.dart';

/// Opens the wishlist and says what is ready to decide.
class WishlistCard extends StatelessWidget {
  final WishlistState state;
  final String currency;
  final DateTime today;
  final VoidCallback onTap;
  const WishlistCard({
    super.key,
    required this.state,
    required this.currency,
    required this.today,
    required this.onTap,
  });

  String get _message {
    final wishes = state.wishes;
    if (wishes == null) {
      return state.loadError == null
          ? 'Loading…'
          : 'Could not load. Tap to try again.';
    }
    int count(WishStage stage) =>
        wishes.where((wish) => wish.stage(today) == stage).length;
    final ready = count(WishStage.ready), waiting = count(WishStage.waiting);
    final unspent = unspentTotal(wishes);
    if (ready > 0) return '$ready ready to decide';
    if (unspent > 0) return '${money(unspent, currency)} you didn’t spend';
    if (waiting > 0) return '$waiting still waiting';
    return 'Wait a little before you buy';
  }

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(AppIcons.heartFill),
      title: const Text('Wishlist'),
      subtitle: Text(
        withUpdated(
          context,
          _message,
          at: state.stale ? state.updatedAt : null,
          today: today,
        ),
      ),
      trailing: const Icon(AppIcons.caretRight),
      onTap: onTap,
    ),
  );
}
