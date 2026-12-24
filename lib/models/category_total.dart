import 'finance.dart';

/// Income or spending in one category over a month.
class CategoryTotal {
  final EntryType type;
  final String categoryId;
  final int amount;
  const CategoryTotal({
    required this.type,
    required this.categoryId,
    required this.amount,
  });
}
