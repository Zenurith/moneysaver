import '../../../models/currency.dart';
import '../../../models/finance.dart';
import '../../categories/model/category.dart';
import '../../money_accounts/model/money_account.dart';
import 'transaction.dart';

/// What a line like `lunch 12.50 yesterday` says. Null means it does not say.
class TypedTransaction {
  final EntryType type;
  final int? amount;

  /// Several numbers could be the amount, so [amount] is left out.
  final bool severalAmounts;

  /// The amount is in another currency, so [amount] is left out.
  final bool foreignAmount;
  final String? categoryId, moneyAccountId;
  final DateTime? date;

  /// What is left without the amount, the date and the account.
  final String note;
  const TypedTransaction({
    this.type = EntryType.expense,
    this.amount,
    this.severalAmounts = false,
    this.foreignAmount = false,
    this.categoryId,
    this.moneyAccountId,
    this.date,
    this.note = '',
  });
}

/// Reads [text] with simple rules, on the phone and without AI.
///
/// [recent] are earlier transactions, the newest first. Their notes show which
/// category the user chooses for a word. With a [type], only that type is
/// considered.
TypedTransaction readTransaction(
  String text, {
  required DateTime today,
  required List<Category> categories,
  List<MoneyAccount> accounts = const [],
  List<Transaction> recent = const [],
  String currency = 'MYR',
  EntryType? type,
}) {
  // Accounts come first, because their names may contain numbers, and dates
  // before the amount for the same reason.
  final account = _findAccount(text, accounts);
  var rest = account == null ? text : _without(text, account.match);
  final date = _findDate(rest, today);
  if (date != null) rest = _without(rest, date.match);
  final amount = _findAmount(rest, currency);
  if (amount.match case final match?) rest = _without(rest, match);

  final note = _cleanNote(rest);
  final words = _words(note);
  final read = type ?? _typeOf(note, words, categories, plus: amount.plus);
  return TypedTransaction(
    type: read,
    amount: amount.value,
    severalAmounts: amount.several,
    foreignAmount: amount.foreign,
    categoryId: _findCategory(note, words, [
      for (final category in categories)
        if (category.type == read) category,
    ], recent),
    moneyAccountId: account?.id,
    date: date?.day,
    note: note,
  );
}

String _without(String text, Match match) =>
    text.replaceRange(match.start, match.end, ' ');

/// [name] as whole words, in any script.
RegExp _named(String name, {String before = ''}) => RegExp(
  '(?<![\\p{L}\\p{N}])$before${RegExp.escape(name.trim())}(?![\\p{L}\\p{N}])',
  caseSensitive: false,
  unicode: true,
);

/// The account named first, or the longest name when two start there.
({String id, Match match})? _findAccount(
  String text,
  List<MoneyAccount> accounts,
) {
  ({String id, Match match})? found;
  for (final account in accounts) {
    final match = _named(
      account.name,
      before: r'(?:(?:from|by|with|using|via|in|dari|guna|pakai|dengan)\s+)?',
    ).firstMatch(text);
    if (match == null) continue;
    if (found == null ||
        match.start < found.match.start ||
        match.start == found.match.start && match.end > found.match.end) {
      found = (id: account.id, match: match);
    }
  }
  return found;
}

final _numberDate = RegExp(
  r'(?<![\w/.,+-])(?:on\s+)?(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d{2}))?(?![\w/])',
  caseSensitive: false,
);
final _nameDate = RegExp(
  r'(?<![\w/.,+-])(?:on\s+)?(\d{1,2})(?:st|nd|rd|th)?\s*'
  r'(jan(?:uary|uari)?|feb(?:ruary|ruari)?|mar(?:ch)?|mac|apr(?:il)?|may|mei|'
  r'june?|jul(?:y|ai)?|aug(?:ust)?|ogos?|sept?(?:ember)?|o[ck]t(?:ober)?|'
  r'nov(?:ember)?|dec(?:ember)?|dis(?:ember)?)(?!\w)(?:\s+(20\d\d)(?![\w.,]))?',
  caseSensitive: false,
);
final _dayWord = RegExp(
  r'(?<!\w)(?:(today|hari ini)|(yesterday|semalam))(?!\w)',
  caseSensitive: false,
);

/// "Sun" is left out, because of notes like "sun cream".
final _weekday = RegExp(
  r'(?<!\w)(?:(?:on|hari)\s+)?(last\s+)?(?:'
  r'(mon(?:day)?|isnin)|(tue(?:s|sday)?|selasa)|(wed(?:nesday)?|rabu)|'
  r'(thu(?:rs?|rsday)?|khamis)|(fri(?:day)?|jumaat)|(sat(?:urday)?|sabtu)|'
  r'(sunday|ahad))(?!\w)',
  caseSensitive: false,
);

