import 'package:flutter/material.dart';

abstract final class KeyboardDismiss {
  static void unfocus() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  static void onTapOutside(PointerDownEvent event) {
    unfocus();
  }
}

class KeyboardDismissScope extends StatelessWidget {
  const KeyboardDismissScope({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: KeyboardDismiss.unfocus,
      child: child,
    );
  }
}
