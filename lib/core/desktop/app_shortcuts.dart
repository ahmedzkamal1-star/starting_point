import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class OpenNewIntent extends Intent {
  const OpenNewIntent();
}

class SaveIntent extends Intent {
  const SaveIntent();
}

class AppShortcuts {
  static final shortcuts = <ShortcutActivator, Intent>{
    LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyN): const OpenNewIntent(),
    LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyS): const SaveIntent(),
  };
}