({DateTime day, Match match})? _findDate(String text, DateTime today) {
  for (final match in _numberDate.allMatches(text)) {
    final day = _dayOf(match[1]!, int.parse(match[2]!), match[3], today);
    if (day != null) return (day: day, match: match);
  }
  for (final match in _nameDate.allMatches(text)) {
    final month = monthNumbers[match[2]!.substring(0, 3).toLowerCase()]!;
    final day = _dayOf(match[1]!, month, match[3], today);
    if (day != null) return (day: day, match: match);
  }
  if (_dayWord.firstMatch(text) case final match?) {
    final back = match[1] == null ? 1 : 0;
    return (
      day: DateTime(today.year, today.month, today.day - back),
      match: match,
    );
  }
  if (_weekday.firstMatch(text) case final match?) {
    final weekday = [
      for (var i = 1; i <= 7; i++)
        if (match[i + 1] != null) i,
    ].single;
    var back = (today.weekday - weekday) % 7;
    // Today is also the latest Monday, but never "last Monday".
    if (back == 0 && match[1] != null) back = 7;
    return (
      day: DateTime(today.year, today.month, today.day - back),
      match: match,
    );
  }
  return null;
}

/// Without a [year], the latest one that is not in the future. Null when there
/// is no such day.
DateTime? _dayOf(String dayText, int month, String? year, DateTime today) {
  final day = int.parse(dayText);
  DateTime? real(int year) {
    // DateTime moves the 31st of a short month into the next one.
    final date = DateTime(year, month, day);
    return date.month == month && date.day == day ? date : null;
  }

  if (year != null) {
    final full = int.parse(year) + (year.length == 2 ? 2000 : 0);
    return full < 2000 || full > today.year + 1 ? null : real(full);
  }
  // Far enough back for 29 February.
  for (var back = 0; back <= 8; back++) {
    final date = real(today.year - back);
    if (date != null && !date.isAfter(today)) return date;
  }
  return null;
}

typedef _Amount = ({
  int? value,
  Match? match,
  bool plus,
  bool several,
  bool foreign,
});

/// The number with a currency or a plus, or else the only one with sen, or else
/// the only one.
_Amount _findAmount(String line, String currency) {
  final text = _withoutForeign(line, currency);
  final marker = '(?:${ownMarkers(currency).map(RegExp.escape).join('|')})';
  final numbers = [
    for (final match in RegExp(
      // Not part of a word, a time, a fraction or a range, like 7-eleven.
      '(?<![\\w.,/:+]|\\w-)([+-])?($marker\\s*)?'
      '(\\d{1,3}(?:,\\d{3})+|\\d+)(\\.\\d{1,2})?'
      // A currency before another number belongs to that one, as in "3 rm 9.60",
      // unless the spaces tell, as in "12rm 3". Ringgit only follows an amount.
      '(\\s*$marker(?!\\w)(?!\\s*\\d)|$marker(?=\\s+\\d)|\\s*ringgit(?!\\w))?'
      '(?![\\w/%:]|[.,+]\\d|-\\w)',
      caseSensitive: false,
    ).allMatches(text))
      if (minorUnits('${match[3]!.replaceAll(',', '')}${match[4] ?? ''}')
          case final value?)
        (value: value, match: match),
  ];
  final marked = {
    for (final (i, n) in numbers.indexed)
      if (n.match[1] == '+' || n.match[2] != null || n.match[5] != null) ...[
        // Both could be meant, so neither is taken.
        if (i > 0 && _unclear(text, numbers[i - 1].match, n.match))
          numbers[i - 1],
        n,
      ],
  };
  final withSen = numbers.where((n) => n.match[4] != null);
  final likely = marked.isNotEmpty
      ? marked
      : withSen.isNotEmpty
      ? withSen
      : numbers;
  if (likely.length != 1) {
    return (
      value: null,
      match: null,
      plus: false,
      several: likely.length > 1,
      foreign: likely.isEmpty && text != line,
    );
  }
  final (:value, :match) = likely.single;
  return (
    value: value,
    match: match,
    plus: match[1] == '+',
    several: false,
    foreign: false,
  );
}

/// Whether the currency between two numbers, as in "12 rm 3 kopi", could belong
/// to either. It belongs to the second one when only that one has sen, or when
/// the line ends there and the first one does not look like money.
bool _unclear(String text, Match first, Match second) {
  final marker = second[2];
  if (marker == null ||
      marker == marker.trimRight() ||
      text.substring(first.end, second.start).trim().isNotEmpty) {
    return false;
  }
  if (second[5] != null) return true;
  if (second[4] != null) return first[4]?.length == 3;
  return first[4]?.length == 3 ||
      RegExp(
        r'[\p{L}\p{N}]',
        unicode: true,
      ).hasMatch(text.substring(second.end));
}

