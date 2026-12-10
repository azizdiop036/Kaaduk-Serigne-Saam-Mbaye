import 'package:flutter/material.dart';

import '../../../core/utils/error_messages.dart';

/// Runs [action] and reports the result in a SnackBar.
Future<void> saveSetting(
  BuildContext context,
  Future<void> Function() action, {
  String success = 'Enregistré.',
}) async {
  try {
    await action();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e))),
      );
    }
  }
}
