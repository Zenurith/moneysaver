import 'dart:async';

import '../../../core/model/app_failure.dart';
import '../../../core/presentation/presenter.dart';
import '../../../models/finance.dart';
import '../model/transaction.dart';
import '../model/transaction_repository.dart';
import '../model/waiting_transaction.dart';

class WaitingTransactionState {
  /// Everything still to send, also what was deleted here.
  final List<WaitingTransaction> all;

  /// [offline] says the server could not be reached the last time.
  final bool sending, offline;
  WaitingTransactionState({
    List<WaitingTransaction> all = const [],
    this.sending = false,
    this.offline = false,
  }) : all = List.unmodifiable(all);

  /// What the user still sees as theirs, oldest first.
  late final items = List<WaitingTransaction>.unmodifiable(
    all.where((item) => !item.deleted),
  );

  /// Whether trying again by itself may help. What the server refused needs
  /// the user first.
  bool get worthRetrying => all.any((item) => item.problem == null);

  WaitingTransactionState copyWith({
    List<WaitingTransaction>? all,
    bool? sending,
    bool? offline,
  }) => WaitingTransactionState(
    all: all ?? this.all,
    sending: sending ?? this.sending,
    offline: offline ?? this.offline,
  );
}

/// Keeps new transactions on this device until they can be sent. Sends
/// [DataChanged] once some have arrived.
class WaitingTransactionPresenter extends Presenter<WaitingTransactionState>
    implements TransactionKeeper {
  static const _notKept = AppFailure(
    'This could not be kept on your phone. Please try again.',
  );
  final WaitingTransactionRepository _repository;
  final TransactionRepository _server;
  String? _owner;
  int _generation = 0;
  bool _loaded = false;

  /// Changes are written one at a time, so none overwrites another.
  Future<void> _last = Future.value();
  WaitingTransactionPresenter(this._repository, this._server)
    : super(WaitingTransactionState());

  Future<void> setAccount(String? owner) async {
    if (_owner == owner) return;
    _owner = owner;
    _generation++;
    _loaded = false;
    emit(WaitingTransactionState());
    if (owner != null) await send();
  }

  /// For an account that was signed out or deleted by the user.
  Future<void> forget(String owner) =>
      _next(() => _repository.save(owner, const []));

  @override
  bool get offline => state.offline;

  @override
  bool keeps(String id) => state.items.any((item) => item.id == id);

  @override
  bool keepsSpending(int amount, DateTime date) => state.items.any(
    (item) =>
        item.draft.type == EntryType.expense &&
        item.draft.amount == amount &&
        dateOf(item.draft.date) == dateOf(date),
  );

  @override
  Future<void> keep(
    String id,
    TransactionDraft draft, {
    bool failed = false,
  }) async {
    final item = WaitingTransaction(id, draft);
    await _change((all) => _replaced(all, id, item) ?? [...all, item]);
    failed ? emit(state.copyWith(offline: true)) : unawaited(send());
  }

  @override
  Future<void> discard(String id) async {
    final known = state.all.where((item) => item.id == id).firstOrNull;
    await _change((all) {
      final item = all.where((item) => item.id == id).firstOrNull ?? known;
      if (item == null) return all;
      final deleted = WaitingTransaction(id, item.draft, deleted: true);
      // It may have arrived just now, and then the server has to delete it.
      return _replaced(all, id, deleted) ?? [...all, deleted];
    });
    unawaited(send());
  }

  /// Sends what is waiting, one by one. What the server refuses stays with the
  /// reason, and does not hold back the others.
  Future<void> send() async {
    if (_owner == null || state.sending || disposed) return;
    final generation = _generation;
    bool changed() => generation != _generation || disposed;
    if (!_loaded) {
      try {
        await _next(_load);
      } catch (_) {
        // Tried again the next time. Nothing is written over it until then.
        return;
      }
      if (changed() || state.sending) return;
    }
    if (state.all.isEmpty) return;
    emit(state.copyWith(sending: true));
    final tried = <WaitingTransaction>{};
    var arrived = false, offline = false;
    while (!offline) {
      // One changed meanwhile is a new item, and is sent again.
      final item = state.all.where((i) => !tried.contains(i)).firstOrNull;
      if (item == null) break;
      tried.add(item);
      WaitingTransaction? left;
      try {
        await (item.deleted
            ? _server.delete(item.id)
            : _server.add(item.id, item.draft));
        arrived = true;
      } on OfflineFailure {
        offline = true;
      } catch (error) {
        left = WaitingTransaction(
          item.id,
          item.draft,
          problem: error.toString(),
          deleted: item.deleted,
        );
        tried.add(left);
      }
      if (changed()) return;
      if (offline) break;
      try {
        await _change(
          (all) => [
            for (final other in all)
              if (!identical(other, item)) other else ?left,
          ],
        );
      } catch (_) {
        // Still kept as unsent. Sending it again changes nothing.
      }
      if (changed()) return;
    }
    emit(state.copyWith(sending: false, offline: offline));
    if (arrived) effect(const DataChanged());
  }

  static List<WaitingTransaction>? _replaced(
    List<WaitingTransaction> all,
    String id,
    WaitingTransaction item,
  ) => all.any((other) => other.id == id)
      ? [for (final other in all) other.id == id ? item : other]
      : null;

  Future<void> _load() async {
    final owner = _owner, generation = _generation;
    if (owner == null || _loaded) return;
    final all = await _repository.load(owner);
    if (generation != _generation) return;
    _loaded = true;
    emit(state.copyWith(all: all));
  }

  /// Applies [change] to the latest list, and shows it once it is written.
  Future<void> _change(
    List<WaitingTransaction> Function(List<WaitingTransaction> all) change,
  ) {
    final generation = _generation;
    return _next(() async {
      try {
        await _load();
        final owner = _owner;
        if (owner == null || generation != _generation) throw _notKept;
        final all = change(state.all);
        await _repository.save(owner, all);
        if (generation == _generation) emit(state.copyWith(all: all));
      } catch (_) {
        throw _notKept;
      }
    });
  }

  Future<void> _next(Future<void> Function() action) {
    final done = _last.then((_) => action());
    _last = done.catchError((_) {});
    return done;
  }
}
