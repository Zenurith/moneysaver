import 'dart:async';

import 'package:pratical/features/advice/model/advice_repository.dart';
import 'package:pratical/features/advice/model/wish_chat.dart';
import 'package:pratical/features/affordability/model/affordability.dart';

class FakeAdviceRepository implements AdviceRepository {
  final asked = <AdviceQuestion>[];
  Object? error;

  /// When set, answers wait for it.
  Completer<void>? gate;

  @override
  Future<String> ask(AdviceQuestion question, Affordability result) async {
    asked.add(question);
    await gate?.future;
    if (error != null) throw error!;
    return 'Advice on ${question.name}';
  }
}

class FakeWishChatRepository implements WishChatRepository {
  final sent = <({WishChatItem item, List<String> messages})>[];
  Object? error;

  /// When set, answers wait for it.
  Completer<void>? gate;

  @override
  Future<String> send(WishChatItem item, List<String> messages) async {
    sent.add((item: item, messages: messages));
    final failure = error;
    await gate?.future;
    if (failure != null) throw failure;
    return 'Answer to ${messages.last}';
  }
}

class FakeAdviceConsentRepository implements AdviceConsentRepository {
  final agreed = <String>{};
  Object? error;

  @override
  Future<bool> hasAgreed(String accountId) async {
    if (error != null) throw error!;
    return agreed.contains(accountId);
  }

  @override
  Future<void> agree(String accountId) async {
    if (error != null) throw error!;
    agreed.add(accountId);
  }
}
