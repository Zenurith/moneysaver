import '../../../core/presentation/presenter.dart';
import '../../affordability/model/affordability.dart';
import '../model/advice_repository.dart';
import 'agreement.dart';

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
  final Agreement _agreement;
  String? _owner;
  Affordability? _result;
  int _request = 0;

  AdvicePresenter(this._repository, AdviceConsentRepository consent)
    : _agreement = Agreement(consent),
      super(const AdviceState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _agreement.setAccount(owner);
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

  Future<bool> hasAgreed() => _agreement.check();
  Future<void> agree() => _agreement.agree();

  /// Does nothing until the user has agreed.
  Future<void> ask(AdviceQuestion question) async {
    final result = _result;
    if (_owner == null || !_agreement.known || result == null) return;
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
