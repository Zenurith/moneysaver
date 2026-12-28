import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/csv_import/model/import_repository.dart';
import '../models/finance.dart';
import 'supabase_guard.dart';

class SupabaseImportRepository implements ImportRepository {
  static const _maxFileName = 200;
  final SupabaseClient _client;
  const SupabaseImportRepository(this._client);

  @override
  Future<List<PastImport>> load() => guardSupabase(() async {
    final rows = await _client
        .from('transaction_imports')
        .select('id, file_name, created_at, transactions(count)')
        .order('created_at')
        .limit(ImportRepository.maxImports);
    return rows.map(_import).toList();
  });

  @override
  Future<void> save(String id, String fileName, List<ImportItem> items) =>
      guardSupabase(
        () async => await _client.rpc<void>(
          'import_transactions',
          params: {
            'p_import_id': id,
            'p_file_name': fileName.isEmpty
                ? 'File'
                : String.fromCharCodes(fileName.runes.take(_maxFileName)),
            'p_rows': [for (final item in items) _row(item)],
          },
        ),
        messages: const {
          '23503':
              'A category or account is no longer available. Go back and check '
              'the file again.',
        },
        // A large file takes longer to send.
        timeout: const Duration(seconds: 60),
      );

  @override
  Future<void> undo(String id) => guardSupabase(
    () async => await _client.from('transaction_imports').delete().eq('id', id),
  );

  static Map<String, Object?> _row(ImportItem item) => {
    'type': item.type.name,
    'category_id': item.categoryId,
    'category_name': item.newCategory,
    'amount': item.amount,
    'date': dateOf(item.date),
    'note': item.note,
    'money_account_id': item.moneyAccountId,
  };

  static PastImport _import(Map<String, dynamic> row) => PastImport(
    id: row['id'] as String,
    fileName: row['file_name'] as String,
    importedAt: DateTime.parse(row['created_at'] as String).toLocal(),
    count:
        ((row['transactions'] as List<dynamic>).single
                as Map<String, dynamic>)['count']
            as int,
  );
}
