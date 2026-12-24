import '../../../core/presentation/presenter.dart';
import '../model/appearance_repository.dart';

class AppearanceState {
  final Appearance appearance;
  final String? error;
  const AppearanceState({this.appearance = Appearance.system, this.error});
}

/// Light or dark. Belongs to the device, so it stays when the account changes.
class AppearancePresenter extends Presenter<AppearanceState> {
  final AppearanceRepository _repository;
  AppearancePresenter(this._repository) : super(const AppearanceState());

  /// Follows the phone if the choice cannot be read.
  Future<void> load() async {
    try {
      emit(AppearanceState(appearance: await _repository.load()));
    } catch (_) {
      emit(const AppearanceState());
    }
  }

  /// Changes the look at once, then remembers it.
  Future<void> choose(Appearance appearance) async {
    if (appearance == state.appearance && state.error == null) return;
    emit(AppearanceState(appearance: appearance));
    try {
      await _repository.save(appearance);
    } catch (_) {
      if (state.appearance != appearance) return;
      emit(
        AppearanceState(
          appearance: appearance,
          error: 'Could not save this. It will reset when the app closes.',
        ),
      );
    }
  }
}
