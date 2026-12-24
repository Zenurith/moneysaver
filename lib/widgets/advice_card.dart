import 'package:material_ui/material_ui.dart';

import '../features/advice/model/advice_repository.dart';
import '../features/advice/presenter/advice_presenter.dart';
import 'choice_pill.dart';
import 'section_card.dart';

/// Ready-made questions about a result, and the AI's answer.
class AdviceCard extends StatelessWidget {
  final AdviceState state;
  final ValueChanged<AdviceQuestion> onAsk;
  const AdviceCard({super.key, required this.state, required this.onAsk});

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).textTheme;
    return SectionCard(
      title: 'Explain this to me',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ask Gemini, an AI from Google.', style: styles.bodySmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final question in AdviceQuestion.values)
                ChoicePill(
                  label: question.label,
                  selected: question == state.question,
                  onTap: () => onAsk(question),
                ),
            ],
          ),
          if (state.loading)
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: LinearProgressIndicator(semanticsLabel: 'Asking Gemini'),
            ),
          if (state.error case final error?)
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
          if (state.answer case final answer?) ...[
            const SizedBox(height: 16),
            Semantics(liveRegion: true, child: Text(answer)),
            const SizedBox(height: 12),
            Text(
              'Written by AI, so it can be wrong. Check before you decide.',
              style: styles.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Explains what is sent to Google. Returns true only if the user agrees.
Future<bool> askAdviceConsent(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text("Ask Google's AI?"),
        content: const Text(
          'Gemini, an AI from Google, will answer. It is sent the risk level '
          'and the percentages from your result, but no amounts, no name and '
          'none of your transactions.\n\n'
          'Google may use what it receives to improve its products, and people '
          'there may read it.\n\n'
          'Only continue if you are 18 or older.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Agree'),
          ),
        ],
      ),
    ) ??
    false;
