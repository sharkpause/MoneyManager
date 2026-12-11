import 'package:flutter/material.dart';

abstract final class KeyboardDismiss {
  static void onTapOutside(PointerDownEvent event) {
    FocusManager.instance.primaryFocus?.unfocus();
  }
}
