import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/advice/model/advice_repository.dart';
import '../features/affordability/model/affordability.dart';
import 'ask_edge_function.dart';

/// Asks through the `financial-helper` Edge Function, which holds the key.
class SupabaseAdviceRepository implements AdviceRepository {
  /// The largest percentage the function accepts, in tenths.
  static const _limit = 1000000;
  final SupabaseClient _client;
  const SupabaseAdviceRepository(this._client);

  static Map<String, int?> _standing(Standing standing) => {
    'repayments': standing.repaymentShare.clamp(-_limit, _limit),
    'left': standing.leftShare.clamp(-_limit, _limit),
    'debt': standing.debtShare?.clamp(-_limit, _limit),
  };

  @override
  Future<String> ask(AdviceQuestion question, Affordability result) =>
      askEdgeFunction(
        _client,
        'financial-helper',
        {
          'question': question.code,
          'risk': result.risk.name,
          'now': _standing(result.now),
          'after': _standing(result.after),
        },
        unavailable:
            'Advice is not available right now. Your result above is not '
            'affected. Please try again later.',
      );
}
