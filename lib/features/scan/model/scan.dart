import '../../../models/finance.dart';
import '../../money_accounts/model/money_account.dart';
import 'picture_text.dart';

part 'amounts_and_dates.dart';
part 'payment_screen.dart';
part 'receipt.dart';

enum ScanKind { spending, received, reload }

/// What a receipt or a Touch 'n Go payment says. Null means it does not say, or
/// not clearly.
class Scan {
  final ScanKind kind;

  /// Minor units.
  final int? amount;

  /// The amounts to choose from when [amount] is unclear.
  final List<int> choices;
  final DateTime? date;

  /// The shop, or an empty text.
  final String shop;

  /// What a payment abroad cost there, like `CNY 1,099.00`.
  final String? foreignAmount;

  /// What was bought. Only receipts have it.
  final List<ReceiptItem> items;

  /// Whether the prices of [items] add up to the subtotal or the total. If not,
  /// something is missing or wrong.
  final bool itemsAddUp;

  /// Whether it was paid with Touch 'n Go.
  final bool touchNGo;
  const Scan({
    this.kind = ScanKind.spending,
    this.amount,
    this.choices = const [],
    this.date,
    this.shop = '',
    this.foreignAmount,
    this.items = const [],
    this.itemsAddUp = false,
    this.touchNGo = false,
  });

  /// Whether the amounts are in another currency than [currency]. Touch 'n Go
  /// always pays in ringgit.
  bool isForeignTo(String currency) => touchNGo && currency != 'MYR';

  /// The shop and the products, each on its own line.
  String get note {
    if (shop.isEmpty && foreignAmount != null) {
      final ringgit = amount == null ? '' : ' (${money(amount!, 'MYR')})';
      return 'Overseas payment, $foreignAmount$ringgit';
    }
    final lines = [
      if (shop.isNotEmpty) shop,
      for (final item in items) item.line,
    ];
    // Leaves out the last products until it fits.
    for (var count = lines.length; count > 0; count--) {
      final left = lines.length - count;
      final note = [
        ...lines.take(count),
        if (left > 0) '+ $left more',
      ].join('\n');
      if (note.runes.length <= _maxNote) return note;
    }
    return '';
  }

  static const _maxNote = 500;
}

/// Reads what [found] in a picture says, with simple rules. It would rather
/// leave something out than guess it. A photo is always of a receipt.
Scan readScan(
  List<FoundText> found, {
  required bool photo,
  required DateTime today,
}) {
  final rows = rowsOf(straightened(found));
  return !photo && _isPaymentScreen(rows)
      ? _readPayment(rows, today)
      : _readReceipt(rows, today);
}

final _touchNGoName = RegExp(
  r"\b(?:tng|t'?n'?g|touch\s*(?:['’]?n['’]?|and|&)\s*go)\b",
  caseSensitive: false,
);

/// The money account that [scan] was paid from, when only one of [accounts] can
/// be meant.
String? accountOf(Scan scan, List<MoneyAccount> accounts) {
  if (!scan.touchNGo) return null;
  final matches = accounts.where((a) => _touchNGoName.hasMatch(a.name));
  return matches.length == 1 ? matches.single.id : null;
}
