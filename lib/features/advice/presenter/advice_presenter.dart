import '../../../core/presentation/presenter.dart';
import '../../affordability/model/affordability.dart';
import '../model/advice_repository.dart';

class AdviceState {
  /// The question picked last.
  final AdviceQuestion? question;

  /// Answers about the current result, kept so that reading one again does not
  /// use up the daily limit.
  final Map<AdviceQuestion, String> answers;
  final bool loading;
  final String? error;
  const AdviceState({
    this.question,
    this.answers = const {},
    this.loading = false,
    this.error,
  });

  String? get answer => answers[question];
}

/// Asks the AI about a "Can I afford it?" result, after the user has agreed.
class AdvicePresenter extends Presenter<AdviceState> {
  final AdviceRepository _repository;
  final AdviceConsentRepository _consent;
  String? _owner;
  bool _agreed = false;
  Affordability? _result;
  int _request = 0;

  AdvicePresenter(this._repository, this._consent) : super(const AdviceState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _agreed = false;
    _result = null;
    _clear();
  }

  /// The result to ask about. A new one clears the answers to the last.
  void setResult(Affordability? result) {
    if (identical(_result, result)) return;
    _result = result;
    _clear();
  }

  void _clear() {
    _request++;
    emit(const AdviceState());
  }

  /// Whether the user has agreed, now or earlier on this device.
  Future<bool> hasAgreed() async {
    final owner = _owner;
    if (_agreed || owner == null) return _agreed;
    var agreed = false;
    try {
      agreed = await _consent.hasAgreed(owner);
    } catch (_) {
      // Asking again is the safe choice.
    }
    if (owner != _owner) return false;
    return _agreed = _agreed || agreed;
  }

  Future<void> agree() async {
    final owner = _owner;
    if (owner == null) return;
    _agreed = true;
    try {
      await _consent.agree(owner);
    } catch (_) {
      // Counts until the app closes, then they are asked again.
    }
  }

  /// Does nothing until the user has agreed.
  Future<void> ask(AdviceQuestion question) async {
    final result = _result;
    if (_owner == null || !_agreed || result == null) return;
    if (state.loading || disposed) return;
    final answers = state.answers;
    if (answers.containsKey(question)) {
      emit(AdviceState(question: question, answers: answers));
      return;
    }
    final request = ++_request;
    emit(AdviceState(question: question, answers: answers, loading: true));
    try {
      final answer = await _repository.ask(question, result);
      if (request != _request) return;
      emit(
        AdviceState(
          question: question,
          answers: Map.unmodifiable({...answers, question: answer}),
        ),
      );
    } catch (error) {
      if (request != _request) return;
      emit(
        AdviceState(
          question: question,
          answers: answers,
          error: error.toString(),
        ),
      );
    }
  }
}
