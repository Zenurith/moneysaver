import '../../affordability/model/affordability.dart';

/// Ready-made questions, so nothing private can be typed. [code] is what the
/// `financial-helper` Edge Function expects.
enum AdviceQuestion {
  meaning('meaning', 'What does this mean?'),
  lowerRisk('lower_risk', 'How can I lower my risk?'),
  beforeDeciding('before_deciding', 'What should I check first?');

  final String code, label;
  const AdviceQuestion(this.code, this.label);
}

abstract interface class AdviceRepository {
  /// Sends only the percentages and the risk level of [result].
  Future<String> ask(AdviceQuestion question, Affordability result);
}

/// Remembers who agreed to send something to Google. The result of "Can I
/// afford it?" and the wishlist chat each have their own.
abstract interface class AdviceConsentRepository {
  Future<bool> hasAgreed(String accountId);
  Future<void> agree(String accountId);
}
