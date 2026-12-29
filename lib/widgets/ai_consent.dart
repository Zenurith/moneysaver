import 'package:material_ui/material_ui.dart';

/// Explains what "Can I afford it?" sends to Google. Returns true only if the
/// user agrees.
Future<bool> askAdviceConsent(BuildContext context) => _askConsent(
  context,
  'Gemini, an AI from Google, will answer. It is sent the risk level '
  'and the percentages from your result, but no amounts, no name and '
  'none of your transactions.',
);

/// The same for the wishlist chat, which sends more.
Future<bool> askChatConsent(BuildContext context) => _askConsent(
  context,
  'Gemini, an AI from Google, will answer. It is sent:\n\n'
  '• everything you type in this chat\n'
  '• the item’s name, and if you need or want it\n'
  '• how long you have waited\n'
  '• if it fits this month, and its price as a percentage of what you have '
  'left\n\n'
  'It is not sent the price itself, your reason, mood, savings, balances or '
  'transactions.\n\n'
  'Do not type names of people, account numbers or passwords.',
);

Future<bool> _askConsent(BuildContext context, String sent) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text("Ask Google's AI?"),
        content: Text(
          '$sent\n\n'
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