/// Common currencies. Codes that are also words, like TRY and SEK, are left out.
const _codes =
    'AED|AUD|BND|CAD|CHF|CNY|DKK|EUR|GBP|HKD|IDR|INR|JPY|KRW|MYR|NOK|NZD|PHP|'
    'QAR|RMB|SAR|SGD|THB|TWD|USD|VND';

/// Any currency: a symbol with up to two letters before it, or a word.
const _anyMarker =
    '(?:(?<!\\p{L})\\p{L}{1,2}\\p{Sc}|\\p{Sc}|'
    '(?<!\\p{L})(?:$_codes|RM|RINGGIT)(?!\\p{L}))';
final _markerAfter = RegExp(
  '^\\s*($_anyMarker)',
  caseSensitive: false,
  unicode: true,
);

/// Two stand together in `USD $12`.
final _markerBefore = RegExp(
  '(?:($_anyMarker)\\s*)?($_anyMarker)\\s*[+-]?\\s*\$',
  caseSensitive: false,
  unicode: true,
);

/// [text] as it is, unless it has an amount in another currency. Then only the
/// numbers that surely are in [currency] keep their digits. The length stays
/// the same.
String _withoutForeign(String text, String currency) {
  final numbers = RegExp(r'\d+(?:[.,]\d+)*').allMatches(text).toList();
  // For each number, whether each of its markers is the user's own currency.
  final marks = [for (final _ in numbers) <bool>[]];
  var foreign = false;
  for (var i = 0; i <= numbers.length; i++) {
    // What stands between the number before it and the next one.
    final gap = text.substring(
      i == 0 ? 0 : numbers[i - 1].end,
      i == numbers.length ? text.length : numbers[i].start,
    );
    final after = i == 0 ? null : _markerAfter.firstMatch(gap)?[1];
    final before = i == numbers.length ? null : _markerBefore.firstMatch(gap);
    final own = after != null && isOwnMarker(after, currency);
    // The same marker can stand between two numbers, as in "12 RM 50".
    final shared = after != null && before != null && gap.trim() == after;
    if (after != null) foreign = foreign || !own;
    if (shared) {
      final spaceBefore = gap != gap.trimLeft();
      final spaceAfter = gap != gap.trimRight();
      final rest = text.substring(numbers[i].end);
      final next = _markerAfter.firstMatch(rest);
      // In "2 RM 10 USD 3" the next one does not tell either.
      final tells =
          next != null && !RegExp(r'^\s*\d').hasMatch(rest.substring(next.end));
      if (spaceBefore != spaceAfter) {
        marks[spaceBefore ? i : i - 1].add(own);
      } else if (marks[i - 1].isNotEmpty) {
        marks[i].add(own);
      } else if (tells) {
        marks[i - 1].add(own);
      }
      continue;
    }
    if (after != null) marks[i - 1].add(own);
    if (before != null) {
      // In "12 USD $50", the first one belongs to the number before it.
      final taken =
          after != null && gap.substring(0, before.start).trim().isEmpty;
      final nearest = before[2]!;
      // The nearest one decides, as in "CNY RM50". A bare $ has many meanings,
      // so there both count.
      final first = taken || nearest != r'$' ? null : before[1];
      for (final marker in [?first, nearest]) {
        final isOwn = isOwnMarker(marker, currency);
        marks[i].add(isOwn);
        foreign = foreign || !isOwn;
      }
    }
  }
  if (!foreign) return text;
  var result = text;
  for (final (i, number) in numbers.indexed) {
    if (marks[i].isNotEmpty && marks[i].every((own) => own)) continue;
    result = result.replaceRange(
      number.start,
      number.end,
      '\u0000' * (number.end - number.start),
    );
  }
  return result;
}

/// Words that lose their meaning once an amount, date or account is taken out.
final _danglingEnd = RegExp(
  r'(?:(?:^|\s+)(?:for|at|on|from|with|by|in|to|untuk|pada|dengan)|'
  r'[\s,;:+-]+)$',
  caseSensitive: false,
);

String _cleanNote(String text) {
  var note = text
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'^[\s,;:+-]+'), '');
  while (_danglingEnd.hasMatch(note)) {
    note = note.replaceFirst(_danglingEnd, '');
  }
  return note.isEmpty ? note : note[0].toUpperCase() + note.substring(1);
}

const _smallWords = {
  'a', 'an', 'and', 'at', 'by', 'for', 'from', 'in', 'my', 'of', 'on', 'the', //
  'to', 'with', 'dan', 'dari', 'dengan', 'di', 'ke', 'untuk', 'yang',
};

