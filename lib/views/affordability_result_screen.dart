import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/affordability/model/affordability.dart';
import '../features/advice/model/advice_repository.dart';
import '../models/finance.dart';
import '../widgets/advice_card.dart';
import '../widgets/ruled_card.dart';

/// The risk of the new instalment, and the figures behind it.
class AffordabilityResultScreen extends StatelessWidget {
  final AppPresenters presenters;
  const AffordabilityResultScreen({super.key, required this.presenters});

  String get _currency => presenters.auth.state.account?.currency ?? '';

  static String _percent(int? tenths) =>
      tenths == null ? 'Not given' : '${tenths ~/ 10}.${tenths % 10}%';

  Future<void> _ask(BuildContext context, AdviceQuestion question) async {
    final advice = presenters.advice;
    if (!await advice.hasAgreed()) {
      if (!context.mounted || !await askAdviceConsent(context)) return;
      await advice.agree();
    }
    await advice.ask(question);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your result')),
    body: SafeArea(
      child: PresenterBuilder(
        presenter: presenters.affordability,
        builder: (context, state) => ListView(
          padding: pagePadding(context),
          children: [
            if (state.result case final result?) ...[
              ..._content(context, result),
              const SizedBox(height: 16),
              PresenterBuilder(
                presenter: presenters.advice,
                builder: (context, state) => AdviceCard(
                  state: state,
                  onAsk: (question) => _ask(context, question),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, Affordability result) {
    final Affordability(:now, :after) = result;
    return [
      _verdict(context, result),
      const SizedBox(height: 16),
      RuledCard(
        children: [
          _Figure(
            title: 'Left each month',
            explanation: 'Income after repayments and living costs',
            now: money(now.left, _currency),
            after: money(after.left, _currency),
          ),
          _Figure(
            title: 'Income spent on repayments',
            explanation: 'Debt service ratio (DSR)',
            now: _percent(now.repaymentShare),
            after: _percent(after.repaymentShare),
          ),
          if (now.debtShare != null || after.debtShare != null)
            _Figure(
              title: 'Debt against a year of income',
              explanation: 'Debt-to-income ratio (DTI)',
              now: _percent(now.debtShare),
              after: _percent(after.debtShare),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text(
        'Under 40% of income on repayments counts as low risk, and 60% or '
        'more as high. This is a guide, not a loan decision. Banks use their '
        'own rules.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }

  Widget _verdict(BuildContext context, Affordability result) {
    final colors = context.colors;
    final (icon, color, title) = switch (result.risk) {
      RiskLevel.low => (
        Icons.check_circle_rounded,
        colors.positive,
        'Low risk',
      ),
      RiskLevel.moderate => (
        Icons.error_rounded,
        colors.warning,
        'Moderate risk',
      ),
      RiskLevel.high => (Icons.warning_rounded, colors.negative, 'High risk'),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(color: color),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(_reason(result)),
          ],
        ),
      ),
    );
  }

  String _reason(Affordability result) {
    final Affordability(:now, :after) = result;
    final share = _percent(after.repaymentShare);
    if (after.left < 0) {
      final short = money(-after.left, _currency);
      return now.left < 0
          ? 'Your income already does not cover your month. With this '
                'instalment you would be $short short.'
          : 'You would be $short short each month.';
    }
    return switch (result.risk) {
      RiskLevel.low =>
        'Repayments would take $share of your income, and you would have '
            '${money(after.left, _currency)} left each month.',
      RiskLevel.moderate =>
        'Repayments would take $share of your income. It could fit, but a '
            'surprise cost would be harder to handle.',
      RiskLevel.high =>
        'Repayments would take $share of your income, which leaves little '
            'room if anything changes.',
    };
  }
}

/// One figure now and with the new instalment.
class _Figure extends StatelessWidget {
  final String title, explanation, now, after;
  const _Figure({
    required this.title,
    required this.explanation,
    required this.now,
    required this.after,
  });

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    Widget value(String label, String amount) => Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: styles.bodySmall),
            const SizedBox(height: 4),
            Text(amount, style: styles.titleMedium),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: styles.titleMedium),
          const SizedBox(height: 4),
          Text(explanation, style: styles.bodySmall),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              value('Now', now),
              const SizedBox(width: 12),
              value('With instalment', after),
            ],
          ),
        ],
      ),
    );
  }
}
