import 'package:flutter/material.dart';

/// Turns a submit button gray and ignores taps while [busy], so the same
/// request cannot be sent twice before the server has answered.
class SubmitLock extends StatelessWidget {
  final bool busy;
  final Widget child;

  const SubmitLock({super.key, required this.busy, required this.child});

  /// Removes the colour of the button, whatever its design is.
  static const _gray = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    if (!busy) return child;
    return AbsorbPointer(
      child: Opacity(
        opacity: 0.7,
        child: ColorFiltered(colorFilter: _gray, child: child),
      ),
    );
  }
}
