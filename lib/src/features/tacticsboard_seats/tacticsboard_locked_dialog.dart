import 'package:flutter/material.dart';
import 'package:teamzone_app/src/core/localization/tacticsboard_seat_strings.dart';

/// Said when a board from Tacticsboard cannot be linked to the team's
/// training or match plan: that needs Tacticsboard (decision package 14,
/// PRD-06), of your own or through a team seat.
Future<void> showTacticsboardLockedDialog(BuildContext context) {
  final strings = TacticsboardSeatStrings.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('tacticsboard-locked-dialog'),
      title: Text(strings.lockedTitle),
      content: Text(strings.lockedText),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(strings.ok),
        ),
      ],
    ),
  );
}
