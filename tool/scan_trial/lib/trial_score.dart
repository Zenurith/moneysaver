/// How one payment screenshot went. Holds no amounts, dates or names.
enum Outcome {
  /// The right amount and date, without help.
  right,

  /// Something was left out or offered as a choice, or only the date was wrong.
  incomplete,

  /// A wrong amount was filled in as if it was clear.
  wrongAmount,
}

class TrialScore {
  static const pictures = 20, needed = 16;
  final List<Outcome> outcomes;
  const TrialScore(this.outcomes);

  int count(Outcome outcome) => outcomes.where((o) => o == outcome).length;
  bool get done => outcomes.length >= pictures;
  bool get failed =>
      count(Outcome.wrongAmount) > 0 ||
      count(Outcome.incomplete) > pictures - needed;
  bool get passed => done && !failed;

  static TrialScore parse(String text) => TrialScore([
    for (final name in text.split('\n'))
      ?Outcome.values.asNameMap()[name.trim()],
  ]);
  String get text => outcomes.map((outcome) => outcome.name).join('\n');
}
