import 'dart:async';

/// Plain Dart presentation lifecycle. Widgets only subscribe to [states].
abstract class Presenter<S> {
  S _state;
  Presenter(this._state);
  final _states = StreamController<S>.broadcast(sync: true);
  final _effects = StreamController<PresentationEffect>.broadcast(sync: true);
  bool _disposed = false;
  S get state => _state;
  Stream<S> get states => _states.stream;
  Stream<PresentationEffect> get effects => _effects.stream;
  bool get disposed => _disposed;
  void emit(S state) {
    if (_disposed) return;
    _state = state;
    _states.add(state);
  }

  void effect(PresentationEffect effect) {
    if (!_disposed) _effects.add(effect);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _states.close();
    _effects.close();
  }
}

sealed class PresentationEffect {
  const PresentationEffect();
}

class DataChanged extends PresentationEffect {
  final DateTime? month;
  const DataChanged({this.month});
}

/// Bills were added or deleted, but no transactions.
class BillsChanged extends PresentationEffect {
  const BillsChanged();
}

/// Money accounts changed, but no transactions.
class BalancesChanged extends PresentationEffect {
  const BalancesChanged();
}

/// Adding money has just completed a savings goal.
class GoalReached extends PresentationEffect {
  final String name;

  /// Minor units.
  final int saved;
  const GoalReached({required this.name, required this.saved});
}

/// A payment or a new balance has just ended a debt.
class DebtPaidOff extends PresentationEffect {
  final String debtId;
  const DebtPaidOff(this.debtId);
}

/// The user signed out of an account or deleted it. Not sent when a session ends
/// by itself.
class AccountLeft extends PresentationEffect {
  final String id;
  const AccountLeft(this.id);
}
