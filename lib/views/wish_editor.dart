import 'package:material_ui/material_ui.dart';

import '../core/presentation/app_presenters.dart';
import '../core/view/presenter_builder.dart';
import '../features/wishlist/model/wish.dart';
import '../models/finance.dart';
import '../widgets/choice_pill.dart';

Future<void> showWishEditor(
  BuildContext context,
  AppPresenters presenters, [
  Wish? wish,
]) async {
  presenters.wishlist.beginEditing();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => WishEditor(presenters: presenters, wish: wish),
  );
}

/// Bottom sheet for adding a wishlist item or editing [wish].
class WishEditor extends StatefulWidget {
  final AppPresenters presenters;
  final Wish? wish;
  const WishEditor({super.key, required this.presenters, this.wish});

  @override
  State<WishEditor> createState() => _WishEditorState();
}

class _WishEditorState extends State<WishEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.wish?.name);
  late final _price = TextEditingController(
    text: switch (widget.wish) {
      final wish? => amountInput(wish.price),
      null => '',
    },
  );
  late final _reason = TextEditingController(text: widget.wish?.reason);
  late var _kind = widget.wish?.kind ?? WishKind.want;
  late var _mood = widget.wish?.mood;
  late var _waitDays = widget.wish?.waitDays ?? 7;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await widget.presenters.wishlist.save(
      WishDraft(
        name: _name.text,
        price: minorUnits(_price.text)!,
        reason: _reason.text,
        kind: _kind,
        waitDays: _waitDays,
        mood: _mood,
      ),
      wish: widget.wish,
    );
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.wishlist,
    builder: (context, state) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.wish == null ? 'New wishlist item' : 'Edit item',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            TextFormField(
              key: const ValueKey('wish name'),
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: WishInputRules.name,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('wish price'),
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Price',
                suffixText:
                    widget.presenters.auth.state.account?.currency ?? '',
              ),
              validator: WishInputRules.price,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('wish reason'),
              controller: _reason,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Why do you want it? (optional)',
              ),
              validator: WishInputRules.reason,
            ),
            const SizedBox(height: 16),
            const Text('Need or want'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final kind in WishKind.values)
                  ChoicePill(
                    label: kind.label,
                    selected: _kind == kind,
                    onTap: () => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              widget.wish == null
                  ? 'How do you feel right now? (optional)'
                  : 'How did you feel when you added it? (optional)',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final mood in WishMood.values)
                  ChoicePill(
                    label: mood.label,
                    selected: _mood == mood,
                    // A second tap takes it back.
                    onTap: () =>
                        setState(() => _mood = _mood == mood ? null : mood),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Wait before deciding'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final days in WishInputRules.waitChoices)
                  ChoicePill(
                    label: '$days days',
                    selected: _waitDays == days,
                    onTap: () => setState(() => _waitDays = days),
                  ),
              ],
            ),
            if (state.error case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: state.saving ? null : _save,
              child: Text(state.saving ? 'One moment…' : 'Save'),
            ),
          ],
        ),
      ),
    ),
  );
}
