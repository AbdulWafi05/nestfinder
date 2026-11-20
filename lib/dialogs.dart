import 'package:flutter/material.dart';

import 'motion.dart';
import 'theme.dart';

// =====================================================================
// Pop-ups used before and after anything is submitted.
//   confirmDialog  - "Are you sure?" with a summary of what will be sent
//   successDialog  - animated "done" message
//   confirmDiscard - "Leave without saving?" for forms with typed data
//   UnsavedGuard   - wraps a form page and asks before Back throws data away
// =====================================================================

/// Pop-up that scales and fades in (a little livelier than the default).
Future<T?> showPop<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierLabel: 'Dialog',
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 240),
  pageBuilder: (ctx, _, __) => builder(ctx),
  transitionBuilder: (_, anim, __, child) {
    final curved = CurvedAnimation(
      parent: anim,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
    return FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: ScaleTransition(scale: Tween<double>(begin: 0.85, end: 1).animate(curved), child: child),
    );
  },
);

/// One "label  value" line for a summary inside a confirm pop-up.
class SummaryRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  const SummaryRow(this.label, this.value, {super.key, this.bold = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: const TextStyle(fontSize: 12.5, color: kMuted)),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required Widget body,
  required String confirm,
  IconData icon = Icons.help_outline_rounded,
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final color = danger ? Colors.red : kPrimary;
  final ok = await showPop<bool>(
    context,
    builder: (ctx) => AlertDialog(
      icon: PopIn(child: Icon(icon, size: 34, color: color)),
      title: Text(title, textAlign: TextAlign.center),
      content: SingleChildScrollView(child: body),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowButtonSpacing: 8,
      actions: [
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(110, 44),
            backgroundColor: danger ? Colors.red : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<void> successDialog(
  BuildContext context, {
  required String title,
  required String message,
  String button = 'Done',
}) => showPop<void>(
  context,
  barrierDismissible: false,
  builder: (ctx) => AlertDialog(
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AnimatedCheck(size: 76),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: kSub),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: kMuted, height: 1.45),
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
        onPressed: () => Navigator.pop(ctx),
        child: Text(button),
      ),
    ],
  ),
);

/// Warning pop-up (nothing is submitted): shows [message] and one OK button.
Future<void> noticeDialog(
  BuildContext context, {
  required String title,
  required String message,
  IconData icon = Icons.info_outline_rounded,
}) => showPop<void>(
  context,
  builder: (ctx) => AlertDialog(
    icon: PopIn(child: Icon(icon, size: 34, color: kAccent)),
    title: Text(title, textAlign: TextAlign.center),
    content: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 13, height: 1.45),
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(110, 42)),
        onPressed: () => Navigator.pop(ctx),
        child: const Text('OK'),
      ),
    ],
  ),
);

Future<bool> confirmDiscard(BuildContext context) => confirmDialog(
  context,
  title: 'Leave without saving?',
  icon: Icons.warning_amber_rounded,
  confirm: 'Leave',
  cancel: 'Keep editing',
  danger: true,
  body: const Text(
    'You have changes that are not saved. If you leave now they will be lost.',
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: 13, height: 1.45),
  ),
);

/// Wrap the page of a form. While [dirty] is true, Back / swipe-back asks first.
/// A direct Navigator.pop() after a successful save is not blocked.
class UnsavedGuard extends StatelessWidget {
  final bool dirty;
  final Widget child;
  const UnsavedGuard({super.key, required this.dirty, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final leave = await confirmDiscard(context);
      if (leave && context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}
