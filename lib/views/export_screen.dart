import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/export/presenter/export_presenter.dart';
import '../widgets/month_picker.dart';

/// Saves transactions as a spreadsheet file, opened from Settings.
class ExportScreen extends StatelessWidget {
  final ExportPresenter presenter;
  final String currency;
  const ExportScreen({
    super.key,
    required this.presenter,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenter,
    builder: (context, state) {
      final month = state.month;
      return Scaffold(
        appBar: AppBar(title: const Text('Export transactions')),
        body: SafeArea(
          child: ListView(
            padding: pagePadding(context),
            children: [
              const Text(
                'Save your transactions as a CSV file, which opens in Excel '
                'and Google Sheets.',
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Everything')),
                  ButtonSegment(value: true, label: Text('One month')),
                ],
                selected: {month != null},
                onSelectionChanged: state.busy
                    ? null
                    : (value) => presenter.setMonth(
                        value.single ? presenter.thisMonth : null,
                      ),
              ),
              if (month != null) ...[
                const SizedBox(height: 8),
                MonthPicker(month: month, onChanged: presenter.setMonth),
              ],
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
              FilledButton.icon(
                onPressed: state.busy ? null : () => presenter.export(currency),
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(state.busy ? 'One moment…' : 'Export'),
              ),
              const SizedBox(height: 16),
              const Text(
                'The file is not locked. Anyone who has it can read your '
                'transactions, so choose carefully where you save or send it.',
                style: TextStyle(color: textMuted),
              ),
            ],
          ),
        ),
      );
    },
  );
}
