import 'package:material_ui/material_ui.dart';

/// Asks before deleting. Returns true only if the user confirms.
Future<bool> confirmDelete(
  BuildContext context,
  String title, {
  String message = 'This cannot be undone.',
  String action = 'Delete',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
