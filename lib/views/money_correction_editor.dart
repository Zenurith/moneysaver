import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/money_accounts/model/money_account.dart';
import '../models/finance.dart';

/// Asks how much is really in [account], then makes its balance match.
Future<void> showMoneyCorrectionEditor(
  BuildContext context,
  AppPresenters presenters,
  MoneyAccount account,
) async {
  presenters.moneyAccounts.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        MoneyCorrectionEditor(presenters: presenters, account: account),
  );
}

class MoneyCorrectionEditor extends StatefulWidget {
  final AppPresenters presenters;
  final MoneyAccount account;
  const MoneyCorrectionEditor({
    super.key,
    required this.presenters,
    required this.account,
  });

  @override
  State<MoneyCorrectionEditor> createState() => _MoneyCorrectionEditorState();
}

class _MoneyCorrectionEditorState extends State<MoneyCorrectionEditor> {
  final _form = GlobalKey<FormState>();
  final _balance = TextEditingController();

  @override
  void dispose() {
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.moneyAccounts.correct(
      widget.account.id,
      MoneyAccountInputRules.openingUnits(_balance.text)!,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  /// What saving would do, or null until an amount is typed.
  String? _difference(int recorded, String currency) {
    final real = MoneyAccountInputRules.openingUnits(_balance.text);
    if (real == null) return null;
    final difference = real - recorded;
    if (difference == 0) return 'This matches. There is nothing to correct.';
    final amount = money(difference.abs(), currency);
    return difference < 0
        ? '$amount less than recorded. If you remember what you spent it on, '
              'add a transaction instead, so it counts in your reports.'
        : '$amount more than recorded. If you remember where it came from, '
              'add a transaction instead, so it counts in your reports.';
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.moneyAccounts,
    builder: (context, state) {
      final currency = widget.presenters.auth.state.account?.currency ?? '';
      // The latest balance, in case it changes while the sheet is open.
      final account =
          state.accounts?.where((a) => a.id == widget.account.id).firstOrNull ??
          widget.account;
      final difference = _difference(account.balance, currency);
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Correct ${account.name}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${money(account.balance, currency)} recorded. Check your bank '
                'app or count your cash. A correction does not count as income '
                'or spending.',
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const ValueKey('real balance'),
                controller: _balance,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Real balance now',
                  suffixText: currency,
                ),
                onChanged: (_) => setState(() {}),
                validator: MoneyAccountInputRules.opening,
              ),
              if (difference != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(liveRegion: true, child: Text(difference)),
                ),
              if (state.error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: state.saving ? null : _save,
                child: Text(state.saving ? 'One moment…' : 'Correct balance'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
