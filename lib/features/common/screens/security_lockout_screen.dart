import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/system_state_config.dart';
import 'system_state_screen.dart';

/// شاشة الأمان - للكشف عن الأجهزة المخترقة (النسخة الاحترافية الموحدة)
class SecurityLockoutScreen extends StatelessWidget {
  const SecurityLockoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SystemStateScreen(
      config: SystemStateConfig.security(
        onExit: () => SystemNavigator.pop(),
      ),
    );
  }
}
