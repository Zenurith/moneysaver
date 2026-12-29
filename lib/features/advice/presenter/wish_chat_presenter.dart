import '../../../core/presentation/presenter.dart';
import '../model/advice_repository.dart';
import '../model/wish_chat.dart';
import 'agreement.dart';

/// The chat about one wishlist item.
class WishChat {
  /// The user and the AI take turns, with the user first.
  final List<String> messages;

  /// Waiting for an answer.
  final String? sending;

  /// Could not be sent, because of [error]. The user can try again.
  final String? unsent, error;
  const WishChat({
    this.messages = const [],
    this.sending,
    this.unsent,
    this.error,
  });

  bool get empty => messages.isEmpty && sending == null;
  bool get full => messages.length >= WishChatRules.maxMessages * 2;
}

class WishChatState {
  /// By the id of the item.
  final Map<String, WishChat> _chats;
  const WishChatState([this._chats = const {}]);

  WishChat of(String wishId) => _chats[wishId] ?? const WishChat();
}

/// Talks with the AI about wishlist items, after the user has agreed. Chats are
/// only in memory: they are gone when the app closes or the user signs out.
class WishChatPresenter extends Presenter<WishChatState> {
  final WishChatRepository _repository;
  final Agreement _agreement;
  String? _owner;

  /// Which request each chat waits for. Starting over forgets it.
  final _waiting = <String, int>{};
  int _request = 0;

  WishChatPresenter(this._repository, AdviceConsentRepository consent)
    : _agreement = Agreement(consent),
      super(const WishChatState());

  void setAccount(String? owner) {
    if (_owner == owner) return;
    _owner = owner;
    _agreement.setAccount(owner);
    _waiting.clear();
    emit(const WishChatState());
  }

  Future<bool> hasAgreed() => _agreement.check();
  Future<void> agree() => _agreement.agree();

  void startOver(String wishId) {
    _waiting.remove(wishId);
    emit(WishChatState({...state._chats}..remove(wishId)));
  }

  void _set(String wishId, WishChat chat) =>
      emit(WishChatState({...state._chats, wishId: chat}));

  /// Does nothing until the user has agreed.
  Future<void> send(String wishId, WishChatItem item, String text) async {
    final message = text.trim();
    final chat = state.of(wishId);
    if (_owner == null || !_agreement.known || disposed) return;
    if (message.isEmpty || chat.sending != null || chat.full) return;
    final messages = chat.messages;
    if (WishChatRules.message(message) case final error?) {
      _set(wishId, WishChat(messages: messages, unsent: text, error: error));
      return;
    }
    final request = _waiting[wishId] = ++_request;
    _set(wishId, WishChat(messages: messages, sending: message));
    WishChat result;
    try {
      final all = [...messages, message];
      final answer = await _repository.send(item, all);
      result = WishChat(messages: List.unmodifiable([...all, answer]));
    } catch (error) {
      result = WishChat(
        messages: messages,
        unsent: message,
        error: error.toString(),
      );
    }
    if (_waiting[wishId] == request) {
      _waiting.remove(wishId);
      _set(wishId, result);
    }
  }
}
