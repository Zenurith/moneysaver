import '../../../core/presentation/presenter.dart';
import '../../bills/model/bill.dart';
import '../../wishlist/model/wish.dart';
import '../model/reminder.dart';
import '../model/reminder_repository.dart';

class ReminderState {
  /// Null until loaded.
  final ReminderSettings? settings;

  /// Reminders are on, but the device blocks the app's notifications.
  final bool blocked;
  final bool busy;
  final String? error;
  const ReminderState({
    this.settings,
    this.blocked = false,
    this.busy = false,
    this.error,
  });
}

/// Keeps the device's notifications in step with the bills and wishlist.
class ReminderPresenter extends Presenter<ReminderState> {
  static const _blockedMessage =
      'Notifications are blocked. Allow them for Money Saver in your '
      'phone settings, then try again.';
  static const _failedMessage =
      'Reminders could not be updated. Please try again.';
  final ReminderRepository _repository;
  final DateTime Function() _now;
  String? _owner;

  /// Until it is known whether someone is signed in, existing reminders stay.
  bool _ownerKnown = false;

  /// Null while the bills are loading, or when they could not be loaded.
  List<Bill>? _bills;

  /// Null while the wishlist is loading.
  List<Wish>? _wishes;

  /// What the device was last given: the reminders to come, and those due.
  (List<Reminder>, List<Reminder>)? _scheduled;
  bool _syncing = false, _syncAgain = false;

  ReminderPresenter(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(const ReminderState());

  bool get supported => _repository.supported;

  Future<void> load() async {
    if (!supported || state.settings != null || disposed) return;
    ReminderSettings settings;
    try {
      settings = await _repository.loadSettings();
    } catch (_) {
      settings = const ReminderSettings();
    }
    emit(ReminderState(settings: settings));
    await _sync();
  }

  /// Signing out clears the reminders.
  Future<void> setAccount(String? owner) async {
    if (_ownerKnown && _owner == owner) return;
    _ownerKnown = true;
    _owner = owner;
    _bills = null;
    _wishes = null;
    await _sync();
  }

  Future<void> setBills(List<Bill>? bills) async {
    if (bills == null || identical(bills, _bills)) return;
    _bills = bills;
    await _sync();
  }

  /// Pass an empty list when the wishlist could not be loaded, so bills still
  /// get their reminders.
  Future<void> setWishes(List<Wish>? wishes) async {
    if (wishes == null || identical(wishes, _wishes)) return;
    _wishes = wishes;
    await _sync();
  }

  /// Finds out whether the user has blocked notifications in the meantime.
  Future<void> checkPermission() async {
    if (state.busy || !(state.settings?.anyOn ?? false)) return;
    try {
      final blocked = !await _repository.allowed();
      if (state.busy || !(state.settings?.anyOn ?? false)) return;
      emit(ReminderState(settings: state.settings, blocked: blocked));
    } catch (_) {
      // Unknown is not worth an error on a screen that otherwise works.
    }
  }

  Future<void> setEnabled(bool enabled) =>
      _change((settings) => settings.copyWith(enabled: enabled), ask: enabled);

  Future<void> setBudgets(bool enabled) =>
      _change((settings) => settings.copyWith(budgets: enabled), ask: enabled);

  Future<void> setCashReview(bool enabled) => _change(
    (settings) => settings.copyWith(cashReview: enabled),
    ask: enabled,
  );

  /// [day] is from [DateTime.monday] to [DateTime.sunday].
  Future<void> setReviewDay(int day) =>
      _change((settings) => settings.copyWith(reviewDay: day));

  Future<void> setTime(int minuteOfDay) =>
      _change((settings) => settings.copyWith(minuteOfDay: minuteOfDay));

  /// With [ask], nothing changes unless the device allows notifications.
  Future<void> _change(
    ReminderSettings Function(ReminderSettings settings) update, {
    bool ask = false,
  }) async {
    final previous = state.settings;
    if (previous == null || state.busy || disposed) return;
    var blocked = state.blocked;
    emit(ReminderState(settings: previous, blocked: blocked, busy: true));
    try {
      if (ask) {
        if (!await _repository.requestPermission()) {
          emit(ReminderState(settings: previous, error: _blockedMessage));
          return;
        }
        blocked = false;
      }
      final settings = update(previous);
      await _repository.saveSettings(settings);
      emit(
        ReminderState(settings: settings, blocked: blocked && settings.anyOn),
      );
      await _sync();
    } catch (_) {
      emit(
        ReminderState(
          settings: previous,
          blocked: blocked,
          error: _failedMessage,
        ),
      );
    }
  }

  /// Runs one update at a time. A change during an update runs another, so the
  /// latest lists always win.
  Future<void> _sync() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        await _update();
      } while (_syncAgain && !disposed);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _update() async {
    final settings = state.settings, bills = _bills, wishes = _wishes;
    if (!supported || settings == null || !_ownerKnown || disposed) return;
    final now = _now();
    final List<Reminder> reminders, due;
    if (_owner == null || !settings.anyTimed) {
      reminders = due = const [];
    } else if (settings.enabled && (bills == null || wishes == null)) {
      return;
    } else {
      List<Reminder> after(DateTime time) => upcomingReminders(
        bills ?? const [],
        wishes ?? const [],
        settings,
        time,
      );
      reminders = after(now);
      due = [
        for (final reminder in after(_stillCurrent(now)))
          if (!reminder.at.isAfter(now)) reminder,
      ];
    }
    final scheduled = _scheduled;
    if (scheduled != null &&
        _same(scheduled.$1, reminders) &&
        _same(scheduled.$2, due)) {
      return;
    }
    _scheduled = null;
    try {
      await _repository.replaceAll(reminders, due: due);
      _scheduled = (reminders, due);
    } catch (_) {
      if (settings.anyTimed) {
        emit(
          ReminderState(
            settings: state.settings,
            blocked: state.blocked,
            busy: state.busy,
            error: _failedMessage,
          ),
        );
      }
    }
  }

  /// A late reminder still makes sense on the same day, or within an hour
  /// across midnight. "Due tomorrow" would be wrong the day after.
  static DateTime _stillCurrent(DateTime now) {
    final today = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(seconds: 1));
    final hourAgo = now.subtract(const Duration(hours: 1));
    return hourAgo.isBefore(today) ? hourAgo : today;
  }

  static bool _same(List<Reminder> a, List<Reminder> b) =>
      a.length == b.length && a.indexed.every((item) => item.$2 == b[item.$1]);
}
