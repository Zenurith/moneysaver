import '../../../core/presentation/presenter.dart';
import '../model/transaction.dart';
import '../model/transaction_repository.dart';

/// Ids of the categories used lately, the most used first. Only decides the
/// order of choices, so a failed load is not shown.
class FrequentCategoriesPresenter extends Presenter<List<String>> {
  static const _sample = 100;
  final TransactionRepository _repository;
  String? _owner;
  int _request = 0;
  FrequentCategoriesPresenter(this._repository) : super(const []);

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _request++;
    emit(const []);
    if (owner != null) await reload();
  }

  Future<void> reload() async {
    if (_owner == null || disposed) return;
    final request = ++_request;
    try {
      final page = await _repository.load(
        const TransactionFilter(),
        offset: 0,
        limit: _sample,
      );
      if (request == _request) emit(rank(page.items));
    } catch (_) {
      // Keeps the order it had.
    }
  }

  /// [recent] has the newest first, which decides between equal counts.
  static List<String> rank(List<Transaction> recent) {
    final counts = <String, int>{};
    for (final item in recent) {
      counts.update(item.categoryId, (n) => n + 1, ifAbsent: () => 1);
    }
    final order = [...counts.keys];
    final position = {for (final (i, id) in order.indexed) id: i};
    return List.unmodifiable(
      order..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : position[a]!.compareTo(position[b]!);
      }),
    );
  }
}
