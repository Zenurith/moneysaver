import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/motion.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/affordability/model/affordability.dart';
import '../features/affordability/presenter/affordability_presenter.dart';
import '../models/finance.dart';
import 'affordability_result_screen.dart';

/// Checks a new monthly instalment, opened from the Overview.
class AffordabilityScreen extends StatelessWidget {
  final AppPresenters presenters;
  const AffordabilityScreen({super.key, required this.presenters});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Can I afford it?')),
    body: SafeArea(
      child: PresenterBuilder(
        presenter: presenters.affordability,
        builder: (context, state) => state.loading
            ? const Center(child: CircularProgressIndicator())
            : _AffordabilityForm(presenters: presenters, state: state),
      ),
    ),
  );
}

class _AffordabilityForm extends StatefulWidget {
  final AppPresenters presenters;
  final AffordabilityState state;
  const _AffordabilityForm({required this.presenters, required this.state});

  @override
  State<_AffordabilityForm> createState() => _AffordabilityFormState();
}

class _AffordabilityFormState extends State<_AffordabilityForm> {
  final _form = GlobalKey<FormState>();
  late final _income = _filled(widget.state.averageIncome);
  late final _livingCosts = _filled(widget.state.averageSpending);
  final _repayments = TextEditingController();
  final _debt = TextEditingController();
  final _instalment = TextEditingController();
  final _loan = TextEditingController();

  static TextEditingController _filled(int? amount) => TextEditingController(
    text: amount == null || amount == 0 ? '' : amountInput(amount),
  );

  @override
  void dispose() {
    for (final controller in [
      _income,
      _livingCosts,
      _repayments,
      _debt,
      _instalment,
      _loan,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _check() {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(
        invalid.first.context,
        alignment: .1,
        duration: motion(context, 200),
      );
      return;
    }
    final checked = widget.presenters.affordability.check(
      AffordabilityDraft(
        income: minorUnits(_income.text)!,
        livingCosts: AffordabilityRules.parse(_livingCosts.text)!,
        repayments: AffordabilityRules.parse(_repayments.text) ?? 0,
        debt: AffordabilityRules.parse(_debt.text),
        instalment: minorUnits(_instalment.text)!,
        loan: AffordabilityRules.parse(_loan.text),
      ),
    );
    if (!checked) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            AffordabilityResultScreen(presenters: widget.presenters),
      ),
    );
  }

  Widget _field(
    String key,
    TextEditingController controller,
    String label, {
    required String? Function(String?) validator,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      key: ValueKey(key),
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        suffixText: widget.presenters.auth.state.account?.currency ?? '',
      ),
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final titles = Theme.of(context).textTheme.titleLarge;
    // Not a ListView, which would skip checking fields that are off screen.
    return SingleChildScrollView(
      padding: pagePadding(context),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'See what a new loan or instalment would do to your month. '
              'Nothing you enter here is saved.',
            ),
            if (state.loadError case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('$error\nYou can still enter the amounts.'),
                    ),
                    TextButton(
                      onPressed: widget.presenters.affordability.open,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            Text('The new instalment', style: titles),
            _field(
              'instalment',
              _instalment,
              'Instalment a month',
              validator: AffordabilityRules.aboveZero,
            ),
            _field(
              'loan',
              _loan,
              'Amount borrowed (optional)',
              validator: AffordabilityRules.optional,
            ),
            const SizedBox(height: 24),
            Text('Your month', style: titles),
            _field(
              'income',
              _income,
              'Income a month',
              helper: (state.averageIncome ?? 0) > 0
                  ? 'Your recent average. Change it if it looks wrong.'
                  : null,
              validator: AffordabilityRules.aboveZero,
            ),
            _field(
              'living costs',
              _livingCosts,
              'Living costs a month',
              helper: (state.averageSpending ?? 0) > 0
                  ? 'Your recent average spending. Take out any loan '
                        'repayments, so they are not counted twice.'
                  : 'Food, rent, bills and so on, without loan repayments.',
              validator: AffordabilityRules.zeroOrMore,
            ),
            const SizedBox(height: 24),
            Text('Loans you have now', style: titles),
            _field(
              'repayments',
              _repayments,
              'Repayments a month',
              helper: 'Leave empty if you have no loans.',
              validator: AffordabilityRules.optional,
            ),
            _field(
              'debt',
              _debt,
              'Total still owed (optional)',
              validator: AffordabilityRules.optional,
            ),
            if (state.error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _check, child: const Text('Check')),
          ],
        ),
      ),
    );
  }
}
