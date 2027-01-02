import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/presenter_builder.dart';
import '../features/scan/model/scan.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';
import '../widgets/status_line.dart';

/// Fills in a new transaction from a picture, and says what is left to check.
class ScanField extends StatelessWidget {
  final AppPresenters presenters;

  /// What the last picture said.
  final Scan? scan;

  /// The amount in the form, or null.
  final int? amount;

  /// Whether the same amount is already recorded on that day. Null when that is
  /// not known.
  final bool? recorded;

  /// Whether the user wrote the note, so it does not list the products.
  final bool noteByHand;
  final ValueChanged<Scan> onScanned;
  final ValueChanged<int> onAmountChosen;
  const ScanField({
    super.key,
    required this.presenters,
    required this.scan,
    required this.amount,
    required this.recorded,
    required this.noteByHand,
    required this.onScanned,
    required this.onAmountChosen,
  });

  Future<void> _scan({required bool camera}) async {
    final scan = await presenters.scan.scan(camera: camera);
    if (scan != null) onScanned(scan);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenters.scan,
    builder: (context, state) {
      final currency = presenters.auth.state.account?.currency ?? 'MYR';
      final colors = context.colors;
      final scan = this.scan;
      final messages = [
        if (state.error case final error?)
          (AppIcons.warning, colors.negative, error)
        else if (scan != null)
          for (final text in _toCheck(scan, currency))
            (AppIcons.warning, colors.warning, text),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MenuAnchor(
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(AppIcons.camera),
                onPressed: () => _scan(camera: true),
                child: const Text('Take a photo'),
              ),
              MenuItemButton(
                leadingIcon: const Icon(AppIcons.image),
                onPressed: () => _scan(camera: false),
                child: const Text('Choose a picture'),
              ),
            ],
            builder: (context, menu, _) => OutlinedButton.icon(
              onPressed: state.busy
                  ? null
                  : () => menu.isOpen ? menu.close() : menu.open(),
              icon: const Icon(AppIcons.camera),
              label: Text(state.busy ? 'Reading…' : 'Scan a receipt'),
            ),
          ),
          if (messages.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (icon, color, text) in messages)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: StatusLine(icon: icon, color: color, text: text),
                    ),
                ],
              ),
            ),
          if (state.error == null && scan != null && scan.choices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in scan.choices)
                    ChoicePill(
                      label: money(
                        choice,
                        // Touch 'n Go always pays in ringgit.
                        scan.touchNGo ? 'MYR' : currency,
                      ),
                      selected: choice == amount && !scan.isForeignTo(currency),
                      // Ringgit is only shown, for the user to convert.
                      onTap: scan.isForeignTo(currency)
                          ? null
                          : () => onAmountChosen(choice),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  List<String> _toCheck(Scan scan, String currency) => switch (scan.kind) {
    ScanKind.received => [
      'This looks like money received, so nothing is filled in.',
    ],
    ScanKind.reload => [
      'This looks like a reload, so nothing is filled in. Moving your own '
          'money is not spending.',
    ],
    ScanKind.spending => [
      if (scan.isForeignTo(currency) && amount == null)
        switch (scan.amount) {
          final ringgit? =>
            'You paid ${money(ringgit, 'MYR')}, which is in ringgit. Enter the '
                'amount in $currency below.',
          null =>
            'This payment is in ringgit. Enter the amount in $currency below.',
        }
      else if (scan.choices.isNotEmpty && amount == null)
        'The amount is not clear. Choose the one you paid.'
      else if (scan.amount == null && amount == null)
        'No amount found. Enter it below.',
      if (scan.date == null) 'No date found. Check the day below.',
      if (scan.items.isNotEmpty && !scan.itemsAddUp && !noteByHand)
        'The prices do not add up to the total. Check the products in the '
            'note.',
      if (amount case final amount? when recorded == true)
        'You already have ${money(amount, currency)} on this day. Check that it '
            'is not the same payment.',
    ],
  };
}
