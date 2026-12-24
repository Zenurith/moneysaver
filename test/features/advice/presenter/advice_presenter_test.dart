import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/core/model/app_failure.dart';
import 'package:pratical/features/advice/model/advice_repository.dart';
import 'package:pratical/features/advice/presenter/advice_presenter.dart';
import 'package:pratical/features/affordability/model/affordability.dart';

import '../../../support/fake_advice_repository.dart';

void main() {
  Affordability result() => Affordability(
    const AffordabilityDraft(
      income: 500000,
      livingCosts: 0,
      repayments: 0,
      instalment: 1,
    ),
  );
  const question = AdviceQuestion.meaning;
  late FakeAdviceRepository repository;
  late FakeAdviceConsentRepository consent;
  late AdvicePresenter presenter;
  setUp(() {
    repository = FakeAdviceRepository();
    consent = FakeAdviceConsentRepository();
    presenter = AdvicePresenter(repository, consent)
      ..setAccount('a')
      ..setResult(result());
  });
  tearDown(() => presenter.dispose());

  test('sends nothing before the user agrees', () async {
    expect(await presenter.hasAgreed(), isFalse);
    await presenter.ask(question);
    expect(repository.asked, isEmpty);
    await presenter.agree();
    await presenter.ask(question);
    expect(presenter.state.answer, 'Advice on meaning');
  });

  test('each user agrees for themselves', () async {
    await presenter.agree();
    presenter
      ..setAccount('b')
      ..setResult(result());
    expect(await presenter.hasAgreed(), isFalse);
    await presenter.ask(question);
    expect(repository.asked, isEmpty);
    presenter.setAccount('a');
    expect(await presenter.hasAgreed(), isTrue);
  });

  test('asks again when the agreement cannot be read or kept', () async {
    consent.error = Exception('storage');
    expect(await presenter.hasAgreed(), isFalse);
    await presenter.agree();
    expect(await presenter.hasAgreed(), isTrue);
  });

  test('reading an answer again does not ask again', () async {
    await presenter.agree();
    await presenter.ask(question);
    await presenter.ask(AdviceQuestion.lowerRisk);
    await presenter.ask(question);
    expect(repository.asked, hasLength(2));
    expect(presenter.state.answer, 'Advice on meaning');
  });

  test('a failure can be retried', () async {
    await presenter.agree();
    repository.error = const AppFailure('busy');
    await presenter.ask(question);
    expect(presenter.state.error, 'busy');
    repository.error = null;
    await presenter.ask(question);
    expect(presenter.state.error, isNull);
    expect(presenter.state.answer, isNotNull);
  });

  test('asks one question at a time', () async {
    await presenter.agree();
    repository.gate = Completer();
    final first = presenter.ask(question);
    await presenter.ask(AdviceQuestion.lowerRisk);
    repository.gate!.complete();
    await first;
    expect(repository.asked, [question]);
  });

  test('an answer never reaches a newer result or the next user', () async {
    await presenter.agree();
    for (final change in [
      () => presenter.setResult(result()),
      () => presenter.setAccount('b'),
    ]) {
      final gate = repository.gate = Completer();
      final asking = presenter.ask(question);
      expect(presenter.state.loading, isTrue);
      change();
      gate.complete();
      await asking;
      expect(presenter.state.answers, isEmpty);
      expect(presenter.state.loading, isFalse);
    }
  });
}