/// The words that say what it was for, without numbers.
List<String> _words(String note) => [
  for (final word in note.toLowerCase().split(
    RegExp(r"[^\p{L}\p{N}']+", unicode: true),
  ))
    if (word.isNotEmpty &&
        !_smallWords.contains(word) &&
        int.tryParse(word) == null)
      word,
];

const _incomeWords = {
  'salary', 'gaji', 'income', 'pendapatan', 'bonus', 'dividend', 'dividen', //
};

EntryType _typeOf(
  String note,
  List<String> words,
  List<Category> categories, {
  required bool plus,
}) {
  if (plus || words.any(_incomeWords.contains)) return EntryType.income;
  // A name that both types have, like "Other", says nothing.
  final named = {
    for (final category in categories)
      if (_named(category.name).hasMatch(note)) category.type,
  };
  return named.length == 1 ? named.single : EntryType.expense;
}

/// Common words in English and Malay, by the name of a default category.
const _commonWords = {
  'food': {
    'breakfast', 'lunch', 'dinner', 'supper', 'brunch', 'snack', 'snacks', //
    'coffee', 'tea', 'drinks', 'meal', 'restaurant', 'cafe', 'groceries',
    'grocery', 'mcdonalds', "mcdonald's", 'mcd', 'kfc', 'foodpanda', 'grabfood',
    'makan', 'makanan', 'minum', 'minuman', 'sarapan', 'nasi', 'mee', 'roti',
    'teh', 'kopi', 'ayam', 'mamak', 'dapur',
  },
  'transport': {
    'petrol', 'fuel', 'diesel', 'parking', 'toll', 'taxi', 'grab', 'bus', //
    'train', 'lrt', 'mrt', 'ktm', 'flight', 'petronas', 'shell', 'tng',
    'minyak', 'tol', 'teksi', 'bas', 'keretapi', 'parkir',
  },
  'shopping': {
    'clothes', 'shirt', 'shoes', 'shopee', 'lazada', 'uniqlo', 'baju', //
    'kasut', 'seluar',
  },
  'bills': {
    'bill', 'rent', 'electricity', 'water', 'internet', 'wifi', 'unifi', //
    'tnb', 'insurance', 'postpaid', 'prepaid', 'topup', 'bil', 'sewa',
    'elektrik',
  },
  'health': {
    'doctor', 'clinic', 'hospital', 'medicine', 'pharmacy', 'dentist', //
    'watsons', 'gym', 'doktor', 'klinik', 'ubat', 'farmasi',
  },
  'entertainment': {
    'movie', 'movies', 'cinema', 'game', 'games', 'concert', 'karaoke', //
    'netflix', 'spotify', 'wayang',
  },
  'salary': {'salary', 'gaji'},
};

/// The category for a [note] of this [type], or null when nothing fits.
String? suggestCategory(
  String note, {
  required EntryType type,
  required List<Category> categories,
  List<Transaction> recent = const [],
}) => _findCategory(note, _words(note), [
  for (final category in categories)
    if (category.type == type) category,
], recent);

/// Its name in the note, then what the user chose before, then common words.
String? _findCategory(
  String note,
  List<String> words,
  List<Category> categories,
  List<Transaction> recent,
) {
  Category? named;
  for (final category in categories) {
    if (_named(category.name).hasMatch(note) &&
        category.name.length > (named?.name.length ?? 0)) {
      named = category;
    }
  }
  if (named != null) return named.id;
  if (words.isEmpty) return null;

  final ids = {for (final category in categories) category.id};
  final past = [
    for (final transaction in recent)
      if (ids.contains(transaction.categoryId))
        (id: transaction.categoryId, words: _words(transaction.note)),
  ];
  final whole = words.join(' ');
  final learned =
      _mostUsed([
        for (final item in past)
          if (item.words.join(' ') == whole) item.id,
      ]) ??
      _mostUsed([
        for (final item in past)
          for (final word in words.toSet())
            if (item.words.contains(word)) item.id,
      ]);
  if (learned != null) return learned;

  final byName = {
    for (final category in categories)
      category.name.trim().toLowerCase(): category.id,
  };
  for (final word in words) {
    for (final MapEntry(key: name, value: common) in _commonWords.entries) {
      if (common.contains(word) && byName[name] != null) return byName[name];
    }
  }
  return null;
}

/// [ids] has the newest first, which decides between equal counts.
String? _mostUsed(Iterable<String> ids) {
  final counts = <String, int>{};
  for (final id in ids) {
    counts.update(id, (n) => n + 1, ifAbsent: () => 1);
  }
  String? best;
  for (final id in counts.keys) {
    if (best == null || counts[id]! > counts[best]!) best = id;
  }
  return best;
}
