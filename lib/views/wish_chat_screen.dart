import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/app_icons.dart';
import '../core/view/app_theme.dart';
import '../core/view/page_padding.dart';
import '../core/view/presenter_builder.dart';
import '../features/advice/model/wish_chat.dart';
import '../features/advice/presenter/wish_chat_presenter.dart';
import '../widgets/ai_consent.dart';

/// A chat with the AI that helps the user think about a wishlist item.
class WishChatScreen extends StatefulWidget {
  final AppPresenters presenters;
  final String wishId;
  const WishChatScreen({
    super.key,
    required this.presenters,
    required this.wishId,
  });

  @override
  State<WishChatScreen> createState() => _WishChatScreenState();
}

class _WishChatScreenState extends State<WishChatScreen> {
  late final _text = TextEditingController(text: _chat.unsent);

  WishChatPresenter get _presenter => widget.presenters.wishChat;
  WishChat get _chat => _presenter.state.of(widget.wishId);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    if (!await _presenter.hasAgreed()) {
      if (!mounted || !await askChatConsent(context)) return;
      await _presenter.agree();
    }
    final presenters = widget.presenters;
    final wish = presenters.wishlist.state.find(widget.wishId);
    if (!mounted || wish == null) return;
    _text.clear();
    await _presenter.send(
      wish.id,
      WishChatItem.of(
        wish,
        today: presenters.wishlist.today,
        month: presenters.monthMoney.state.money,
      ),
      text,
    );
    // Back in the box, to send it again.
    if (_chat.unsent case final unsent? when mounted) _text.text = unsent;
  }

  void _startOver() {
    _text.clear();
    _presenter.startOver(widget.wishId);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: _presenter,
    builder: (context, state) {
      final chat = state.of(widget.wishId);
      final padding = pagePadding(context);
      return Scaffold(
        appBar: AppBar(title: const Text('Talk it through')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                // From the bottom up, so the latest message is always in view.
                child: ListView(
                  reverse: true,
                  padding: padding,
                  children: _messages(chat).reversed.toList(),
                ),
              ),
              Padding(
                padding: padding.copyWith(top: 8, bottom: 16),
                child: chat.full
                    ? const Text(
                        'This chat has reached its limit. Start over to talk '
                        'about it again.',
                      )
                    : _input(chat),
              ),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _messages(WishChat chat) {
    final styles = Theme.of(context).textTheme;
    return [
      Text(
        'Gemini, an AI from Google, helps you think about '
        '${widget.presenters.wishlist.state.find(widget.wishId)?.name ?? 'it'}. '
        'It can be wrong, and the decision is yours.',
        style: styles.bodySmall,
      ),
      if (chat.empty) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final starter in WishChatRules.starters)
              OutlinedButton(
                onPressed: () => _send(starter),
                child: Text(starter),
              ),
          ],
        ),
      ],
      for (final (i, message) in chat.messages.indexed)
        _Message(
          message,
          own: i.isEven,
          // Read out by screen readers when it arrives.
          latest: i == chat.messages.length - 1,
        ),
      if (chat.sending case final sending?) ...[
        _Message(sending, own: true),
        const Padding(
          padding: EdgeInsets.only(top: 20),
          child: LinearProgressIndicator(semanticsLabel: 'Asking Gemini'),
        ),
      ],
      if (chat.error case final error?)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      if (!chat.empty)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              onPressed: _startOver,
              child: const Text('Start over'),
            ),
          ),
        ),
    ];
  }

  Widget _input(WishChat chat) {
    final waiting = chat.sending != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('chat message'),
            controller: _text,
            enabled: !waiting,
            maxLength: WishChatRules.maxLength,
            minLines: 1,
            maxLines: 4,
            // It would "correct" mixed languages.
            autocorrect: false,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.send,
            decoration: const InputDecoration(labelText: 'Your message'),
            onSubmitted: _send,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton.filled(
            tooltip: 'Send',
            style: IconButton.styleFrom(
              backgroundColor: lime,
              foregroundColor: onLime,
              minimumSize: const Size.square(48),
            ),
            onPressed: waiting ? null : () => _send(_text.text),
            icon: const Icon(AppIcons.arrowUpRight),
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final bool own, latest;
  const _Message(this.text, {required this.own, this.latest = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      // Leaves room on the other side, so the two are easy to tell apart.
      padding: EdgeInsets.only(
        top: 16,
        left: own ? 48 : 0,
        right: own ? 0 : 24,
      ),
      child: Align(
        alignment: own ? Alignment.centerRight : Alignment.centerLeft,
        child: Semantics(
          liveRegion: latest && !own,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: own ? colors.surface : colors.cardFill,
              border: Border.all(
                color: own ? colors.controlOutline : colors.cardFill,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  own ? 'You' : 'Gemini',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: colors.mutedInk),
                ),
                const SizedBox(height: 4),
                Text(text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
