import 'package:material_ui/material_ui.dart';

import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/csv_import/model/import_repository.dart';
import '../features/csv_import/presenter/csv_import_presenter.dart';
import '../models/finance.dart';
import '../widgets/confirm_delete.dart';
import '../widgets/ruled_card.dart';
import '../widgets/status_line.dart';
import 'csv_columns_view.dart';
import 'csv_review_view.dart';

/// "1 transaction" or "2 transactions".
String transactionCount(int count) =>
    '$count ${count == 1 ? 'transaction' : 'transactions'}';

/// Adds transactions from a CSV file, opened from Settings. The steps share one
/// screen, and going back leaves only the current step.
class CsvImportScreen extends StatelessWidget {
  final CsvImportPresenter presenter;
  final String currency;
  const CsvImportScreen({
    super.key,
    required this.presenter,
    required this.currency,
  });

  Future<void> _undo(BuildContext context, PastImport past) async {
    final confirmed = await confirmDelete(
      context,
      'Undo this import?',
      message:
          '${transactionCount(past.count)} from ${past.fileName} will be '
          'deleted, including any you changed since. New categories stay.',
      action: 'Undo import',
    );
    if (confirmed) await presenter.undo(past.id);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: presenter,
    builder: (context, state) {
      final file = state.file, review = state.review;
      return PopScope(
        canPop: file == null && !state.saving,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) presenter.back();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              file == null
                  ? 'Import transactions'
                  : review == null
                  ? 'Check the columns'
                  : 'Check the transactions',
            ),
          ),
          body: SafeArea(
            child: file == null
                ? _start(context, state)
                : review == null
                ? CsvColumnsView(
                    presenter: presenter,
                    file: file,
                    currency: currency,
                  )
                : CsvReviewView(
                    presenter: presenter,
                    review: review,
                    currency: currency,
                  ),
          ),
        ),
      );
    },
  );

  Widget _start(BuildContext context, CsvImportState state) {
    final muted = TextStyle(color: context.colors.mutedInk);
    final past = state.past;
    return ListView(
      padding: pagePadding(context),
      children: [
        if (state.imported case final count?) ...[
          Semantics(
            liveRegion: true,
            child: StatusLine(
              icon: AppIcons.checkCircle,
              color: context.colors.positive,
              text: '${transactionCount(count)} imported',
            ),
          ),
          const SizedBox(height: 16),
        ],
        const Text(
          'Add transactions from a CSV file, for example from your bank, a '
          'spreadsheet or a Money Saver export. You can check everything '
          'before it is saved.',
        ),
        if (state.error case final error?) CsvError(error),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: state.busy ? null : () => presenter.chooseFile(currency),
          icon: const Icon(AppIcons.folderOpen),
          label: Text(state.busy ? 'One moment…' : 'Choose a file'),
        ),
        const SizedBox(height: 16),
        Text(
          'The file is read on your phone. Only the transactions you import '
          'are saved to your account.',
          style: muted,
        ),
        if (state.loadError case final error?) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text(error)),
              TextButton(
                onPressed: presenter.loadPast,
                child: const Text('Try again'),
              ),
            ],
          ),
        ],
        if (past != null && past.isNotEmpty) ...[
          const SizedBox(height: 32),
          Text('Past imports', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          RuledCard(
            children: [
              for (final import in past)
                ListTile(
                  title: Text(
                    import.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${transactionCount(import.count)}\n'
                    '${dayLabel(import.importedAt)}',
                  ),
                  trailing: TextButton(
                    onPressed: state.busy ? null : () => _undo(context, import),
                    child: const Text('Undo'),
                  ),
                ),
            ],
          ),
          if (past.length == ImportRepository.maxImports)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Showing the latest ${ImportRepository.maxImports}.'),
            ),
        ],
      ],
    );
  }
}

/// Why a step did not work, read out by screen readers.
class CsvError extends StatelessWidget {
  final String message;
  const CsvError(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}
